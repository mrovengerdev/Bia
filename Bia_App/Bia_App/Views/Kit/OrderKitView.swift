import PassKit
import SwiftUI

/// Sheet: product page + Apple Pay purchase, then an order confirmation.
struct OrderKitView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var checkout = ApplePayCheckout()
    @State private var isPaying = false
    @State private var confirmedOrder: KitOrder?
    @State private var errorMessage: String?

    private let included = [
        "30× whole-genome sequencing",
        "Clinical report reviewed by a geneticist",
        "Prepaid return mailer",
    ]

    var body: some View {
        NavigationStack {
            Group {
                if let order = confirmedOrder {
                    confirmation(order)
                } else {
                    product
                }
            }
            .biaScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .font(.biaBody(16, .medium))
                        .disabled(isPaying)
                }
            }
        }
        .interactiveDismissDisabled(isPaying)
        .alert("Payment didn't go through", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    // MARK: Product

    private var product: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    MonoText("KIT-01 // WHOLE GENOME", size: 11, weight: .semibold)
                    DisplayText("Your kit", size: 36)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("$295")
                        .font(.biaNumeral(96))
                        .foregroundStyle(Color.biaInk)
                        .accessibilityLabel("295 dollars")
                    MonoText("One-time · Shipping included", size: 10, weight: .semibold)
                }

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(included, id: \.self) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Rectangle().fill(Color.biaGreen)
                                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
                                .frame(width: 10, height: 10)
                                .accessibilityHidden(true)
                            Text(item).font(.biaBody(16, .medium))
                        }
                    }
                }

                shipTo
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) { payBar }
    }

    private var shipTo: some View {
        VStack(alignment: .leading, spacing: 6) {
            MonoText("Ship to", size: 9, weight: .bold)
            if let profile = store.profile, profile.address.isComplete {
                Text(profile.fullName).font(.biaBody(15, .semibold))
                Text(profile.address.singleLine).font(.biaBody(15)).foregroundStyle(Color.biaMuted)
            } else {
                Text("Choose your address in Apple Pay.").font(.biaBody(15)).foregroundStyle(Color.biaMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .biaPanel()
        .accessibilityElement(children: .combine)
    }

    private var payBar: some View {
        VStack(spacing: 10) {
            if ApplePayCheckout.canMakePayments {
                ApplePayButton(type: .buy, action: pay)
                    .frame(height: 56)
                    .disabled(isPaying)
                    .opacity(isPaying ? 0.4 : 1)
                    .accessibilityLabel("Buy with Apple Pay, $295")
            } else if ApplePayCheckout.isApplePayAvailable {
                ApplePayButton(type: .setUp) { MainActor.assumeIsolated { ApplePayCheckout.openPaymentSetup() } }
                    .frame(height: 56)
                    .accessibilityLabel("Set up Apple Pay")
                Text("Add a Visa, Mastercard, American Express or Discover card to Wallet to pay.")
                    .font(.biaBody(12)).foregroundStyle(Color.biaMuted)
                    .multilineTextAlignment(.center)
            } else {
                Text("Apple Pay isn't available on this device.")
                    .font(.biaBody(14, .medium)).foregroundStyle(Color.biaMuted)
                    .frame(minHeight: 56)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(Color.biaPaper)
        .overlay(alignment: .top) { Rectangle().fill(Color.biaRule).frame(height: 1) }
    }

    private func pay() {
        guard !isPaying else { return }
        isPaying = true
        Task {
            defer { isPaying = false }
            do {
                let order = try await checkout.checkout(profile: store.profile)
                store.recordOrder(order)
                confirmedOrder = order
            } catch ApplePayCheckout.CheckoutError.cancelled {
                // User closed the Apple Pay sheet.
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: Confirmation

    private func confirmation(_ order: KitOrder) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                MonoText("Payment received", size: 11, weight: .semibold, color: .biaCytosine)
                DisplayText("Kit ordered", size: 36)
            }

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    MonoText("Order", size: 9, weight: .bold)
                    Text(order.id).font(.biaMono(22, .bold)).foregroundStyle(Color.biaInk)
                }
                VStack(alignment: .leading, spacing: 4) {
                    MonoText("Arrives in", size: 9, weight: .bold)
                    Text("3–5 days").font(.biaNumeral(44))
                }
                VStack(alignment: .leading, spacing: 4) {
                    MonoText("Shipping to", size: 9, weight: .bold)
                    Text(order.shippingAddress.singleLine).font(.biaBody(15))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .biaPanel()
            .overlay(CornerBrackets(inset: -4))
            .accessibilityElement(children: .combine)

            Text("When it arrives, activate it with the ID on the collection tube.")
                .font(.biaBody(15)).foregroundStyle(Color.biaMuted)

            Spacer(minLength: 0)

            Button("Done") { dismiss() }
                .buttonStyle(.biaGreen)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }
}

/// The official `PKPaymentButton` (HIG-compliant artwork), square-cornered, wrapped for SwiftUI.
private struct ApplePayButton: UIViewRepresentable {
    let type: PKPaymentButtonType
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PKPaymentButton {
        let button = PKPaymentButton(paymentButtonType: type, paymentButtonStyle: .black)
        button.cornerRadius = 0
        button.addTarget(context.coordinator, action: #selector(Coordinator.tapped), for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: PKPaymentButton, context: Context) {
        context.coordinator.action = action
    }

    final class Coordinator: NSObject {
        var action: () -> Void = {}
        @objc func tapped() { action() }
    }
}
