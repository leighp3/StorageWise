import Foundation

/// Represents overall device/disk storage information
struct StorageInfo: Identifiable {
    let id = UUID()
    let totalSpace: Int64
    let usedSpace: Int64
    let freeSpace: Int64
    
    var usedPercentage: Double {
        guard totalSpace > 0 else { return 0 }
        return Double(usedSpace) / Double(totalSpace)
    }
    
    var freePercentage: Double {
        guard totalSpace > 0 else { return 0 }
        return Double(freeSpace) / Double(totalSpace)
    }
    
    var totalFormatted: String {
        ByteCountFormatter.string(fromByteCount: totalSpace, countStyle: .file)
    }
    
    var usedFormatted: String {
        ByteCountFormatter.string(fromByteCount: usedSpace, countStyle: .file)
    }
    
    var freeFormatted: String {
        ByteCountFormatter.string(fromByteCount: freeSpace, countStyle: .file)
    }
}

/// Represents storage usage for a single app
struct AppStorageInfo: Identifiable, Comparable {
    let id = UUID()
    let name: String
    let bundleIdentifier: String
    let sizeBytes: Int64
    let category: AppCategory
    let icon: String // SF Symbol name
    
    var sizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
    
    static func < (lhs: AppStorageInfo, rhs: AppStorageInfo) -> Bool {
        lhs.sizeBytes > rhs.sizeBytes // Sort largest first
    }
}

/// Categories of storage consumption
enum StorageCategory: String, CaseIterable, Identifiable {
    case apps = "Apps"
    case photos = "Photos & Media"
    case system = "System"
    case other = "Other"
    case available = "Available"
    
    var id: String { rawValue }
    
    var color: String {
        switch self {
        case .apps: return "blue"
        case .photos: return "purple"
        case .system: return "orange"
        case .other: return "gray"
        case .available: return "green"
        }
    }
    
    var icon: String {
        switch self {
        case .apps: return "square.grid.2x2"
        case .photos: return "photo.on.rectangle"
        case .system: return "gear"
        case .other: return "doc"
        case .available: return "externaldrive"
        }
    }
}

/// Category breakdown with size
struct StorageCategoryInfo: Identifiable {
    let id = UUID()
    let category: StorageCategory
    let sizeBytes: Int64
    
    var sizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

/// App category for grouping
enum AppCategory: String, CaseIterable, Identifiable {
    case social = "Social"
    case entertainment = "Entertainment"
    case productivity = "Productivity"
    case games = "Games"
    case utilities = "Utilities"
    case photos = "Photos & Video"
    case other = "Other"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .social: return "person.2"
        case .entertainment: return "tv"
        case .productivity: return "doc.text"
        case .games: return "gamecontroller"
        case .utilities: return "wrench"
        case .photos: return "camera"
        case .other: return "square.grid.2x2"
        }
    }
}
