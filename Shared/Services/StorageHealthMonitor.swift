import Foundation
import SwiftUI
import Combine

/// Monitors device storage health and generates warnings/alerts
class StorageHealthMonitor: ObservableObject {
    @Published var alerts: [StorageAlert] = []
    @Published var healthStatus: HealthStatus = .good
    @Published var strainedApps: [AppStrainInfo] = []
    
    // Thresholds
    static let criticalThresholdPercent: Double = 0.95  // 95% full = critical
    static let warningThresholdPercent: Double = 0.85   // 85% full = warning
    static let cautionThresholdPercent: Double = 0.75   // 75% full = caution
    static let appSizeStrainThreshold: Int64 = 2_000_000_000  // 2GB+ apps flagged
    static let cacheStrainThreshold: Int64 = 500_000_000      // 500MB+ cache flagged
    
    init() {}
    
    /// Run a full health check based on current storage data
    func performHealthCheck(storageInfo: StorageInfo?, apps: [AppStorageInfo]) {
        var newAlerts: [StorageAlert] = []
        var newStrainedApps: [AppStrainInfo] = []
        
        // 1. Check overall storage level
        if let info = storageInfo {
            let usedPercent = info.usedPercentage
            
            if usedPercent >= Self.criticalThresholdPercent {
                healthStatus = .critical
                newAlerts.append(StorageAlert(
                    id: UUID(),
                    severity: .critical,
                    title: "Storage Almost Full",
                    message: "Your device is \(Int(usedPercent * 100))% full. Only \(info.freeFormatted) remaining. Apps may crash, photos won't save, and iOS updates will fail.",
                    icon: "exclamationmark.triangle.fill",
                    actionLabel: "Free Space Now",
                    actionType: .openStorageSettings
                ))
            } else if usedPercent >= Self.warningThresholdPercent {
                healthStatus = .warning
                newAlerts.append(StorageAlert(
                    id: UUID(),
                    severity: .warning,
                    title: "Storage Running Low",
                    message: "Your device is \(Int(usedPercent * 100))% full with \(info.freeFormatted) remaining. Consider removing unused apps or clearing caches.",
                    icon: "exclamationmark.circle.fill",
                    actionLabel: "View Suggestions",
                    actionType: .showTips
                ))
            } else if usedPercent >= Self.cautionThresholdPercent {
                healthStatus = .caution
                newAlerts.append(StorageAlert(
                    id: UUID(),
                    severity: .info,
                    title: "Storage Over 75%",
                    message: "You've used \(info.usedFormatted) of \(info.totalFormatted). Monitor large apps to avoid running low.",
                    icon: "info.circle.fill",
                    actionLabel: "Review Apps",
                    actionType: .showApps
                ))
            } else {
                healthStatus = .good
            }
            
            // 2. Check for very low free space (under 1GB)
            if info.freeSpace < 1_000_000_000 && !newAlerts.contains(where: { $0.severity == .critical }) {
                newAlerts.append(StorageAlert(
                    id: UUID(),
                    severity: .critical,
                    title: "Less Than 1 GB Free",
                    message: "With only \(info.freeFormatted) free, your device may become unresponsive. iMessage, email, and app updates will fail.",
                    icon: "xmark.octagon.fill",
                    actionLabel: "Emergency Cleanup",
                    actionType: .openStorageSettings
                ))
                healthStatus = .critical
            }
        }
        
        // 3. Detect apps straining the system
        for app in apps {
            var strainReasons: [String] = []
            var severity: AlertSeverity = .info
            
            if app.sizeBytes >= Self.appSizeStrainThreshold {
                strainReasons.append("Using \(app.sizeFormatted) of storage")
                severity = app.sizeBytes >= 5_000_000_000 ? .warning : .info
            }
            
            let estimatedCache = Int64(Double(app.sizeBytes) * 0.2)
            if estimatedCache >= Self.cacheStrainThreshold {
                strainReasons.append("Estimated cache: \(ByteCountFormatter.string(fromByteCount: estimatedCache, countStyle: .file))")
            }
            
            if !strainReasons.isEmpty {
                newStrainedApps.append(AppStrainInfo(
                    app: app,
                    reasons: strainReasons,
                    severity: severity,
                    estimatedRecoverable: Int64(Double(app.sizeBytes) * 0.3)
                ))
            }
        }
        
        // 4. Check for System Data bloat
        if let systemDataApp = apps.first(where: { $0.name == "System Data" }) {
            if systemDataApp.sizeBytes >= 5_000_000_000 {
                newAlerts.append(StorageAlert(
                    id: UUID(),
                    severity: .warning,
                    title: "System Data is Large",
                    message: "System Data is using \(systemDataApp.sizeFormatted). This includes caches, logs, and temporary files. A restart or iOS update can help reduce this.",
                    icon: "gear.badge.questionmark",
                    actionLabel: "Learn More",
                    actionType: .showTips
                ))
            }
        }
        
        // 5. Check for pending iOS update consuming space
        if let updateApp = apps.first(where: { $0.name == "iOS Update" }) {
            if updateApp.sizeBytes >= 3_000_000_000 {
                newAlerts.append(StorageAlert(
                    id: UUID(),
                    severity: .info,
                    title: "Pending Update Using Space",
                    message: "A downloaded iOS update is using \(updateApp.sizeFormatted). Install it to reclaim this space, or delete it in Settings > General > iPhone Storage.",
                    icon: "arrow.down.circle.fill",
                    actionLabel: "Open Settings",
                    actionType: .openStorageSettings
                ))
            }
        }
        
        DispatchQueue.main.async {
            self.alerts = newAlerts
            self.strainedApps = newStrainedApps.sorted { $0.app.sizeBytes > $1.app.sizeBytes }
        }
    }
    
    /// Get the top N apps straining the system
    func topStrainedApps(count: Int = 5) -> [AppStrainInfo] {
        Array(strainedApps.prefix(count))
    }
    
    /// Calculate total recoverable space estimate
    var estimatedRecoverableSpace: Int64 {
        strainedApps.reduce(0) { $0 + $1.estimatedRecoverable }
    }
    
    var estimatedRecoverableFormatted: String {
        ByteCountFormatter.string(fromByteCount: estimatedRecoverableSpace, countStyle: .file)
    }
}

// MARK: - Models

enum HealthStatus: String {
    case good = "Good"
    case caution = "Caution"
    case warning = "Warning"
    case critical = "Critical"
    
    var color: Color {
        switch self {
        case .good: return .green
        case .caution: return .yellow
        case .warning: return .orange
        case .critical: return .red
        }
    }
    
    var icon: String {
        switch self {
        case .good: return "checkmark.circle.fill"
        case .caution: return "exclamationmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .critical: return "xmark.octagon.fill"
        }
    }
    
    var description: String {
        switch self {
        case .good: return "Your storage is healthy"
        case .caution: return "Storage is getting full"
        case .warning: return "Storage is running low"
        case .critical: return "Immediate action required"
        }
    }
}

enum AlertSeverity: Int, Comparable {
    case info = 0
    case warning = 1
    case critical = 2
    
    static func < (lhs: AlertSeverity, rhs: AlertSeverity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
    
    var color: Color {
        switch self {
        case .info: return .blue
        case .warning: return .orange
        case .critical: return .red
        }
    }
}

enum AlertActionType {
    case openStorageSettings
    case showTips
    case showApps
    case dismiss
}

struct StorageAlert: Identifiable {
    let id: UUID
    let severity: AlertSeverity
    let title: String
    let message: String
    let icon: String
    let actionLabel: String
    let actionType: AlertActionType
}

struct AppStrainInfo: Identifiable {
    var id: UUID { app.id }
    let app: AppStorageInfo
    let reasons: [String]
    let severity: AlertSeverity
    let estimatedRecoverable: Int64
    
    var recoverableFormatted: String {
        ByteCountFormatter.string(fromByteCount: estimatedRecoverable, countStyle: .file)
    }
}
