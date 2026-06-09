import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Detail view for a single app showing storage info and actions
struct AppDetailView: View {
    let app: AppStorageInfo
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirmation = false
    @State private var showCacheCleared = false
    @State private var freedSpace: String = ""
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // App Header
                    VStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20)
                                .fill(colorForCategory(app.category).opacity(0.15))
                                .frame(width: 80, height: 80)
                            Image(systemName: app.icon)
                                .font(.system(size: 36))
                                .foregroundStyle(colorForCategory(app.category))
                        }
                        Text(app.name).font(.title2).fontWeight(.bold)
                        Text(app.category.rawValue).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.top)
                    
                    // Storage Breakdown Card
                    VStack(spacing: 16) {
                        HStack {
                            Text("Storage Used").font(.headline)
                            Spacer()
                            Text(app.sizeFormatted).font(.title3).fontWeight(.bold)
                                .foregroundStyle(colorForCategory(app.category))
                        }
                        Divider()
                        VStack(spacing: 8) {
                            StorageDetailRow(title: "App Size", value: estimatedAppSize, icon: "app.fill")
                            StorageDetailRow(title: "Documents & Data", value: estimatedDocumentsSize, icon: "doc.fill")
                            StorageDetailRow(title: "Cache", value: estimatedCacheSize, icon: "archivebox.fill")
                        }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
                    .padding(.horizontal)
                    
                    // Actions
                    VStack(spacing: 12) {
                        Text("Actions").font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal)
                        
                        if app.bundleIdentifier == Bundle.main.bundleIdentifier {
                            ActionButton(title: "Clear App Cache", subtitle: "Remove temporary files and cached data", icon: "trash", color: .orange, action: clearOwnCache)
                        }
                        
                        #if os(iOS)
                        ActionButton(title: "View in iPhone Storage", subtitle: "Open Settings to manage this app", icon: "gear", color: .blue, action: openStorageSettings)
                        ActionButton(title: "Offload App", subtitle: "Remove app but keep documents & data", icon: "arrow.down.app", color: .purple, action: openStorageSettings)
                        ActionButton(title: "Delete App", subtitle: "Remove app and all data permanently", icon: "trash.fill", color: .red, action: { showDeleteConfirmation = true })
                        #endif
                        
                        #if os(macOS)
                        ActionButton(title: "Reveal in Finder", subtitle: "Open the app location in Finder", icon: "folder", color: .blue, action: revealInFinder)
                        ActionButton(title: "Move to Trash", subtitle: "Delete this app to free space", icon: "trash.fill", color: .red, action: { showDeleteConfirmation = true })
                        #endif
                    }
                    
                    // Tip
                    VStack(alignment: .leading, spacing: 8) {
                        Label("How to free this space", systemImage: "lightbulb").font(.subheadline).fontWeight(.semibold)
                        #if os(iOS)
                        Text("Go to **Settings > General > iPhone Storage** and tap on this app. You can offload it (keeps data) or delete it entirely.")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("Note: iOS restricts third-party apps from directly deleting other apps for security reasons.")
                            .font(.caption).foregroundStyle(.secondary)
                        #else
                        Text("Drag the app to Trash from Finder, or right-click and select 'Move to Trash'. Don't forget to empty the Trash afterward.")
                            .font(.caption).foregroundStyle(.secondary)
                        #endif
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.yellow.opacity(0.1)))
                    .padding(.horizontal)
                }
                .padding(.bottom, 32)
            }
            .navigationTitle("App Details")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Delete App", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Open Settings", role: .destructive) {
                    #if os(iOS)
                    openStorageSettings()
                    #else
                    revealInFinder()
                    #endif
                }
            } message: {
                #if os(iOS)
                Text("To delete \(app.name), you'll be taken to iPhone Storage settings where you can remove it safely.")
                #else
                Text("To delete \(app.name), it will be revealed in Finder where you can move it to Trash.")
                #endif
            }
            .alert("Cache Cleared", isPresented: $showCacheCleared) {
                Button("OK") { }
            } message: {
                Text("Successfully freed \(freedSpace) of cache data.")
            }
        }
    }
    
    // MARK: - Size Estimates
    
    private var estimatedAppSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(Double(app.sizeBytes) * 0.3), countStyle: .file)
    }
    private var estimatedDocumentsSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(Double(app.sizeBytes) * 0.5), countStyle: .file)
    }
    private var estimatedCacheSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(Double(app.sizeBytes) * 0.2), countStyle: .file)
    }
    
    // MARK: - Actions
    
    private func clearOwnCache() {
        let analyzer = AppStorageAnalyzer()
        let freed = analyzer.clearOwnCache()
        freedSpace = ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)
        showCacheCleared = true
    }
    
    #if os(iOS)
    private func openStorageSettings() {
        if let url = URL(string: "App-prefs:General&path=STORAGE_MGMT") {
            UIApplication.shared.open(url)
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    #endif
    
    #if os(macOS)
    private func revealInFinder() {
        let appPath = "/Applications/\(app.name).app"
        if FileManager.default.fileExists(atPath: appPath) {
            NSWorkspace.shared.selectFile(appPath, inFileViewerRootedAtPath: "/Applications")
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
        }
    }
    #endif
    
    private func colorForCategory(_ category: AppCategory) -> Color {
        switch category {
        case .social: return .blue
        case .entertainment: return .purple
        case .productivity: return .orange
        case .games: return .green
        case .utilities: return .gray
        case .photos: return .pink
        case .other: return .indigo
        }
    }
}

// MARK: - Storage Detail Row

struct StorageDetailRow: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 20)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline).fontWeight(.medium)
        }
    }
}

// MARK: - Action Button

struct ActionButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.title3).foregroundStyle(color).frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline).fontWeight(.medium).foregroundStyle(.primary)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
    }
}
