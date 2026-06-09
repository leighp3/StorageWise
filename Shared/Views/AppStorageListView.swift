import SwiftUI

/// List view showing all apps sorted by storage usage
struct AppStorageListView: View {
    let apps: [AppStorageInfo]
    let isLoading: Bool
    @State private var searchText = ""
    @State private var selectedCategory: AppCategory?
    @State private var selectedApp: AppStorageInfo?
    
    var filteredApps: [AppStorageInfo] {
        var result = apps
        if let category = selectedCategory {
            result = result.filter { $0.category == category }
        }
        if !searchText.isEmpty {
            result = result.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
        return result
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Search bar
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search apps...", text: $searchText).textFieldStyle(.plain)
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.15)))
            .padding(.horizontal)
            
            // Category filter
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "All", isSelected: selectedCategory == nil) {
                        selectedCategory = nil
                    }
                    ForEach(AppCategory.allCases) { category in
                        FilterChip(title: category.rawValue, isSelected: selectedCategory == category) {
                            selectedCategory = category
                        }
                    }
                }
                .padding(.horizontal)
            }
            
            // App count
            HStack {
                Text("\(filteredApps.count) apps").font(.caption).foregroundStyle(.secondary)
                Spacer()
                let totalSize = filteredApps.reduce(0) { $0 + $1.sizeBytes }
                Text("Total: \(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            
            if isLoading {
                ProgressView("Scanning apps...").padding(.top, 20)
            } else if filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No apps found").font(.headline).foregroundStyle(.secondary)
                }
                .padding(.top, 40)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filteredApps) { app in
                        AppStorageRow(app: app)
                            .onTapGesture { selectedApp = app }
                    }
                }
                .padding(.horizontal)
            }
        }
        .sheet(item: $selectedApp) { app in
            AppDetailView(app: app)
        }
    }
}

// MARK: - Filter Chip

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(isSelected ? Color.accentColor : Color.gray.opacity(0.15)))
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - App Storage Row

struct AppStorageRow: View {
    let app: AppStorageInfo
    
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(colorForCategory(app.category).opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: app.icon)
                    .font(.title3)
                    .foregroundStyle(colorForCategory(app.category))
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name).font(.subheadline).fontWeight(.medium).lineLimit(1)
                Text(app.category.rawValue).font(.caption).foregroundStyle(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text(app.sizeFormatted).font(.subheadline).fontWeight(.semibold)
                GeometryReader { _ in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(colorForCategory(app.category))
                        .frame(width: sizeBarWidth(for: app), height: 3)
                }
                .frame(width: 60, height: 3)
            }
            
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
    }
    
    private func sizeBarWidth(for app: AppStorageInfo) -> CGFloat {
        let maxBytes: Double = 10_000_000_000
        let proportion = min(Double(app.sizeBytes) / maxBytes, 1.0)
        return CGFloat(proportion * 60)
    }
    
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
