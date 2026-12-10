import AuthenticationServices
import Foundation
import Observation
import SwiftData

/// Single source of truth. The signed-in session lives in the Keychain; each user's
/// records are SwiftData rows keyed by their user ID, so sign-out keeps them and
/// different accounts never mix. Without a container everything stays in memory.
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
        didSet { if state != oldValue { writeThrough(from: oldValue) } }
    }

    /// Set by Login's "Activate an existing kit": after sign-in/registration, Home opens kit activation.
    var pendingKitActivation = false

    /// Retained for the lifetime of `context`.
    private let container: ModelContainer?
    private let context: ModelContext?
    private let keychain: KeychainStore

    private static let sessionKey = "session"

    init(container: ModelContainer? = LocalStore.makeDefault(), keychain: KeychainStore = .shared) {
        self.container = container
        self.context = container?.mainContext
        self.keychain = keychain
        state = State()
        importLegacyState()
        if let session = keychain.data(forKey: Self.sessionKey)
            .flatMap({ try? JSONDecoder.bia.decode(AppleSession.self, from: $0) }) {
            state = openAccount(session)
        }
    }

    #if DEBUG
    /// In-memory store for SwiftUI previews: no SwiftData rows, and assigning in `init`
    /// skips `didSet`, so the real Keychain session is never touched.
    init(preview state: State) {
        container = nil
        context = nil
        keychain = KeychainStore(service: "bio.bia.app.preview")
        self.state = state
    }
    #endif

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
        open(AppleSession(
            userID: credential.user,
            email: credential.email,
            givenName: credential.fullName?.givenName,
            familyName: credential.fullName?.familyName
        ))
    }

    #if DEBUG
    static let testAccountUserID = "bia-dev-test-account"

    /// Signs into a fixed local account; signing in again resumes its data.
    func signInWithTestAccount() {
        open(AppleSession(userID: Self.testAccountUserID, email: "test@bia.dev", givenName: "Test", familyName: "Account"))
    }
    #endif

    /// Signs out when Apple reports the credential revoked or unknown.
    func validateAppleCredential() async {
        guard let userID = state.session?.userID else { return }
        #if DEBUG
        if userID == Self.testAccountUserID { return }
        #endif
        let credentialState = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: userID)
        if credentialState == .revoked || credentialState == .notFound {
            signOut()
        }
    }

    /// Keeps on-device data so the same account can sign back in.
    func signOut() {
        state = State()
        pendingKitActivation = false
    }

    /// Removes the signed-in user's records from this device and signs out.
    func deleteAllData() {
        if let owner = state.session?.userID {
            delete(accountRows(owner))
            delete(profileRows(owner))
            delete(orderRows(owner))
            delete(kitRows(owner))
            delete(labEventRows(owner))
            delete(reportRows(owner))
            delete(shareRows(owner))
            save()
        }
        state = State()
        pendingKitActivation = false
    }

    /// Same user: merges the fields Apple sent. Another user: switches to their records.
    private func open(_ incoming: AppleSession) {
        if var session = state.session, session.userID == incoming.userID {
            Self.merge(incoming, into: &session)
            state.session = session
        } else {
            state = openAccount(incoming)
        }
    }

    /// Loads `incoming`'s records, creating the account row on first sign-in.
    private func openAccount(_ incoming: AppleSession) -> State {
        var loaded = loadState(for: incoming.userID)
        var session = loaded.session ?? AppleSession(userID: incoming.userID)
        Self.merge(incoming, into: &session)
        loaded.session = session
        writeAccount(session, consent: loaded.researchConsent)
        save()
        return loaded
    }

    private static func merge(_ incoming: AppleSession, into session: inout AppleSession) {
        if let email = incoming.email { session.email = email }
        if let given = incoming.givenName { session.givenName = given }
        if let family = incoming.familyName { session.familyName = family }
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

    /// Mirrors a state change to the Keychain session and the current user's rows.
    private func writeThrough(from old: State) {
        if state.session != old.session {
            if let session = state.session {
                if let data = try? JSONEncoder.bia.encode(session) {
                    keychain.set(data, forKey: Self.sessionKey)
                }
            } else {
                keychain.removeValue(forKey: Self.sessionKey)
            }
        }
        // An account switch loads rows rather than changing them.
        guard context != nil, let session = state.session, session.userID == old.session?.userID else { return }
        let owner = session.userID
        if session != old.session || state.researchConsent != old.researchConsent {
            writeAccount(session, consent: state.researchConsent)
        }
        if state.profile != old.profile { writeProfile(state.profile, owner: owner) }
        if state.order != old.order { writeOrder(state.order, owner: owner) }
        if state.kit != old.kit { writeKit(state.kit, owner: owner) }
        if state.labEvents != old.labEvents { writeLabEvents(state.labEvents, owner: owner) }
        if state.report != old.report { writeReport(state.report, owner: owner) }
        if state.shares != old.shares { writeShares(state.shares, owner: owner) }
        save()
    }

    /// One-time import of the pre-SwiftData single-file state; its session becomes the owner.
    private func importLegacyState() {
        let url = URL.applicationSupportDirectory.appending(path: "bia-state.json")
        guard context != nil, let data = try? Data(contentsOf: url) else { return }
        // Signed-out legacy data had no owner and was wiped by the next sign-in anyway.
        if let legacy = try? JSONDecoder.bia.decode(State.self, from: data), let session = legacy.session {
            let owner = session.userID
            writeAccount(session, consent: legacy.researchConsent)
            writeProfile(legacy.profile, owner: owner)
            writeOrder(legacy.order, owner: owner)
            writeKit(legacy.kit, owner: owner)
            writeLabEvents(legacy.labEvents, owner: owner)
            writeReport(legacy.report, owner: owner)
            writeShares(legacy.shares, owner: owner)
            guard save(), let sessionData = try? JSONEncoder.bia.encode(session) else { return }
            keychain.set(sessionData, forKey: Self.sessionKey)
        }
        try? FileManager.default.removeItem(at: url)
    }

    private func loadState(for owner: String) -> State {
        var loaded = State()
        if let account = accountRows(owner).first {
            loaded.session = AppleSession(userID: owner, email: account.email, givenName: account.givenName, familyName: account.familyName)
            loaded.researchConsent = ResearchConsent(decided: account.consentDecided, optedIn: account.consentOptedIn, decidedAt: account.consentDecidedAt)
        }
        if let row = profileRows(owner).first {
            var profile = PatientProfile()
            profile.firstName = row.firstName
            profile.lastName = row.lastName
            profile.dateOfBirth = row.dateOfBirth
            profile.sexAtBirth = row.sexAtBirthRaw.flatMap(SexAtBirth.init(rawValue:))
            profile.email = row.email
            profile.phone = row.phone
            profile.address = Self.decode(PostalAddress.self, row.addressData) ?? PostalAddress()
            profile.primaryCareProvider = row.primaryCareProvider
            loaded.profile = profile
        }
        if let row = orderRows(owner).first {
            loaded.order = KitOrder(
                id: row.orderID,
                placedAt: row.placedAt,
                amountCents: row.amountCents,
                shippingAddress: Self.decode(PostalAddress.self, row.shippingAddressData) ?? PostalAddress(),
                paymentTransactionID: row.paymentTransactionID,
                chargeID: row.chargeID
            )
        }
        if let row = kitRows(owner).first {
            loaded.kit = Kit(
                kitID: row.kitID,
                activatedAt: row.activatedAt,
                sampleCollectedAt: row.sampleCollectedAt,
                sampleShippedAt: row.sampleShippedAt,
                trackingNumber: row.trackingNumber
            )
        }
        loaded.labEvents = labEventRows(owner).compactMap { row in
            guard let stage = JourneyStage(rawValue: row.stageRaw) else { return nil }
            return LabEvent(id: UUID(uuidString: row.eventID) ?? UUID(), stage: stage, date: row.date, note: row.note)
        }
        loaded.report = reportRows(owner).first.flatMap { Self.decode(GeneticReport.self, $0.payload) }
        loaded.shares = shareRows(owner).compactMap { row in
            guard let kind = ReportShare.Kind(rawValue: row.kindRaw) else { return nil }
            return ReportShare(
                id: UUID(uuidString: row.shareID) ?? UUID(),
                kind: kind,
                recipientName: row.recipientName,
                recipientEmail: row.recipientEmail,
                organization: row.organization,
                sharedAt: row.sharedAt,
                expiresAt: row.expiresAt,
                revokedAt: row.revokedAt,
                accessCode: row.accessCode
            )
        }
        return loaded
    }

    private func writeAccount(_ session: AppleSession, consent: ResearchConsent) {
        guard context != nil else { return }
        let row = accountRows(session.userID).first ?? inserted(LocalAccount())
        if row.ownerUserID.isEmpty {
            row.ownerUserID = session.userID
            row.createdAt = .now
        }
        row.email = session.email
        row.givenName = session.givenName
        row.familyName = session.familyName
        row.consentDecided = consent.decided
        row.consentOptedIn = consent.optedIn
        row.consentDecidedAt = consent.decidedAt
    }

    private func writeProfile(_ profile: PatientProfile?, owner: String) {
        let rows = profileRows(owner)
        guard let profile else { return delete(rows) }
        let row = rows.first ?? inserted(LocalProfile())
        row.ownerUserID = owner
        row.firstName = profile.firstName
        row.lastName = profile.lastName
        row.dateOfBirth = profile.dateOfBirth
        row.sexAtBirthRaw = profile.sexAtBirth?.rawValue
        row.email = profile.email
        row.phone = profile.phone
        row.addressData = try? JSONEncoder.bia.encode(profile.address)
        row.primaryCareProvider = profile.primaryCareProvider
    }

    private func writeOrder(_ order: KitOrder?, owner: String) {
        let rows = orderRows(owner)
        guard let order else { return delete(rows) }
        let row = rows.first ?? inserted(LocalKitOrder())
        row.ownerUserID = owner
        row.orderID = order.id
        row.placedAt = order.placedAt
        row.amountCents = order.amountCents
        row.shippingAddressData = try? JSONEncoder.bia.encode(order.shippingAddress)
        row.paymentTransactionID = order.paymentTransactionID
        row.chargeID = order.chargeID
    }

    private func writeKit(_ kit: Kit?, owner: String) {
        let rows = kitRows(owner)
        guard let kit else { return delete(rows) }
        let row = rows.first ?? inserted(LocalKit())
        row.ownerUserID = owner
        row.kitID = kit.kitID
        row.activatedAt = kit.activatedAt
        row.sampleCollectedAt = kit.sampleCollectedAt
        row.sampleShippedAt = kit.sampleShippedAt
        row.trackingNumber = kit.trackingNumber
    }

    private func writeLabEvents(_ events: [LabEvent], owner: String) {
        delete(labEventRows(owner))
        for (position, event) in events.enumerated() {
            let row = inserted(LocalLabEvent())
            row.ownerUserID = owner
            row.eventID = event.id.uuidString
            row.position = position
            row.stageRaw = event.stage.rawValue
            row.date = event.date
            row.note = event.note
        }
    }

    private func writeReport(_ report: GeneticReport?, owner: String) {
        let rows = reportRows(owner)
        guard let report else { return delete(rows) }
        let row = rows.first ?? inserted(LocalReport())
        row.ownerUserID = owner
        row.reportID = report.id
        row.releasedAt = report.releasedAt
        row.payload = try? JSONEncoder.bia.encode(report)
    }

    private func writeShares(_ shares: [ReportShare], owner: String) {
        delete(shareRows(owner))
        for (position, share) in shares.enumerated() {
            let row = inserted(LocalShare())
            row.ownerUserID = owner
            row.shareID = share.id.uuidString
            row.position = position
            row.kindRaw = share.kind.rawValue
            row.recipientName = share.recipientName
            row.recipientEmail = share.recipientEmail
            row.organization = share.organization
            row.sharedAt = share.sharedAt
            row.expiresAt = share.expiresAt
            row.revokedAt = share.revokedAt
            row.accessCode = share.accessCode
        }
    }

    private func accountRows(_ owner: String) -> [LocalAccount] {
        rows(FetchDescriptor(predicate: #Predicate<LocalAccount> { $0.ownerUserID == owner }))
    }

    private func profileRows(_ owner: String) -> [LocalProfile] {
        rows(FetchDescriptor(predicate: #Predicate<LocalProfile> { $0.ownerUserID == owner }))
    }

    private func orderRows(_ owner: String) -> [LocalKitOrder] {
        rows(FetchDescriptor(predicate: #Predicate<LocalKitOrder> { $0.ownerUserID == owner }))
    }

    private func kitRows(_ owner: String) -> [LocalKit] {
        rows(FetchDescriptor(predicate: #Predicate<LocalKit> { $0.ownerUserID == owner }))
    }

    private func labEventRows(_ owner: String) -> [LocalLabEvent] {
        rows(FetchDescriptor(predicate: #Predicate<LocalLabEvent> { $0.ownerUserID == owner },
                             sortBy: [SortDescriptor(\.position)]))
    }

    private func reportRows(_ owner: String) -> [LocalReport] {
        rows(FetchDescriptor(predicate: #Predicate<LocalReport> { $0.ownerUserID == owner }))
    }

    private func shareRows(_ owner: String) -> [LocalShare] {
        rows(FetchDescriptor(predicate: #Predicate<LocalShare> { $0.ownerUserID == owner },
                             sortBy: [SortDescriptor(\.position)]))
    }

    private func rows<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) -> [T] {
        guard let context else { return [] }
        do {
            return try context.fetch(descriptor)
        } catch {
            assertionFailure("Fetching \(T.self) failed: \(error)")
            return []
        }
    }

    private func inserted<T: PersistentModel>(_ row: T) -> T {
        context?.insert(row)
        return row
    }

    private func delete<T: PersistentModel>(_ rows: [T]) {
        for row in rows { context?.delete(row) }
    }

    @discardableResult
    private func save() -> Bool {
        guard let context else { return false }
        do {
            try context.save()
            return true
        } catch {
            assertionFailure("Saving local store failed: \(error)")
            return false
        }
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data?) -> T? {
        data.flatMap { try? JSONDecoder.bia.decode(type, from: $0) }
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
