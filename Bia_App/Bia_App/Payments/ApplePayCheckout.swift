import Contacts
import Foundation
import PassKit

/// Apple Pay purchase of the Bia kit through `PKPaymentAuthorizationController`.
///
/// `checkout(profile:)` presents the payment sheet and returns the recorded `KitOrder` only after the payment was
/// authorized and processed (charged by `BiaConfig.paymentsEndpoint`, or accepted as a sandbox order in DEBUG builds
/// while no backend is configured). Dismissing the sheet without paying throws `CheckoutError.cancelled`.
final class ApplePayCheckout: NSObject {
    enum CheckoutError: LocalizedError {
        case cancelled
        case alreadyInProgress
        case couldNotPresent
        case backendNotConfigured
        case declined(statusCode: Int)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .cancelled: "Payment was cancelled."
            case .alreadyInProgress: "A payment is already in progress."
            case .couldNotPresent: "Apple Pay couldn't be opened. Check that a card is set up in Wallet and try again."
            case .backendNotConfigured: "Payments backend not configured. Your card was not charged."
            case .declined(let status): "The payment was declined (code \(status)). Your card was not charged."
            case .invalidResponse: "The payment service sent an unexpected response. Your card was not charged."
            }
        }
    }

    static let supportedNetworks: [PKPaymentNetwork] = [.visa, .masterCard, .amex, .discover]
    static let merchantCapabilities: PKMerchantCapability = .threeDSecure

    /// The device has Apple Pay and at least one card on a supported network.
    static var canMakePayments: Bool {
        PKPaymentAuthorizationController.canMakePayments(usingNetworks: supportedNetworks, capabilities: merchantCapabilities)
    }

    /// The device supports Apple Pay at all (cards may still need to be added).
    static var isApplePayAvailable: Bool {
        PKPaymentAuthorizationController.canMakePayments()
    }

    /// Opens Wallet's add-card flow for the "no cards" case.
    static func openPaymentSetup() {
        PKPassLibrary().openPaymentSetup()
    }

    private var continuation: CheckedContinuation<KitOrder, Error>?
    private var controller: PKPaymentAuthorizationController?
    private var completedOrder: KitOrder?
    private var processingError: Error?

    func checkout(profile: PatientProfile?) async throws -> KitOrder {
        guard continuation == nil else { throw CheckoutError.alreadyInProgress }
        let controller = PKPaymentAuthorizationController(paymentRequest: Self.makeRequest(profile: profile))
        controller.delegate = self
        self.controller = controller
        completedOrder = nil
        processingError = nil

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            Task {
                if await !controller.present() {
                    self.finish(.failure(CheckoutError.couldNotPresent))
                }
            }
        }
    }

    private func finish(_ result: Result<KitOrder, Error>) {
        controller?.delegate = nil
        controller = nil
        let continuation = continuation
        self.continuation = nil
        continuation?.resume(with: result)
    }

    // MARK: Request

    private static var price: NSDecimalNumber {
        NSDecimalNumber(decimal: Decimal(KitOrder.kitPriceCents) / 100)
    }

    private static var summaryItems: [PKPaymentSummaryItem] {
        [
            PKPaymentSummaryItem(label: "Bia Whole-Genome Kit", amount: price),
            PKPaymentSummaryItem(label: "Shipping", amount: .zero, type: .final),
            PKPaymentSummaryItem(label: "Bia", amount: price),
        ]
    }

    static func makeRequest(profile: PatientProfile?) -> PKPaymentRequest {
        let request = PKPaymentRequest()
        request.merchantIdentifier = BiaConfig.applePayMerchantID
        request.countryCode = "US"
        request.currencyCode = "USD"
        request.merchantCapabilities = merchantCapabilities
        request.supportedNetworks = supportedNetworks
        request.paymentSummaryItems = summaryItems
        request.shippingType = .shipping
        request.requiredShippingContactFields = [.postalAddress, .name, .emailAddress, .phoneNumber]
        if let profile {
            request.shippingContact = shippingContact(for: profile)
        }
        return request
    }

    private static func shippingContact(for profile: PatientProfile) -> PKContact {
        let contact = PKContact()

        var name = PersonNameComponents()
        name.givenName = profile.firstName.nonEmpty
        name.familyName = profile.lastName.nonEmpty
        contact.name = name

        let address = profile.address
        if address.isComplete {
            let postal = CNMutablePostalAddress()
            postal.street = [address.line1, address.line2]
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
            postal.city = address.city
            postal.state = address.state
            postal.postalCode = address.postalCode
            postal.isoCountryCode = address.country.uppercased()
            contact.postalAddress = postal
        }

        if let email = profile.email.nonEmpty { contact.emailAddress = email }
        if let phone = profile.phone.nonEmpty { contact.phoneNumber = CNPhoneNumber(stringValue: phone) }
        return contact
    }

    // MARK: Authorization

    private func authorize(_ payment: PKPayment) async -> PKPaymentAuthorizationResult {
        let shipping: PostalAddress
        do {
            shipping = try Self.validatedShippingAddress(payment.shippingContact?.postalAddress)
        } catch {
            return PKPaymentAuthorizationResult(status: .failure, errors: [error])
        }

        let orderID = Self.makeOrderID()
        do {
            let chargeID = try await Self.charge(payment, orderID: orderID, shipping: shipping)
            completedOrder = KitOrder(
                id: orderID,
                placedAt: .now,
                amountCents: KitOrder.kitPriceCents,
                shippingAddress: shipping,
                paymentTransactionID: payment.token.transactionIdentifier,
                chargeID: chargeID
            )
            processingError = nil
            return PKPaymentAuthorizationResult(status: .success, errors: nil)
        } catch {
            processingError = error
            return PKPaymentAuthorizationResult(status: .failure, errors: [error])
        }
    }

    private static func isUnitedStates(_ address: CNPostalAddress) -> Bool {
        let iso = address.isoCountryCode.trimmingCharacters(in: .whitespaces).uppercased()
        if !iso.isEmpty { return iso == "US" }
        let country = address.country.trimmingCharacters(in: .whitespaces).lowercased()
        return ["united states", "united states of america", "usa", "us"].contains(country)
    }

    /// US-only shipping; returns Apple Pay field errors that highlight the offending part of the address.
    private static func validatedShippingAddress(_ address: CNPostalAddress?) throws -> PostalAddress {
        guard let address else {
            throw PKPaymentRequest.paymentShippingAddressInvalidError(
                withKey: CNPostalAddressStreetKey,
                localizedDescription: "Add a shipping address."
            )
        }
        guard isUnitedStates(address) else {
            throw PKPaymentRequest.paymentShippingAddressInvalidError(
                withKey: CNPostalAddressCountryKey,
                localizedDescription: "Bia kits ship to US addresses only."
            )
        }

        let streetLines = address.street
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let required: [(String, String, String)] = [
            (streetLines.first ?? "", CNPostalAddressStreetKey, "Enter a street address."),
            (address.city, CNPostalAddressCityKey, "Enter a city."),
            (address.state, CNPostalAddressStateKey, "Enter a state."),
            (address.postalCode, CNPostalAddressPostalCodeKey, "Enter a ZIP code."),
        ]
        if let missing = required.first(where: { $0.0.trimmingCharacters(in: .whitespaces).isEmpty }) {
            throw PKPaymentRequest.paymentShippingAddressInvalidError(withKey: missing.1, localizedDescription: missing.2)
        }

        return PostalAddress(
            line1: streetLines.first ?? "",
            line2: streetLines.dropFirst().joined(separator: ", "),
            city: address.city.trimmingCharacters(in: .whitespaces),
            state: address.state.trimmingCharacters(in: .whitespaces),
            postalCode: address.postalCode.trimmingCharacters(in: .whitespaces),
            country: "US"
        )
    }

    private static func makeOrderID() -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        return "ORD-" + String((0..<8).map { _ in alphabet.randomElement()! })
    }

    // MARK: Processing

    private struct ChargeRequest: Encodable {
        struct Shipping: Encodable {
            var name: String?
            var line1: String
            var line2: String
            var city: String
            var state: String
            var postalCode: String
            var country: String
        }

        var orderId: String
        var amountCents: Int
        var currency: String
        var paymentData: String
        var transactionIdentifier: String
        var paymentNetwork: String?
        var shippingAddress: Shipping
    }

    private struct ChargeResponse: Decodable {
        var chargeId: String
    }

    /// Returns the processor charge id, or nil for a DEBUG sandbox order when no backend is configured.
    private static func charge(_ payment: PKPayment, orderID: String, shipping: PostalAddress) async throws -> String? {
        guard let endpoint = BiaConfig.paymentsEndpoint else {
            #if DEBUG
            return nil
            #else
            throw CheckoutError.backendNotConfigured
            #endif
        }

        let recipient = payment.shippingContact?.name.map {
            PersonNameComponentsFormatter.localizedString(from: $0, style: .default)
        }
        let body = ChargeRequest(
            orderId: orderID,
            amountCents: KitOrder.kitPriceCents,
            currency: "USD",
            paymentData: payment.token.paymentData.base64EncodedString(),
            transactionIdentifier: payment.token.transactionIdentifier,
            paymentNetwork: payment.token.paymentMethod.network?.rawValue,
            shippingAddress: .init(
                name: recipient?.nonEmpty,
                line1: shipping.line1,
                line2: shipping.line2,
                city: shipping.city,
                state: shipping.state,
                postalCode: shipping.postalCode,
                country: shipping.country
            )
        )

        var request = URLRequest(url: endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CheckoutError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw CheckoutError.declined(statusCode: http.statusCode) }
        guard let decoded = try? JSONDecoder().decode(ChargeResponse.self, from: data), !decoded.chargeId.isEmpty else {
            throw CheckoutError.invalidResponse
        }
        return decoded.chargeId
    }
}

// MARK: - PKPaymentAuthorizationControllerDelegate (callbacks arrive on the main queue)

extension ApplePayCheckout: PKPaymentAuthorizationControllerDelegate {
    func paymentAuthorizationController(
        _ controller: PKPaymentAuthorizationController,
        didAuthorizePayment payment: PKPayment,
        handler completion: @escaping (PKPaymentAuthorizationResult) -> Void
    ) {
        Task {
            completion(await authorize(payment))
        }
    }

    func paymentAuthorizationController(
        _ controller: PKPaymentAuthorizationController,
        didSelectShippingContact contact: PKContact,
        handler completion: @escaping (PKPaymentRequestShippingContactUpdate) -> Void
    ) {
        // The address is redacted until authorization; only the country can be checked here.
        var errors: [Error] = []
        if let address = contact.postalAddress, !Self.isUnitedStates(address) {
            errors.append(PKPaymentRequest.paymentShippingAddressUnserviceableError(
                withLocalizedDescription: "Bia kits ship to US addresses only."
            ))
        }
        completion(PKPaymentRequestShippingContactUpdate(errors: errors, paymentSummaryItems: Self.summaryItems, shippingMethods: []))
    }

    func paymentAuthorizationControllerDidFinish(_ controller: PKPaymentAuthorizationController) {
        let result: Result<KitOrder, Error> = if let completedOrder {
            .success(completedOrder)
        } else {
            .failure(processingError ?? CheckoutError.cancelled)
        }
        Task {
            await controller.dismiss()
            finish(result)
        }
    }
}

private extension String {
    var nonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }
}
