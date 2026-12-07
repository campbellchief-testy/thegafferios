import Foundation

public struct NativeAppleReadiness {
    private var accountID: Int?
    private var epoch: Int?
    private var server: String?
    public init() {}
    public mutating func accept(account: VerifiedAccount, wallet _: AppleWallet, epoch: Int, server: String) { accountID = account.id; self.epoch = epoch; self.server = server }
    public mutating func invalidate() { accountID = nil; epoch = nil; server = nil }
    public func permits(_ status: NativeSessionStatus) -> Bool {
        server == status.server && accountID != nil && status.account?.id == accountID && status.epoch == epoch && !status.uncertainAuthentication
    }
}
