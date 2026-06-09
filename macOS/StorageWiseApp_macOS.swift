import SwiftUI

@main
struct StorageWiseApp_macOS: App {
    var body: some Scene {
        WindowGroup {
            StorageDashboardView()
                .frame(minWidth: 600, minHeight: 500)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 700, height: 600)
    }
}
