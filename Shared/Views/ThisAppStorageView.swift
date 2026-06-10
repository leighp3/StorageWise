import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Shows the ONLY precise per-app data iOS allows: this app's own storage,
/// with a working cache cleaner. For all other apps, it guides the user to Settings.
struct ThisAppStorageView: View {
    @ObservedObject var analyzer: AppStorageAnalyzer

    @State private var showCacheCleared = false
    @State private var freedText = ""
    @State private var isClearing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {

            // MARK: This App (real, precise)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "internaldrive")
                        .foregroundStyle(.blue)
                    Text("This App (StorageWise)")
                        .font(.headline)
                    Spacer()
                    Text(analyzer.ownAppStorage.totalFormatted)
                        .font(.headline)
                        .foregroundStyle(.blue)
                }

                Text("These are real, measured values for StorageWise's own storage container.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Divider()

                StorageBreakdownRow(
                    title: "Documents & Data",
                    detail: "Saved data (kept when clearing cache)",
                    value: analyzer.ownAppStorage.documentsFormatted,
                    icon: "doc.fill",
                    color: .green
                )
                StorageBreakdownRow(
                    title: "Cache",
                    detail: "Temporary cached files (safe to clear)",
                    value: analyzer.ownAppStorage.cachesFormatted,
                    icon: "archivebox.fill",
                    color: .orange
                )
                StorageBreakdownRow(
                    title: "Temporary",
                    detail: "Scratch files (safe to clear)",
                    value: analyzer.ownAppStorage.tempFormatted,
                    icon: "clock.fill",
                    color: .purple
                )

                Divider()

                // Working cache cleaner
                Button(action: clearCache) {
                    HStack {
                        if isClearing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "trash")
                        }
                        Text(isClearing ? "Clearing..." : "Clear Cache (\(analyzer.ownAppStorage.clearableFormatted))")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(analyzer.ownAppStorage.clearable > 0 ? Color.orange : Color.gray.opacity(0.3))
                    )
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .disabled(analyzer.ownAppStorage.clearable == 0 || isClearing)

                if analyzer.ownAppStorage.clearable == 0 {
                    Text("No cache to clear right now.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
            .padding(.horizontal)

            // MARK: Other Apps (honest guidance)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "lock.shield")
                        .foregroundStyle(.blue)
                    Text("Managing Other Apps")
                        .font(.headline)
                }

                #if os(iOS)
                Text("For your privacy and security, iOS does not allow any third-party app (including this one) to read other apps' sizes or clear/delete them. Only Apple's Settings app can do that.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("Tap below to open Settings, then go to General > iPhone Storage to see every app's exact size and offload or delete it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button(action: openSettings) {
                    HStack {
                        Image(systemName: "gear")
                        Text("Open Settings")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.blue))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                #else
                Text("Switch to the macOS build to scan /Applications for real per-app sizes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                #endif
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.blue.opacity(0.05))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.blue.opacity(0.15), lineWidth: 0.5))
            )
            .padding(.horizontal)
        }
        .alert("Cache Cleared", isPresented: $showCacheCleared) {
            Button("OK") { }
        } message: {
            Text(freedText)
        }
    }

    // MARK: - Actions

    private func clearCache() {
        isClearing = true
        DispatchQueue.global(qos: .userInitiated).async {
            let freed = analyzer.clearOwnCache()
            DispatchQueue.main.async {
                freedText = freed > 0
                    ? "Freed \(ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)) of cache."
                    : "Cache was already empty."
                isClearing = false
                showCacheCleared = true
            }
        }
    }

    #if os(iOS)
    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    #endif
}

// MARK: - Breakdown Row

struct StorageBreakdownRow: View {
    let title: String
    let detail: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline).fontWeight(.medium)
                Text(detail).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Text(value).font(.subheadline).fontWeight(.semibold)
        }
    }
}
