import Foundation
import Combine

/// Detailed breakdown of THIS app's own storage (the only per-app data iOS allows us to read precisely)
struct OwnAppStorage {
    let documents: Int64
    let caches: Int64
    let temp: Int64

    var total: Int64 { documents + caches + temp }
    var clearable: Int64 { caches + temp } // documents are user data, not "cache"

    var documentsFormatted: String { ByteCountFormatter.string(fromByteCount: documents, countStyle: .file) }
    var cachesFormatted: String { ByteCountFormatter.string(fromByteCount: caches, countStyle: .file) }
    var tempFormatted: String { ByteCountFormatter.string(fromByteCount: temp, countStyle: .file) }
    var totalFormatted: String { ByteCountFormatter.string(fromByteCount: total, countStyle: .file) }
    var clearableFormatted: String { ByteCountFormatter.string(fromByteCount: clearable, countStyle: .file) }
}

/// Analyzes per-app storage usage.
///
/// IMPORTANT iOS LIMITATION:
/// iOS sandboxes every app. A third-party app CANNOT read the list of installed apps,
/// other apps' sizes, or clear/delete other apps. The only per-app storage we can read
/// and manage precisely is THIS app's own container. For everything else, we direct the
/// user to Settings, which is the only place with that access.
///
/// macOS is less restricted, so there we scan /Applications for real app sizes.
class AppStorageAnalyzer: ObservableObject {
    @Published var apps: [AppStorageInfo] = []
    @Published var ownAppStorage = OwnAppStorage(documents: 0, caches: 0, temp: 0)
    @Published var isLoading = false
    @Published var lastUpdated: Date?

    init() {
        analyze()
    }

    /// Perform storage analysis
    func analyze() {
        isLoading = true

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            // This is always real, on both platforms.
            let own = self.measureOwnAppStorage()

            let results: [AppStorageInfo]
            #if os(macOS)
            results = self.scanMacOSApplications()
            #else
            results = [] // iOS: we do NOT fabricate other apps' data
            #endif

            DispatchQueue.main.async {
                self.ownAppStorage = own
                self.apps = results.sorted()
                self.isLoading = false
                self.lastUpdated = Date()
                NotificationCenter.default.post(name: .appScanCompleted, object: nil)
            }
        }
    }

    // MARK: - Own App (Real, Precise, Both Platforms)

    /// Measure this app's real container usage, split by directory type.
    private func measureOwnAppStorage() -> OwnAppStorage {
        let fileManager = FileManager.default
        var documents: Int64 = 0
        var caches: Int64 = 0
        var temp: Int64 = 0

        if let docsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            documents = directorySize(url: docsURL)
        }
        if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            caches = directorySize(url: cachesURL)
        }
        temp = directorySize(url: URL(fileURLWithPath: NSTemporaryDirectory()))

        return OwnAppStorage(documents: documents, caches: caches, temp: temp)
    }

    // MARK: - macOS App Scanning (Real)

    #if os(macOS)
    private func scanMacOSApplications() -> [AppStorageInfo] {
        var results: [AppStorageInfo] = []
        let fileManager = FileManager.default
        let applicationsPath = "/Applications"

        guard let contents = try? fileManager.contentsOfDirectory(atPath: applicationsPath) else {
            return results
        }

        for item in contents {
            guard item.hasSuffix(".app") else { continue }

            let appPath = (applicationsPath as NSString).appendingPathComponent(item)
            let appURL = URL(fileURLWithPath: appPath)
            let size = directorySize(url: appURL)
            guard size > 0 else { continue }

            let appName = (item as NSString).deletingPathExtension
            let bundleId = getBundleIdentifier(at: appPath) ?? "unknown.\(appName.lowercased())"
            let category = categorizeApp(name: appName, bundleId: bundleId)

            results.append(AppStorageInfo(
                name: appName,
                bundleIdentifier: bundleId,
                sizeBytes: size,
                category: category,
                icon: category.icon
            ))
        }

        // Also scan ~/Applications
        let userAppsPath = NSHomeDirectory() + "/Applications"
        if let userContents = try? fileManager.contentsOfDirectory(atPath: userAppsPath) {
            for item in userContents where item.hasSuffix(".app") {
                let appPath = (userAppsPath as NSString).appendingPathComponent(item)
                let appURL = URL(fileURLWithPath: appPath)
                let size = directorySize(url: appURL)
                guard size > 0 else { continue }

                let appName = (item as NSString).deletingPathExtension
                let bundleId = getBundleIdentifier(at: appPath) ?? "unknown.\(appName.lowercased())"
                let category = categorizeApp(name: appName, bundleId: bundleId)

                results.append(AppStorageInfo(
                    name: appName,
                    bundleIdentifier: bundleId,
                    sizeBytes: size,
                    category: category,
                    icon: category.icon
                ))
            }
        }

        return results
    }

    private func getBundleIdentifier(at appPath: String) -> String? {
        let plistPath = (appPath as NSString).appendingPathComponent("Contents/Info.plist")
        guard let plist = NSDictionary(contentsOfFile: plistPath) else { return nil }
        return plist["CFBundleIdentifier"] as? String
    }

    private func categorizeApp(name: String, bundleId: String) -> AppCategory {
        let lowerName = name.lowercased()
        let lowerBundle = bundleId.lowercased()

        if lowerName.contains("photo") || lowerName.contains("camera") || lowerName.contains("image") {
            return .photos
        } else if lowerBundle.contains("game") || lowerName.contains("game") {
            return .games
        } else if lowerName.contains("music") || lowerName.contains("video") || lowerName.contains("player") || lowerName.contains("netflix") || lowerName.contains("spotify") {
            return .entertainment
        } else if lowerBundle.contains("social") || lowerName.contains("messenger") || lowerName.contains("whatsapp") || lowerName.contains("telegram") || lowerName.contains("instagram") {
            return .social
        } else if lowerName.contains("terminal") || lowerName.contains("utility") || lowerName.contains("system") {
            return .utilities
        } else {
            return .productivity
        }
    }
    #endif

    // MARK: - Cache Clearing (Real, This App Only)

    /// Clear this app's caches + temp directories. Returns bytes actually freed.
    @discardableResult
    func clearOwnCache() -> Int64 {
        let fileManager = FileManager.default
        var freedBytes: Int64 = 0

        if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            freedBytes += clearDirectory(at: cachesURL)
        }
        freedBytes += clearDirectory(at: URL(fileURLWithPath: NSTemporaryDirectory()))

        NotificationCenter.default.post(name: .cacheCleared, object: nil, userInfo: ["freedBytes": freedBytes])
        analyze() // refresh sizes
        return freedBytes
    }

    private func clearDirectory(at url: URL) -> Int64 {
        let fileManager = FileManager.default
        var freedBytes: Int64 = 0

        guard let contents = try? fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]
        ) else {
            return 0
        }

        for fileURL in contents {
            // Measure the item's full size (handles both files and sub-folders) before deleting.
            let isDirectory = (try? fileURL.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            if isDirectory {
                freedBytes += directorySize(url: fileURL)
            } else if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                freedBytes += Int64(size)
            }
            try? fileManager.removeItem(at: fileURL)
        }

        return freedBytes
    }

    // MARK: - Shared Utilities

    private func directorySize(url: URL) -> Int64 {
        let fileManager = FileManager.default
        var totalSize: Int64 = 0

        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles],
            errorHandler: nil
        ) else { return 0 }

        for case let fileURL as URL in enumerator {
            guard let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  resourceValues.isRegularFile == true,
                  let fileSize = resourceValues.fileSize else { continue }
            totalSize += Int64(fileSize)
        }

        return totalSize
    }
}
