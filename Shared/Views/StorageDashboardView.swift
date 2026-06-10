import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Main dashboard showing storage overview with circular gauge and category breakdown
struct StorageDashboardView: View {
    @StateObject private var storageManager = StorageManager()
    @StateObject private var appAnalyzer = AppStorageAnalyzer()
    @StateObject private var healthMonitor = StorageHealthMonitor()
    @State private var selectedTab: DashboardTab = .overview
    @State private var showErrorBanner = false
    @State private var errorBannerMessage = ""
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Error Banner (dismissible)
                    if showErrorBanner {
                        ErrorBannerView(
                            message: errorBannerMessage,
                            severity: .warning,
                            onDismiss: { withAnimation { showErrorBanner = false } }
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    
                    // Critical Alerts Section
                    if !healthMonitor.alerts.isEmpty || healthMonitor.healthStatus != .good {
                        StorageAlertsView(
                            alerts: healthMonitor.alerts,
                            healthStatus: healthMonitor.healthStatus,
                            strainedApps: healthMonitor.topStrainedApps(),
                            onAction: handleAlertAction
                        )
                    }
                    
                    // Storage Gauge
                    if let info = storageManager.storageInfo {
                        StorageGaugeView(storageInfo: info)
                            .padding(.top, 8)
                    } else if storageManager.isLoading {
                        ProgressView("Analyzing storage...")
                            .padding(.top, 40)
                    } else if let error = storageManager.errorMessage {
                        ErrorStateView(
                            error: .custom(title: "Storage Read Failed", message: error),
                            retryAction: { refreshAll() }
                        )
                    }
                    
                    // Tab Selector
                    Picker("View", selection: $selectedTab) {
                        ForEach(DashboardTab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    // Content based on selected tab
                    switch selectedTab {
                    case .overview:
                        CategoryBreakdownView(categories: storageManager.categoryBreakdown)
                    case .apps:
                        #if os(macOS)
                        // macOS can read real app sizes from /Applications
                        AppStorageListView(apps: appAnalyzer.apps, isLoading: appAnalyzer.isLoading)
                        #else
                        // iOS sandbox: show only real own-app data + Settings guidance
                        ThisAppStorageView(analyzer: appAnalyzer)
                        #endif
                    case .tips:
                        StorageTipsView()
                    }
                    
                    // iOS Sandbox Info Notice
                    #if os(iOS)
                    SandboxInfoNotice()
                    #endif
                }
                .padding(.bottom, 24)
            }
            .navigationTitle("StorageWise")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button(action: refreshAll) {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .refreshable {
                refreshAll()
            }
            .onAppear {
                runHealthCheck()
            }
            .onChange(of: storageManager.storageInfo?.usedSpace) { _ in
                runHealthCheck()
            }
            .onChange(of: appAnalyzer.apps.count) { _ in
                runHealthCheck()
            }
            .onReceive(NotificationCenter.default.publisher(for: .storageWarning)) { notification in
                if let message = notification.userInfo?["message"] as? String {
                    withAnimation {
                        errorBannerMessage = message
                        showErrorBanner = true
                    }
                }
            }
        }
    }
    
    // MARK: - Actions
    
    private func refreshAll() {
        storageManager.refresh()
        appAnalyzer.analyze()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            runHealthCheck()
        }
    }
    
    private func runHealthCheck() {
        healthMonitor.performHealthCheck(
            storageInfo: storageManager.storageInfo,
            apps: appAnalyzer.apps
        )
    }
    
    private func handleAlertAction(_ action: AlertActionType) {
        switch action {
        case .openStorageSettings:
            openStorageSettings()
        case .showTips:
            selectedTab = .tips
        case .showApps:
            selectedTab = .apps
        case .dismiss:
            break
        }
    }
    
    private func openStorageSettings() {
        #if os(iOS)
        if let url = URL(string: "App-prefs:General&path=STORAGE_MGMT") {
            UIApplication.shared.open(url)
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #elseif os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
            NSWorkspace.shared.open(url)
        }
        #endif
    }
}

// MARK: - Dashboard Tabs

enum DashboardTab: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case apps = "Apps"
    case tips = "Tips"
    
    var id: String { rawValue }
    var title: String { rawValue }
}

// MARK: - Storage Gauge View

struct StorageGaugeView: View {
    let storageInfo: StorageInfo
    
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 20)
                    .frame(width: 180, height: 180)
                
                Circle()
                    .trim(from: 0, to: storageInfo.usedPercentage)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [.blue, .purple, .red]),
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360 * storageInfo.usedPercentage)
                        ),
                        style: StrokeStyle(lineWidth: 20, lineCap: .round)
                    )
                    .frame(width: 180, height: 180)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 1.0), value: storageInfo.usedPercentage)
                
                VStack(spacing: 4) {
                    Text("\(Int(storageInfo.usedPercentage * 100))%")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                    Text("Used")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            HStack(spacing: 32) {
                StorageStatBadge(title: "Used", value: storageInfo.usedFormatted, color: .red)
                StorageStatBadge(title: "Free", value: storageInfo.freeFormatted, color: .green)
                StorageStatBadge(title: "Total", value: storageInfo.totalFormatted, color: .blue)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
        .padding(.horizontal)
    }
}

// MARK: - Storage Stat Badge

struct StorageStatBadge: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(value).font(.system(.callout, design: .rounded)).fontWeight(.semibold)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Category Breakdown View

struct CategoryBreakdownView: View {
    let categories: [StorageCategoryInfo]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Storage Breakdown")
                    .font(.headline)
                #if os(iOS)
                Spacer()
                Text("Estimated")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.secondary.opacity(0.15)))
                #endif
            }
            .padding(.horizontal)

            #if os(iOS)
            Text("Total, used, and free space above are exact. The category split below is an approximation — iOS doesn't expose exact category sizes to apps. See Settings > General > iPhone Storage for precise figures.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            #endif
            
            // Bar chart
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    ForEach(categories) { category in
                        if category.sizeBytes > 0 {
                            let totalBytes = categories.reduce(0) { $0 + $1.sizeBytes }
                            let proportion = CGFloat(category.sizeBytes) / CGFloat(max(totalBytes, 1))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(colorForCategory(category.category))
                                .frame(width: max(4, geometry.size.width * proportion))
                        }
                    }
                }
            }
            .frame(height: 12)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .padding(.horizontal)
            
            ForEach(categories) { category in
                HStack {
                    Image(systemName: category.category.icon)
                        .foregroundStyle(colorForCategory(category.category))
                        .frame(width: 24)
                    Text(category.category.rawValue).font(.subheadline)
                    Spacer()
                    Text(category.sizeFormatted).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.horizontal)
                .padding(.vertical, 4)
            }
        }
        .padding(.vertical)
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
        .padding(.horizontal)
    }
    
    private func colorForCategory(_ category: StorageCategory) -> Color {
        switch category {
        case .apps: return .blue
        case .photos: return .purple
        case .system: return .orange
        case .other: return .gray
        case .available: return .green
        }
    }
}

// MARK: - Sandbox Info Notice (iOS)

#if os(iOS)
struct SandboxInfoNotice: View {
    @AppStorage("hasSeenSandboxNotice") private var hasSeenNotice = false
    
    var body: some View {
        if !hasSeenNotice {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "shield.checkered").foregroundStyle(.blue)
                    Text("About App Data").font(.caption).fontWeight(.bold)
                    Spacer()
                    Button(action: { withAnimation { hasSeenNotice = true } }) {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                Text("Due to iOS security (sandboxing), per-app storage data shown is estimated. For exact data, visit Settings > General > iPhone Storage.")
                    .font(.caption2).foregroundStyle(.secondary)
                Text("StorageWise accurately reads total/free/used device storage and manages its own cache.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12).fill(Color.blue.opacity(0.05))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.blue.opacity(0.15), lineWidth: 0.5))
            )
            .padding(.horizontal)
        }
    }
}
#endif

#Preview {
    StorageDashboardView()
}
