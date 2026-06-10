import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Displays critical storage alerts and strained apps
struct StorageAlertsView: View {
    let alerts: [StorageAlert]
    let healthStatus: HealthStatus
    let strainedApps: [AppStrainInfo]
    let onAction: (AlertActionType) -> Void
    
    @State private var dismissedAlertIds: Set<UUID> = []
    
    var visibleAlerts: [StorageAlert] {
        alerts.filter { !dismissedAlertIds.contains($0.id) }
    }
    
    var body: some View {
        if visibleAlerts.isEmpty && strainedApps.isEmpty { EmptyView() }
        else {
            VStack(spacing: 12) {
                if healthStatus != .good {
                    HealthBannerView(status: healthStatus)
                }
                
                ForEach(visibleAlerts) { alert in
                    AlertCardView(alert: alert, onAction: { onAction(alert.actionType) }, onDismiss: {
                        withAnimation {
                            _ = dismissedAlertIds.insert(alert.id)
                        }
                    })
                }
                
                if !strainedApps.isEmpty {
                    StrainedAppsSection(apps: strainedApps, onAction: onAction)
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Health Banner

struct HealthBannerView: View {
    let status: HealthStatus
    @State private var isPulsing = false
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: status.icon)
                .font(.title2).foregroundStyle(status.color)
                .scaleEffect(isPulsing && status == .critical ? 1.15 : 1.0)
                .animation(status == .critical ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .default, value: isPulsing)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Storage Health: \(status.rawValue)").font(.subheadline).fontWeight(.bold).foregroundStyle(status.color)
                Text(status.description).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12).fill(status.color.opacity(0.1))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(status.color.opacity(0.3), lineWidth: 1))
        )
        .onAppear { isPulsing = true }
    }
}

// MARK: - Alert Card

struct AlertCardView: View {
    let alert: StorageAlert
    let onAction: () -> Void
    let onDismiss: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: alert.icon).font(.title3).foregroundStyle(alert.severity.color)
                VStack(alignment: .leading, spacing: 4) {
                    Text(alert.title).font(.subheadline).fontWeight(.bold)
                    Text(alert.message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary).padding(4)
                }
                .buttonStyle(.plain)
            }
            
            Button(action: onAction) {
                Text(alert.actionLabel)
                    .font(.caption).fontWeight(.semibold).frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(alert.severity.color))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12).fill(alert.severity.color.opacity(0.05))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(alert.severity.color.opacity(0.2), lineWidth: 1))
        )
    }
}

// MARK: - Strained Apps Section

struct StrainedAppsSection: View {
    let apps: [AppStrainInfo]
    let onAction: (AlertActionType) -> Void
    @State private var isExpanded = false
    
    var displayApps: [AppStrainInfo] { isExpanded ? apps : Array(apps.prefix(3)) }
    
    var totalRecoverable: String {
        ByteCountFormatter.string(fromByteCount: apps.reduce(0) { $0 + $1.estimatedRecoverable }, countStyle: .file)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "cpu").foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apps Straining Storage").font(.subheadline).fontWeight(.bold)
                    Text("Potential savings: \(totalRecoverable)").font(.caption).foregroundStyle(.green)
                }
                Spacer()
                if apps.count > 3 {
                    Button(action: { withAnimation { isExpanded.toggle() } }) {
                        Text(isExpanded ? "Less" : "More").font(.caption).foregroundStyle(.blue)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            Divider()
            
            ForEach(displayApps) { strainInfo in
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(strainInfo.severity.color.opacity(0.15)).frame(width: 32, height: 32)
                        Image(systemName: strainInfo.app.icon).font(.caption).foregroundStyle(strainInfo.severity.color)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strainInfo.app.name).font(.caption).fontWeight(.medium)
                        Text(strainInfo.reasons.joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(strainInfo.app.sizeFormatted).font(.caption).fontWeight(.semibold)
                        Text("~\(strainInfo.recoverableFormatted) reclaimable").font(.caption2).foregroundStyle(.green)
                    }
                }
            }
            
            Button(action: { onAction(.openStorageSettings) }) {
                HStack {
                    Image(systemName: "gear").font(.caption)
                    Text("Manage in Settings").font(.caption).fontWeight(.medium)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.blue.opacity(0.1)))
                .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.2), lineWidth: 1))
        )
    }
}
