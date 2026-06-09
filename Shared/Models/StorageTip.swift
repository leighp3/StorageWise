import Foundation

/// Tips and recommendations for freeing storage
struct StorageTip: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let potentialSavings: String
    let icon: String
    let action: TipAction
}

enum TipAction {
    case openSettings
    case openPhotosSettings
    case clearCache
    case offloadApps
    case reviewLargeFiles
    
    var actionLabel: String {
        switch self {
        case .openSettings: return "Open Settings"
        case .openPhotosSettings: return "Manage Photos"
        case .clearCache: return "Clear Cache"
        case .offloadApps: return "Offload Apps"
        case .reviewLargeFiles: return "Review Files"
        }
    }
}
