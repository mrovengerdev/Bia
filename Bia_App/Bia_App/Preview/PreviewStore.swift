#if DEBUG
import Foundation

/// Pseudo journey data for SwiftUI previews. Nothing here reaches disk or the Keychain.
extension AppStore {
    /// A signed-in, registered patient whose journey stands at `stage`.
    static func preview(_ stage: JourneyStage) -> AppStore {
        PreviewFonts.registerOnce()
        return AppStore(preview: previewState(stage))
    }

    private static func previewState(_ stage: JourneyStage) -> State {
        let now = Date.now
        func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

        var address = PostalAddress()
        address.line1 = "500 Mission St"
        address.city = "San Francisco"
        address.state = "CA"
        address.postalCode = "94105"

        var profile = PatientProfile()
        profile.firstName = "Ada"
        profile.lastName = "Lovelace"
        profile.sexAtBirth = .female
        profile.email = "ada@example.com"
        profile.phone = "415 555 0100"
        profile.address = address

        var state = State(
            session: AppleSession(userID: "preview-user", email: "ada@example.com", givenName: "Ada", familyName: "Lovelace"),
            profile: profile
        )
        guard stage >= .kitOrdered else { return state }
        state.order = KitOrder(
            id: "ORD-PREVIEW",
            placedAt: daysAgo(21),
            amountCents: KitOrder.kitPriceCents,
            shippingAddress: address,
            paymentTransactionID: "preview-transaction"
        )
        guard stage >= .kitActivated else { return state }
        var kit = Kit(kitID: "BIA-7K2Q-91XD", activatedAt: daysAgo(16))
        if stage >= .sampleShipped {
            kit.sampleCollectedAt = daysAgo(15)
            kit.sampleShippedAt = daysAgo(15)
            kit.trackingNumber = "1Z999AA10123456784"
        }
        state.kit = kit

        let lab: [(JourneyStage, Double, String)] = [
            (.sampleReceived, 12, "Sample received and passed intake QC."),
            (.sequencing, 9, "Whole-genome sequencing started · 30× target."),
            (.analysis, 4, "Variant calling and clinical interpretation."),
            (.reportReady, 0, "Report released to your account."),
        ]
        state.labEvents = lab
            .filter { $0.0 <= stage }
            .map { LabEvent(stage: $0.0, date: daysAgo($0.1), note: $0.2) }
        if stage == .reportReady {
            state.report = GeneticReport.sample(releasedAt: now)
        }
        return state
    }
}

/// Previews don't run `MyApp.init`, so the bundled fonts are registered here.
private enum PreviewFonts {
    static let registered: Void = BiaFonts.register()
    static func registerOnce() { _ = registered }
}
#endif
