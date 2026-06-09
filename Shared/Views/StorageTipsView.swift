import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// View displaying actionable tips for freeing storage
struct StorageTipsView: View {
    let tips: [StorageTip] = StorageTipsView.generateTips()
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Free Up Space").font(.headline).padding(.horizontal)
            Text("Quick actions to reclaim storage on your device")
                .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal)
            
            ForEach(tips) { tip in
                TipCard(tip: tip)
            }
        }
        .padding(.vertical)
    }
    
    static func generateTips() -> [StorageTip] {
        [
            StorageTip(title: "Offload Unused Apps", description: "Automatically remove apps you haven't used recently while keeping their data.", potentialSavings: "1-5 GB", icon: "arrow.down.app", action: .offloadApps),
            StorageTip(title: "Optimize Photos", description: "Enable iCloud Photos with 'Optimize iPhone Storage' to keep smaller versions on device.", potentialSavings: "5-20 GB", icon: "photo.on.rectangle.angled", action: .openPhotosSettings),
            StorageTip(title: "Clear Safari Cache", description: "Remove website data, history, and cached files from Safari.", potentialSavings: "500 MB - 2 GB", icon: "safari", action: .openSettings),
            StorageTip(title: "Review Large Attachments", description: "Check Messages for large photos, videos, and attachments.", potentialSavings: "1-10 GB", icon: "paperclip", action: .reviewLargeFiles),
            StorageTip(title: "Clear App Caches", description: "Many apps store cached data that grows over time. Deleting and reinstalling resets this.", potentialSavings: "1-5 GB", icon: "archivebox", action: .clearCache),
            StorageTip(title: "Delete Old Podcasts & Music", description: "Remove downloaded podcasts and songs. Stream instead of downloading.", potentialSavings: "2-8 GB", icon: "music.note", action: .openSettings),
        ]
    }
}

// MARK: - Tip Card

struct TipCard: View {
    let tip: StorageTip
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Image(systemName: tip.icon).font(.title2).foregroundStyle(.blue).frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tip.title).font(.subheadline).fontWeight(.semibold)
                    Text(tip.description).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                }
                Spacer()
            }
            
            HStack {
                Label("Saves \(tip.potentialSavings)", systemImage: "internaldrive")
                    .font(.caption).foregroundStyle(.green)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Color.green.opacity(0.1)))
                Spacer()
                Button(action: { performTipAction(tip.action) }) {
                    Text(tip.action.actionLabel)
                        .font(.caption).fontWeight(.medium)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(Color.accentColor))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
        .padding(.horizontal)
    }
    
    private func performTipAction(_ action: TipAction) {
        #if os(iOS)
        switch action {
        case .openSettings, .offloadApps:
            if let url = URL(string: "App-prefs:General&path=STORAGE_MGMT") {
                UIApplication.shared.open(url)
            }
        case .openPhotosSettings:
            if let url = URL(string: "App-prefs:Photos") {
                UIApplication.shared.open(url)
            }
        case .clearCache, .reviewLargeFiles:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        }
        #elseif os(macOS)
        switch action {
        case .openSettings, .offloadApps:
            if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
                NSWorkspace.shared.open(url)
            }
        case .openPhotosSettings:
            if let url = URL(string: "x-apple.systempreferences:com.apple.preferences.icloud") {
                NSWorkspace.shared.open(url)
            }
        case .clearCache:
            let cachesPath = NSHomeDirectory() + "/Library/Caches"
            NSWorkspace.shared.open(URL(fileURLWithPath: cachesPath))
        case .reviewLargeFiles:
            if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
                NSWorkspace.shared.open(url)
            }
        }
        #endif
    }
}
