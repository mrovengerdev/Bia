import Foundation
import SwiftData

nonisolated enum LocalStoreMode: String, Sendable, Equatable {
    case localOnly
    case inMemory
}

/// On-device store. `AppStore` keeps working in memory if this cannot open.
nonisolated enum LocalStore {
    /// Set by `makeDefault`. Nil until that runs, or if the open throws.
    nonisolated(unsafe) private(set) static var mode: LocalStoreMode?

    static let storeName = "BiaLocal.store"

    static func makeContainer(mode: LocalStoreMode) throws -> ModelContainer {
        let schema = Schema(versionedSchema: LocalSchemaLatest.self)
        let configuration = try configuration(for: mode, schema: schema)
        return try ModelContainer(for: schema,
                                  migrationPlan: LocalMigrationPlan.self,
                                  configurations: configuration)
    }

    /// A store file at `url` with the shipping schema and migration plan.
    static func makeContainer(url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: LocalSchemaLatest.self)
        let configuration = ModelConfiguration(storeName, schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema,
                                  migrationPlan: LocalMigrationPlan.self,
                                  configurations: configuration)
    }

    /// A failed open returns nil — callers stay in memory.
    static func makeDefault() -> ModelContainer? {
        if let container = try? makeContainer(mode: .localOnly) {
            mode = .localOnly
            #if DEBUG
            print("LocalStore mode localOnly")
            #endif
            return container
        }
        mode = nil
        #if DEBUG
        print("LocalStore unavailable")
        #endif
        return nil
    }

    private static func configuration(for mode: LocalStoreMode, schema: Schema) throws -> ModelConfiguration {
        switch mode {
        case .localOnly:
            return ModelConfiguration(storeName,
                                      schema: schema,
                                      url: try storeURL(),
                                      cloudKitDatabase: .none)
        case .inMemory:
            return ModelConfiguration(storeName,
                                      schema: schema,
                                      isStoredInMemoryOnly: true,
                                      cloudKitDatabase: .none)
        }
    }

    private static func storeURL() throws -> URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = root.appendingPathComponent("Bia", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(storeName)
    }
}
