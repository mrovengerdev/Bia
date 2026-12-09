import Foundation

// MARK: - Identity

/// Sign in with Apple identity. Apple returns email/name only on the first authorization, so they are persisted here.
struct AppleSession: Codable, Equatable {
    var userID: String
    var email: String?
    var givenName: String?
    var familyName: String?
}

// MARK: - Patient registration (README step 1)

enum SexAtBirth: String, Codable, CaseIterable, Identifiable {
    case female, male
    var id: String { rawValue }
    var label: String {
        switch self {
        case .female: "Female"
        case .male: "Male"
        }
    }
}

struct PostalAddress: Codable, Equatable {
    var line1 = ""
    var line2 = ""
    var city = ""
    var state = ""
    var postalCode = ""
    var country = "US"

    var isComplete: Bool {
        ![line1, city, state, postalCode, country].contains { $0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var singleLine: String {
        [line1, line2, city, "\(state) \(postalCode)", country]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

struct PatientProfile: Codable, Equatable {
    var firstName = ""
    var lastName = ""
    var dateOfBirth = Calendar.current.date(byAdding: .year, value: -35, to: .now) ?? .now
    var sexAtBirth: SexAtBirth? = nil
    var email = ""
    var phone = ""
    var address = PostalAddress()
    /// Optional primary care provider, pre-filled as a share target.
    var primaryCareProvider = ""

    var fullName: String { "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces) }
    var initials: String {
        (firstName.prefix(1) + lastName.prefix(1)).uppercased()
    }
}

// MARK: - Journey (README steps 2–5)

/// Linear patient journey. Lab-side transitions (`sampleReceived` onward) are driven by `AppStore.advanceLab()`.
enum JourneyStage: Int, Codable, CaseIterable, Comparable {
    case orderKit, kitOrdered, kitActivated, sampleShipped, sampleReceived, sequencing, analysis, reportReady

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// The four-segment pipeline shown on Login (Sample · Sequence · Analysis · Care).
    var phase: PipelinePhase {
        switch self {
        case .orderKit, .kitOrdered, .kitActivated, .sampleShipped: .sample
        case .sampleReceived, .sequencing: .sequence
        case .analysis: .analysis
        case .reportReady: .care
        }
    }

    var title: String {
        switch self {
        case .orderKit: "Order your kit"
        case .kitOrdered: "Kit on the way"
        case .kitActivated: "Collect & ship sample"
        case .sampleShipped: "Sample in transit"
        case .sampleReceived: "Sample received"
        case .sequencing: "Sequencing"
        case .analysis: "Analysis"
        case .reportReady: "Report ready"
        }
    }
}

enum PipelinePhase: Int, CaseIterable, Identifiable {
    case sample, sequence, analysis, care
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .sample: "Sample"
        case .sequence: "Sequence"
        case .analysis: "Analysis"
        case .care: "Care"
        }
    }
}

struct KitOrder: Codable, Equatable, Identifiable {
    static let kitPriceCents = 29_500

    var id: String
    var placedAt: Date
    var amountCents: Int
    var shippingAddress: PostalAddress
    /// `PKPaymentToken.transactionIdentifier` from Apple Pay.
    var paymentTransactionID: String
    /// Processor charge id returned by the payments backend; nil when no backend is configured (DEBUG only).
    var chargeID: String?
}

struct Kit: Codable, Equatable {
    /// Printed on the collection tube, format `BIA-XXXX-XXXX` (A–Z, 0–9).
    var kitID: String
    var activatedAt: Date
    var sampleCollectedAt: Date?
    var sampleShippedAt: Date?
    var trackingNumber: String?

    static func normalize(_ raw: String) -> String {
        let chars = raw.uppercased().filter { $0.isLetter || $0.isNumber }
        let body = chars.hasPrefix("BIA") ? String(chars.dropFirst(3)) : String(chars)
        let trimmed = String(body.prefix(8))
        guard !trimmed.isEmpty else { return "" }
        let first = trimmed.prefix(4), second = trimmed.dropFirst(4)
        return second.isEmpty ? "BIA-\(first)" : "BIA-\(first)-\(second)"
    }

    static func isValid(_ id: String) -> Bool {
        id.wholeMatch(of: #/BIA-[A-Z0-9]{4}-[A-Z0-9]{4}/#) != nil
    }
}

struct LabEvent: Codable, Equatable, Identifiable {
    var id = UUID()
    var stage: JourneyStage
    var date: Date
    var note: String
}

// MARK: - Results (README step 4)

enum FindingCategory: String, Codable, CaseIterable, Identifiable {
    case cardiovascular, cancer, pharmacogenomics, metabolic, carrier
    var id: String { rawValue }
    var label: String {
        switch self {
        case .cardiovascular: "Cardiovascular"
        case .cancer: "Hereditary cancer"
        case .pharmacogenomics: "Pharmacogenomics"
        case .metabolic: "Metabolic"
        case .carrier: "Carrier screening"
        }
    }
}

enum Significance: String, Codable, CaseIterable {
    case pathogenic, likelyPathogenic, elevatedRisk, drugResponse, carrier, benign
    var label: String {
        switch self {
        case .pathogenic: "Pathogenic"
        case .likelyPathogenic: "Likely pathogenic"
        case .elevatedRisk: "Elevated risk"
        case .drugResponse: "Drug response"
        case .carrier: "Carrier"
        case .benign: "No variant found"
        }
    }

    /// Whether the finding should be surfaced as "needs attention".
    var isActionable: Bool { self != .benign && self != .carrier }
}

struct Likelihood: Codable, Equatable, Hashable {
    /// Your estimated lifetime risk, 0…1.
    var yourRisk: Double
    /// General-population lifetime risk, 0…1.
    var populationRisk: Double
    /// Plain-language explanation of what the numbers mean.
    var explanation: String
}

struct Finding: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var category: FindingCategory
    var title: String
    var gene: String
    var variant: String
    var zygosity: String
    var significance: Significance
    var summary: String
    var likelihood: Likelihood?
    var preventiveMeasures: [String]
    var potentialTreatments: [String]
}

struct GeneticReport: Codable, Equatable, Identifiable {
    var id: String
    var releasedAt: Date
    var coverage: Double
    var variantsCalled: Int
    var findings: [Finding]
}

// MARK: - Sharing (README steps 4–5)

struct ResearchConsent: Codable, Equatable {
    /// User has answered the post-results prompt at least once.
    var decided = false
    var optedIn = false
    var decidedAt: Date?
}

struct ReportShare: Codable, Equatable, Identifiable {
    enum Kind: String, Codable { case provider, researcher }

    var id = UUID()
    var kind: Kind
    var recipientName: String
    var recipientEmail: String
    var organization: String
    var sharedAt: Date
    var expiresAt: Date
    var revokedAt: Date?
    /// One-time access code the recipient needs alongside the link.
    var accessCode: String

    var isActive: Bool { revokedAt == nil && expiresAt > .now }
}

extension PatientProfile {
    private enum CodingKeys: String, CodingKey {
        case firstName, lastName, dateOfBirth, sexAtBirth, email, phone, address, primaryCareProvider
    }

    /// Tolerant decode: legacy or unknown `sexAtBirth` raw values decode as nil.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        firstName = try c.decodeIfPresent(String.self, forKey: .firstName) ?? firstName
        lastName = try c.decodeIfPresent(String.self, forKey: .lastName) ?? lastName
        dateOfBirth = try c.decodeIfPresent(Date.self, forKey: .dateOfBirth) ?? dateOfBirth
        sexAtBirth = (try? c.decodeIfPresent(String.self, forKey: .sexAtBirth)).flatMap { $0.flatMap(SexAtBirth.init(rawValue:)) }
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? email
        phone = try c.decodeIfPresent(String.self, forKey: .phone) ?? phone
        address = try c.decodeIfPresent(PostalAddress.self, forKey: .address) ?? address
        primaryCareProvider = try c.decodeIfPresent(String.self, forKey: .primaryCareProvider) ?? primaryCareProvider
    }
}
