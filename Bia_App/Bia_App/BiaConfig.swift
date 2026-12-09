import Foundation

enum BiaConfig {
    /// Must match `com.apple.developer.in-app-payments` in Bia_App.entitlements and a Merchant ID
    /// registered (with a Payment Processing Certificate) under the signing team.
    static let applePayMerchantID = "merchant.bio.bia.app"

    /// Backend that decrypts/charges the Apple Pay token (`POST`, JSON body). nil = not deployed yet.
    static let paymentsEndpoint: URL? = nil
}
