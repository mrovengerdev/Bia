import AuthenticationServices
import Foundation
import Observation

/// Single source of truth. Persists to Application Support with complete file protection.
@Observable
final class AppStore {
    struct State: Codable, Equatable {
        var session: AppleSession?
        var profile: PatientProfile?
        var order: KitOrder?
        var kit: Kit?
        var labEvents: [LabEvent] = []
        var report: GeneticReport?
        var researchConsent = ResearchConsent()
        var shares: [ReportShare] = []
    }

    private(set) var state: State {
        didSet { if state != oldValue { persist() } }
    }

    /// Set by Login's "Activate an existing kit": after sign-in/registration, Home opens kit activation.
    var pendingKitActivation = false

    private let fileURL: URL

    init(fileURL: URL = AppStore.defaultFileURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder.bia.decode(State.self, from: data) {
            state = decoded
        } else {
            state = State()
        }
    }

    static var defaultFileURL: URL {
        URL.applicationSupportDirectory.appending(path: "bia-state.json")
    }

    // MARK: Derived

    var session: AppleSession? { state.session }
    var profile: PatientProfile? { state.profile }
    var order: KitOrder? { state.order }
    var kit: Kit? { state.kit }
    var labEvents: [LabEvent] { state.labEvents }
    var report: GeneticReport? { state.report }
    var researchConsent: ResearchConsent { state.researchConsent }
    var shares: [ReportShare] { state.shares }

    var stage: JourneyStage {
        if state.report != nil { return .reportReady }
        if let last = state.labEvents.last?.stage, last >= .sampleReceived { return last }
        if state.kit?.sampleShippedAt != nil { return .sampleShipped }
        if state.kit != nil { return .kitActivated }
        if state.order != nil { return .kitOrdered }
        return .orderKit
    }

    // MARK: Session

    func signIn(_ credential: ASAuthorizationAppleIDCredential) {
        var session = state.session?.userID == credential.user ? state.session! : AppleSession(userID: credential.user)
        if let email = credential.email { session.email = email }
        if let given = credential.fullName?.givenName { session.givenName = given }
        if let family = credential.fullName?.familyName { session.familyName = family }
        if state.session?.userID != credential.user {
            state = State(session: session)
        } else {
            state.session = session
        }
    }

    /// Signs out when Apple reports the credential revoked or unknown.
    func validateAppleCredential() async {
        guard let userID = state.session?.userID else { return }
        let credentialState = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: userID)
        if credentialState == .revoked || credentialState == .notFound {
            signOut()
        }
    }

    /// Keeps on-device data so the same Apple ID can sign back in.
    func signOut() {
        state.session = nil
        pendingKitActivation = false
    }

    /// Removes every record from this device.
    func deleteAllData() {
        state = State()
        pendingKitActivation = false
        try? FileManager.default.removeItem(at: fileURL)
    }

    // MARK: Registration

    func saveProfile(_ profile: PatientProfile) {
        state.profile = profile
    }

    // MARK: Kit

    func recordOrder(_ order: KitOrder) {
        state.order = order
        if var profile = state.profile, !profile.address.isComplete {
            profile.address = order.shippingAddress
            state.profile = profile
        }
    }

    enum KitError: LocalizedError {
        case invalidID, alreadyActivated
        var errorDescription: String? {
            switch self {
            case .invalidID: "Kit IDs look like BIA-7K2Q-91XD. Check the label on your collection tube."
            case .alreadyActivated: "A kit is already activated on this account."
            }
        }
    }

    func activateKit(id raw: String) throws {
        let id = Kit.normalize(raw)
        guard Kit.isValid(id) else { throw KitError.invalidID }
        guard state.kit == nil else { throw KitError.alreadyActivated }
        state.kit = Kit(kitID: id, activatedAt: .now)
        pendingKitActivation = false
    }

    func markSampleShipped(trackingNumber: String?) {
        guard var kit = state.kit else { return }
        let now = Date.now
        kit.sampleCollectedAt = kit.sampleCollectedAt ?? now
        kit.sampleShippedAt = now
        let tracking = trackingNumber?.trimmingCharacters(in: .whitespaces)
        kit.trackingNumber = (tracking?.isEmpty ?? true) ? nil : tracking
        state.kit = kit
    }

    // MARK: Lab (no lab backend yet — events are advanced on-device)

    /// Next lab-side stage, or nil when the sample has not shipped or the report is out.
    var nextLabStage: JourneyStage? {
        switch stage {
        case .sampleShipped: .sampleReceived
        case .sampleReceived: .sequencing
        case .sequencing: .analysis
        case .analysis: .reportReady
        default: nil
        }
    }

    func advanceLab() {
        guard let next = nextLabStage else { return }
        let now = Date.now
        let note = switch next {
        case .sampleReceived: "Sample received and passed intake QC."
        case .sequencing: "Whole-genome sequencing started · 30× target."
        case .analysis: "Variant calling and clinical interpretation."
        default: "Report released to your account."
        }
        state.labEvents.append(LabEvent(stage: next, date: now, note: note))
        if next == .reportReady {
            state.report = GeneticReport.sample(releasedAt: now)
        }
    }

    // MARK: Sharing

    func setResearchConsent(optedIn: Bool) {
        state.researchConsent = ResearchConsent(decided: true, optedIn: optedIn, decidedAt: .now)
    }

    @discardableResult
    func addShare(kind: ReportShare.Kind, name: String, email: String, organization: String, validForDays: Int) -> ReportShare {
        let now = Date.now
        let share = ReportShare(
            kind: kind,
            recipientName: name,
            recipientEmail: email,
            organization: organization,
            sharedAt: now,
            expiresAt: Calendar.current.date(byAdding: .day, value: validForDays, to: now) ?? now,
            accessCode: Self.makeAccessCode()
        )
        state.shares.insert(share, at: 0)
        return share
    }

    func revokeShare(id: ReportShare.ID) {
        guard let index = state.shares.firstIndex(where: { $0.id == id }) else { return }
        state.shares[index].revokedAt = .now
    }

    private static func makeAccessCode() -> String {
        let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
        return String((0..<6).map { _ in alphabet.randomElement()! })
    }

    // MARK: Persistence

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder.bia.encode(state)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            assertionFailure("Persisting state failed: \(error)")
        }
    }
}

extension JSONEncoder {
    static let bia: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
}

extension JSONDecoder {
    static let bia: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
