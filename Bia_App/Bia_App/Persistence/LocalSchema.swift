import Foundation
import SwiftData

/// Version 1 of the on-device store. Once shipped it must never change: a
/// model change adds a new version plus a stage in `LocalMigrationPlan`.
/// Every row is scoped by `ownerUserID` (the Apple user ID). CloudKit-safe
/// rules: every stored attribute is optional or defaulted and nothing is
/// unique. Nested values (addresses, the report) are `JSONEncoder.bia` data.
nonisolated enum LocalSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [LocalAccount.self, LocalProfile.self, LocalKitOrder.self, LocalKit.self,
         LocalLabEvent.self, LocalReport.self, LocalShare.self]
    }

    /// Sign-in identity and research consent. One per owner.
    @Model
    nonisolated final class LocalAccount {
        var ownerUserID: String = ""
        var email: String?
        var givenName: String?
        var familyName: String?
        var consentDecided: Bool = false
        var consentOptedIn: Bool = false
        var consentDecidedAt: Date?
        var createdAt: Date = Date(timeIntervalSince1970: 0)

        init() {}
    }

    @Model
    nonisolated final class LocalProfile {
        var ownerUserID: String = ""
        var firstName: String = ""
        var lastName: String = ""
        var dateOfBirth: Date = Date(timeIntervalSince1970: 0)
        /// `SexAtBirth` raw value; nil or an unknown value reads as unset.
        var sexAtBirthRaw: String?
        var email: String = ""
        var phone: String = ""
        /// `PostalAddress` JSON.
        var addressData: Data?
        var primaryCareProvider: String = ""

        init() {}
    }

    @Model
    nonisolated final class LocalKitOrder {
        var ownerUserID: String = ""
        var orderID: String = ""
        var placedAt: Date = Date(timeIntervalSince1970: 0)
        var amountCents: Int = 0
        /// `PostalAddress` JSON.
        var shippingAddressData: Data?
        var paymentTransactionID: String = ""
        var chargeID: String?

        init() {}
    }

    @Model
    nonisolated final class LocalKit {
        var ownerUserID: String = ""
        var kitID: String = ""
        var activatedAt: Date = Date(timeIntervalSince1970: 0)
        var sampleCollectedAt: Date?
        var sampleShippedAt: Date?
        var trackingNumber: String?

        init() {}
    }

    /// `position` carries timeline order.
    @Model
    nonisolated final class LocalLabEvent {
        var ownerUserID: String = ""
        var eventID: String = ""
        var position: Int = 0
        /// `JourneyStage` raw value.
        var stageRaw: Int = 0
        var date: Date = Date(timeIntervalSince1970: 0)
        var note: String = ""

        init() {}
    }

    @Model
    nonisolated final class LocalReport {
        var ownerUserID: String = ""
        var reportID: String = ""
        var releasedAt: Date = Date(timeIntervalSince1970: 0)
        /// `GeneticReport` JSON.
        var payload: Data?

        init() {}
    }

    /// `position` carries list order (newest first).
    @Model
    nonisolated final class LocalShare {
        var ownerUserID: String = ""
        var shareID: String = ""
        var position: Int = 0
        /// `ReportShare.Kind` raw value.
        var kindRaw: String = ""
        var recipientName: String = ""
        var recipientEmail: String = ""
        var organization: String = ""
        var sharedAt: Date = Date(timeIntervalSince1970: 0)
        var expiresAt: Date = Date(timeIntervalSince1970: 0)
        var revokedAt: Date?
        var accessCode: String = ""

        init() {}
    }
}

/// The schema the app opens. Point this at the newest version.
typealias LocalSchemaLatest = LocalSchemaV1

nonisolated enum LocalMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LocalSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

typealias LocalAccount = LocalSchemaV1.LocalAccount
typealias LocalProfile = LocalSchemaV1.LocalProfile
typealias LocalKitOrder = LocalSchemaV1.LocalKitOrder
typealias LocalKit = LocalSchemaV1.LocalKit
typealias LocalLabEvent = LocalSchemaV1.LocalLabEvent
typealias LocalReport = LocalSchemaV1.LocalReport
typealias LocalShare = LocalSchemaV1.LocalShare
