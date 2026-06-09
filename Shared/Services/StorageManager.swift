import Foundation
import Combine
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Service responsible for reading device storage information
class StorageManager: ObservableObject {
    @Published var storageInfo: StorageInfo?
    @Published var categoryBreakdown: [StorageCategoryInfo] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var lastRefreshDate: Date?
    
    private var retryCount = 0
    private let maxRetries = 3
    
    init() {
        refresh()
        
        // Refresh storage data when app comes to foreground
        #if os(iOS)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        #endif
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    #if os(iOS)
    @objc private func handleForeground() {
        refresh()
    }
    #endif
    
    /// Refresh all storage data with retry logic
    func refresh() {
        isLoading = true
        errorMessage = nil
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            
            let info = self.fetchStorageInfo()
            
            // Retry on failure
            if info == nil && self.retryCount < self.maxRetries {
                self.retryCount += 1
                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.5) {
                    let retryInfo = self.fetchStorageInfo()
                    let categories = self.estimateCategoryBreakdown(from: retryInfo)
                    
                    DispatchQueue.main.async {
                        if let retryInfo = retryInfo {
                            self.storageInfo = retryInfo
                            self.categoryBreakdown = categories ?? []
                            self.errorMessage = nil
                            self.lastRefreshDate = Date()
                        }
                        self.isLoading = false
                        self.retryCount = 0
                        NotificationCenter.default.post(name: .storageRefreshed, object: nil)
                        self.checkForCriticalSpace(info: retryInfo)
                    }
                }
                return
            }
            
            let categories = self.estimateCategoryBreakdown(from: info)
            
            DispatchQueue.main.async {
                self.storageInfo = info
                self.categoryBreakdown = categories ?? []
                self.isLoading = false
                self.retryCount = 0
                
                if info != nil {
                    self.lastRefreshDate = Date()
                    self.errorMessage = nil
                } else if self.errorMessage == nil {
                    self.errorMessage = "Unable to read storage information. Please try again."
                }
                
                NotificationCenter.default.post(name: .storageRefreshed, object: nil)
                self.checkForCriticalSpace(info: info)
            }
        }
    }
    
    /// Check if storage is critically low and post a warning notification
    private func checkForCriticalSpace(info: StorageInfo?) {
        guard let info = info else { return }
        
        if info.freeSpace < 500_000_000 {
            NotificationCenter.default.post(
                name: .storageWarning,
                object: nil,
                userInfo: ["message": "Critical: Only \(info.freeFormatted) free! Apps may crash."]
            )
        } else if info.freeSpace < 1_000_000_000 {
            NotificationCenter.default.post(
                name: .storageWarning,
                object: nil,
                userInfo: ["message": "Warning: Storage very low (\(info.freeFormatted) free)"]
            )
        }
    }
    
    /// Fetch total, used, and free storage from the filesystem
    private func fetchStorageInfo() -> StorageInfo? {
        do {
            let homeURL = URL(fileURLWithPath: NSHomeDirectory())
            let resourceValues = try homeURL.resourceValues(forKeys: [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeAvailableCapacityKey
            ])
            
            let totalSpace = Int64(resourceValues.volumeTotalCapacity ?? 0)
            let freeSpace: Int64
            
            if let importantUsageAvailable = resourceValues.volumeAvailableCapacityForImportantUsage {
                freeSpace = importantUsageAvailable
            } else {
                freeSpace = Int64(resourceValues.volumeAvailableCapacity ?? 0)
            }
            
            let usedSpace = totalSpace - freeSpace
            
            // Validate data sanity
            guard totalSpace > 0 else {
                DispatchQueue.main.async { [weak self] in
                    self?.errorMessage = "Storage reports 0 total capacity. Device may be in an error state."
                }
                return nil
            }
            
            guard freeSpace >= 0 && usedSpace >= 0 else {
                DispatchQueue.main.async { [weak self] in
                    self?.errorMessage = "Storage data is inconsistent. Please restart the app."
                }
                return nil
            }
            
            return StorageInfo(
                totalSpace: totalSpace,
                usedSpace: usedSpace,
                freeSpace: freeSpace
            )
        } catch {
            DispatchQueue.main.async { [weak self] in
                self?.errorMessage = "Failed to read storage: \(error.localizedDescription)"
            }
            return nil
        }
    }
    
    /// Estimate storage breakdown by category
    private func estimateCategoryBreakdown(from info: StorageInfo?) -> [StorageCategoryInfo]? {
        guard let info = info else { return nil }
        
        let usedSpace = info.usedSpace
        
        #if os(macOS)
        return macOSCategoryBreakdown(totalUsed: usedSpace, freeSpace: info.freeSpace)
        #else
        return iOSCategoryBreakdown(totalUsed: usedSpace, freeSpace: info.freeSpace)
        #endif
    }
    
    // MARK: - iOS Estimation
    
    private func iOSCategoryBreakdown(totalUsed: Int64, freeSpace: Int64) -> [StorageCategoryInfo] {
        let appsEstimate = Int64(Double(totalUsed) * 0.40)
        let photosEstimate = Int64(Double(totalUsed) * 0.25)
        let systemEstimate = Int64(Double(totalUsed) * 0.20)
        let otherEstimate = totalUsed - appsEstimate - photosEstimate - systemEstimate
        
        return [
            StorageCategoryInfo(category: .apps, sizeBytes: appsEstimate),
            StorageCategoryInfo(category: .photos, sizeBytes: photosEstimate),
            StorageCategoryInfo(category: .system, sizeBytes: systemEstimate),
            StorageCategoryInfo(category: .other, sizeBytes: otherEstimate),
            StorageCategoryInfo(category: .available, sizeBytes: freeSpace)
        ]
    }
    
    // MARK: - macOS Disk Scanning
    
    private func macOSCategoryBreakdown(totalUsed: Int64, freeSpace: Int64) -> [StorageCategoryInfo] {
        #if os(macOS)
        let appsSize = directorySize(at: "/Applications")
        let photosSize = directorySize(at: NSHomeDirectory() + "/Pictures")
        let systemSize = estimateMacOSSystemSize()
        let otherSize = max(0, totalUsed - appsSize - photosSize - systemSize)
        
        return [
            StorageCategoryInfo(category: .apps, sizeBytes: appsSize),
            StorageCategoryInfo(category: .photos, sizeBytes: photosSize),
            StorageCategoryInfo(category: .system, sizeBytes: systemSize),
            StorageCategoryInfo(category: .other, sizeBytes: otherSize),
            StorageCategoryInfo(category: .available, sizeBytes: freeSpace)
        ]
        #else
        return iOSCategoryBreakdown(totalUsed: totalUsed, freeSpace: freeSpace)
        #endif
    }
    
    #if os(macOS)
    private func directorySize(at path: String) -> Int64 {
        let fileManager = FileManager.default
        var totalSize: Int64 = 0
        
        guard let enumerator = fileManager.enumerator(
            at: URL(fileURLWithPath: path),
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
    
    private func estimateMacOSSystemSize() -> Int64 {
        let systemPaths = ["/System", "/Library", NSHomeDirectory() + "/Library"]
        var total: Int64 = 0
        
        for path in systemPaths {
            if let contents = try? FileManager.default.contentsOfDirectory(atPath: path) {
                for item in contents.prefix(50) {
                    let itemPath = (path as NSString).appendingPathComponent(item)
                    var isDir: ObjCBool = false
                    if FileManager.default.fileExists(atPath: itemPath, isDirectory: &isDir) {
                        if !isDir.boolValue {
                            if let attrs = try? FileManager.default.attributesOfItem(atPath: itemPath),
                               let size = attrs[.size] as? Int64 {
                                total += size
                            }
                        } else {
                            total += 50_000_000
                        }
                    }
                }
            }
        }
        return total
    }
    #endif
}
