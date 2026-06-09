import Foundation

/// Custom notification names for StorageWise
extension Notification.Name {
    /// Posted when a storage warning is detected
    static let storageWarning = Notification.Name("StorageWise.storageWarning")
    
    /// Posted when storage data is refreshed
    static let storageRefreshed = Notification.Name("StorageWise.storageRefreshed")
    
    /// Posted when an app scan completes
    static let appScanCompleted = Notification.Name("StorageWise.appScanCompleted")
    
    /// Posted when cache is cleared
    static let cacheCleared = Notification.Name("StorageWise.cacheCleared")
}
