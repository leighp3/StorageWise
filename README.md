# StorageWise

A SwiftUI app for **iOS** and **macOS** that helps users understand and manage their device storage.

## Features

### Storage Dashboard
- **Circular storage gauge** - animated gradient ring showing used/free percentage
- **Real device storage data** - reads total, used, and available space via Apple's volume resource keys
- **Category breakdown** - visual bar chart showing Apps, Photos, System, and Other

### Health Monitor & Alerts
- **Multi-level warnings** at 75%, 85%, and 95% storage thresholds
- **Critical alerts** when less than 1GB free (pulsing animation)
- **System Data bloat detection** - warns when System Data exceeds 5GB
- **iOS Update space detection** - flags downloaded updates consuming space
- **App strain detection** - identifies apps >2GB and caches >500MB

### Per-App Storage Analysis
- **iOS**: Reference data for common large apps (iOS sandbox prevents reading other apps' storage)
- **macOS**: Real scanning of `/Applications` with actual file sizes
- **Search & filter** by category (Social, Entertainment, Productivity, Games, etc.)
- **Sorted by size** - largest consumers shown first

### App Management Actions
- **Clear own cache** - actually removes StorageWise's cached/temp files
- **Deep-link to Settings** (iOS) - opens iPhone Storage for the selected app
- **Offload guidance** - explains how to offload vs delete
- **Reveal in Finder** (macOS) - opens app location for manual deletion

### Error Handling
- **Retry logic** - automatically retries failed storage reads (3x with delay)
- **Data validation** - catches inconsistent/zero storage reports
- **Error state views** - clear UI for permission issues, timeouts, sandbox limits
- **Dismissible banners** - inline warnings that don't block the UI
- **Foreground refresh** - re-checks storage when app becomes active

### Storage Tips
- Actionable recommendations with estimated savings (1-20 GB each)
- One-tap buttons that open the correct system settings page

## Project Structure

```
StorageWise/
├── Package.swift                           # Swift Package definition
├── .gitignore
├── README.md
│
├── Shared/                                 # Both iOS + macOS targets
│   ├── Models/
│   │   ├── StorageInfo.swift              # StorageInfo, AppStorageInfo, categories
│   │   └── StorageTip.swift               # Tips model
│   ├── Services/
│   │   ├── StorageManager.swift           # Device storage reader (retry + validation)
│   │   ├── AppStorageAnalyzer.swift       # Per-app scanner
│   │   ├── StorageHealthMonitor.swift     # Health checks & alert generation
│   │   └── NotificationExtensions.swift   # Internal pub/sub notifications
│   ├── Views/
│   │   ├── StorageDashboardView.swift     # Main view (gauge + tabs + alerts)
│   │   ├── AppStorageListView.swift       # Searchable app list
│   │   ├── AppDetailView.swift            # App detail + action buttons
│   │   ├── StorageAlertsView.swift        # Alert cards + strained apps
│   │   ├── ErrorStateView.swift           # Error states + banners
│   │   └── StorageTipsView.swift          # Tips & recommendations
│   └── Assets.xcassets/
│
├── iOS/                                    # iOS target only
│   ├── StorageWiseApp_iOS.swift           # @main entry point
│   └── Info.plist
│
└── macOS/                                  # macOS target only
    ├── StorageWiseApp_macOS.swift          # @main entry point
    ├── Info.plist
    └── StorageWise.entitlements
```

## Setup in Xcode

### Option 1: Multiplatform App (Recommended)

1. Open Xcode → File → New → Project → **Multiplatform App**
2. Name it "StorageWise"
3. Delete the auto-generated `ContentView.swift` and `StorageWiseApp.swift`
4. Drag the `Shared/` folder into your project (add to BOTH targets)
5. Drag `iOS/StorageWiseApp_iOS.swift` → add to **iOS target only**
6. Drag `macOS/StorageWiseApp_macOS.swift` → add to **macOS target only**
7. Set deployment: iOS 16.0+, macOS 13.0+
8. Build & run!

### Option 2: Swift Package

1. Open `Package.swift` in Xcode
2. The shared library compiles for both platforms
3. Create app targets that import `StorageWiseCore`

## Requirements

- **iOS 16.0+** / **macOS 13.0+**
- **Xcode 15.0+**
- **Swift 5.9+**

## iOS Security Note

iOS sandboxing prevents third-party apps from reading other apps' storage. StorageWise:
- ✅ Reads **real** total/used/free device storage
- ✅ Reads & clears **its own** cache and documents
- ⚠️ Shows **estimated** per-app data (based on typical usage patterns)
- ➡️ Deep-links to **Settings > General > iPhone Storage** for actual management

The macOS version has full filesystem access and scans real app sizes.

## Privacy

- No data collection
- No network access required
- Only reads filesystem metadata
- No tracking or analytics
