import SwiftUI

/// Reusable error state view
struct ErrorStateView: View {
    let error: StorageError
    let retryAction: (() -> Void)?
    
    init(error: StorageError, retryAction: (() -> Void)? = nil) {
        self.error = error
        self.retryAction = retryAction
    }
    
    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle().fill(error.severity.color.opacity(0.1)).frame(width: 80, height: 80)
                Image(systemName: error.icon).font(.system(size: 36)).foregroundStyle(error.severity.color)
            }
            
            VStack(spacing: 8) {
                Text(error.title).font(.headline).multilineTextAlignment(.center)
                Text(error.message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 24)
            }
            
            if !error.suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Try this:").font(.caption).fontWeight(.semibold)
                    ForEach(error.suggestions, id: \.self) { suggestion in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "arrow.right.circle").font(.caption).foregroundStyle(.blue)
                            Text(suggestion).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.blue.opacity(0.05)))
                .padding(.horizontal)
            }
            
            if let retryAction = retryAction {
                Button(action: retryAction) {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                        Text("Try Again")
                    }
                    .font(.subheadline).fontWeight(.medium)
                    .padding(.horizontal, 24).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 32)
    }
}

// MARK: - Storage Error Model

struct StorageError: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let icon: String
    let severity: ErrorSeverity
    let suggestions: [String]
    
    enum ErrorSeverity {
        case warning, error, fatal
        var color: Color {
            switch self {
            case .warning: return .orange
            case .error: return .red
            case .fatal: return .red
            }
        }
    }
    
    static let permissionDenied = StorageError(
        title: "Permission Required",
        message: "StorageWise needs permission to read storage information.",
        icon: "lock.shield", severity: .error,
        suggestions: ["Go to Settings > StorageWise > Permissions", "Enable 'Read Storage Information'", "Restart the app"]
    )
    
    static let failedToReadStorage = StorageError(
        title: "Unable to Read Storage",
        message: "Could not retrieve storage information from the device.",
        icon: "externaldrive.badge.xmark", severity: .error,
        suggestions: ["Restart the app", "Check Settings > General > iPhone Storage", "Restart your device if the issue persists"]
    )
    
    static let sandboxRestriction = StorageError(
        title: "Limited Access",
        message: "iOS security restrictions prevent reading other apps' storage directly.",
        icon: "lock.rectangle", severity: .warning,
        suggestions: ["Storage data shown is estimated", "For accurate per-app data, go to Settings > General > iPhone Storage", "macOS version provides more detailed scanning"]
    )
    
    static let lowMemory = StorageError(
        title: "Low Memory Warning",
        message: "The device is running low on available memory.",
        icon: "memorychip", severity: .warning,
        suggestions: ["Close other apps to free memory", "Restart your device", "Delete unused apps"]
    )
    
    static let scanTimeout = StorageError(
        title: "Scan Took Too Long",
        message: "The storage scan could not complete in a reasonable time.",
        icon: "clock.badge.exclamationmark", severity: .warning,
        suggestions: ["Try scanning again", "Close other running apps", "Restart the app"]
    )
    
    static func custom(title: String, message: String) -> StorageError {
        StorageError(title: title, message: message, icon: "exclamationmark.circle", severity: .error,
                     suggestions: ["Try restarting the app", "Contact support if the issue persists"])
    }
}

// MARK: - Inline Error Banner

struct ErrorBannerView: View {
    let message: String
    let severity: StorageError.ErrorSeverity
    let onDismiss: (() -> Void)?
    
    init(message: String, severity: StorageError.ErrorSeverity = .warning, onDismiss: (() -> Void)? = nil) {
        self.message = message
        self.severity = severity
        self.onDismiss = onDismiss
    }
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: severity == .error ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(severity.color)
            Text(message).font(.caption).foregroundStyle(.primary)
            Spacer()
            if let onDismiss = onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark").font(.caption2).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8).fill(severity.color.opacity(0.1))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(severity.color.opacity(0.3), lineWidth: 0.5))
        )
        .padding(.horizontal)
    }
}
