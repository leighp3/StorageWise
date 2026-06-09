import Foundation
import Combine

/// Analyzes per-app storage usage
/// iOS: Uses estimated data since sandbox prevents reading other apps' storage
/// macOS: Scans /Applications directory for real app sizes
class AppStorageAnalyzer: ObservableObject {
    @Published var apps: [AppStorageInfo] = []
    @Published var isLoading = false
    @Published var lastUpdated: Date?
    
    init() {
        analyze()
    }
    
    /// Perform storage analysis
    func analyze() {
        isLoading = true
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let results: [AppStorageInfo]
            
            #if os(macOS)
            results = self?.scanMacOSApplications() ?? []
            #else
            results = self?.getiOSAppEstimates() ?? []
            #endif
            
            DispatchQueue.main.async {
                self?.apps = results.sorted()
                self?.isLoading = false
                self?.lastUpdated = Date()
                NotificationCenter.default.post(name: .appScanCompleted, object: nil)
            }
        }
    }
    
    // MARK: - iOS App Estimates
    
    private func getiOSAppEstimates() -> [AppStorageInfo] {
        var results: [AppStorageInfo] = []
        
        // Read own app's actual storage
        let ownAppSize = getOwnAppStorageSize()
        results.append(AppStorageInfo(
            name: "StorageWise",
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "com.storagewise.app",
            sizeBytes: ownAppSize,
            category: .utilities,
            icon: "internaldrive"
        ))
        
        // Common apps with typical storage footprints (reference data)
        let commonApps: [(String, String, Int64, AppCategory, String)] = [
            ("Photos", "com.apple.mobileslideshow", 4_500_000_000, .photos, "photo.on.rectangle"),
            ("Messages", "com.apple.MobileSMS", 2_800_000_000, .social, "message"),
            ("Safari", "com.apple.mobilesafari", 1_200_000_000, .utilities, "safari"),
            ("Mail", "com.apple.mobilemail", 800_000_000, .productivity, "envelope"),
            ("Music", "com.apple.Music", 3_200_000_000, .entertainment, "music.note"),
            ("Podcasts", "com.apple.podcasts", 1_500_000_000, .entertainment, "mic"),
            ("Instagram", "com.burbn.instagram", 1_800_000_000, .social, "camera"),
            ("TikTok", "com.zhiliaoapp.musically", 2_100_000_000, .entertainment, "play.rectangle"),
            ("YouTube", "com.google.ios.youtube", 1_600_000_000, .entertainment, "play.circle"),
            ("WhatsApp", "net.whatsapp.WhatsApp", 2_400_000_000, .social, "phone.bubble"),
            ("Facebook", "com.facebook.Facebook", 1_900_000_000, .social, "person.2"),
            ("Spotify", "com.spotify.client", 2_800_000_000, .entertainment, "waveform"),
            ("Netflix", "com.netflix.Netflix", 1_400_000_000, .entertainment, "tv"),
            ("Maps", "com.apple.Maps", 900_000_000, .utilities, "map"),
            ("Twitter/X", "com.atebits.Tweetie2", 1_100_000_000, .social, "bubble.left"),
            ("Snapchat", "com.toyopagroup.picaboo", 1_300_000_000, .social, "camera.viewfinder"),
            ("Google Maps", "com.google.Maps", 1_050_000_000, .utilities, "location"),
            ("Telegram", "ph.telegra.Telegraph", 1_700_000_000, .social, "paperplane"),
            ("System Data", "com.apple.system", 8_000_000_000, .utilities, "gear"),
            ("iOS Update", "com.apple.SoftwareUpdate", 5_500_000_000, .utilities, "arrow.down.circle"),
        ]
        
        for (name, bundle, size, category, icon) in commonApps {
            results.append(AppStorageInfo(
                name: name,
                bundleIdentifier: bundle,
                sizeBytes: size,
                category: category,
                icon: icon
            ))
        }
        
        return results
    }
    
    /// Get actual storage size of our own app
    private func getOwnAppStorageSize() -> Int64 {
        var totalSize: Int64 = 0
        let fileManager = FileManager.default
        
        if let docsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            totalSize += directorySize(url: docsURL)
        }
        if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            totalSize += directorySize(url: cachesURL)
        }
        let tmpURL = URL(fileURLWithPath: NSTemporaryDirectory())
        totalSize += directorySize(url: tmpURL)
        
        return totalSize
    }
    
    // MARK: - macOS App Scanning
    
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
    #endif
    
    // MARK: - Utilities
    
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
    
    /// Clear our own app's cache
    func clearOwnCache() -> Int64 {
        let fileManager = FileManager.default
        var freedBytes: Int64 = 0
        
        if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            freedBytes += clearDirectory(at: cachesURL)
        }
        let tmpURL = URL(fileURLWithPath: NSTemporaryDirectory())
        freedBytes += clearDirectory(at: tmpURL)
        
        NotificationCenter.default.post(name: .cacheCleared, object: nil, userInfo: ["freedBytes": freedBytes])
        analyze()
        
        return freedBytes
    }
    
    private func clearDirectory(at url: URL) -> Int64 {
        let fileManager = FileManager.default
        var freedBytes: Int64 = 0
        
        guard let contents = try? fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        
        for fileURL in contents {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                freedBytes += Int64(size)
            }
            try? fileManager.removeItem(at: fileURL)
        }
        
        return freedBytes
    }
}
