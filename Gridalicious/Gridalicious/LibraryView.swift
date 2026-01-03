import SwiftUI
import PhotosUI

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @State private var showPicker = false
    @State private var selection: PhotosPickerItem? = nil

    private let grid = [GridItem(.adaptive(minimum: 120), spacing: 12)]

    var body: some View {
        VStack {
            if library.items.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVGrid(columns: grid, spacing: 12) {
                        ForEach(library.items) { item in
                            NavigationLink(value: item) {
                                ThumbnailCell(item: item)
                            }
                            .contextMenu {
                                Button(role: .destructive) { library.delete(item: item) } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .bottomBar) {
                PhotosPicker(selection: $selection, matching: .images) {
                    Label("Import", systemImage: "plus")
                }
                .accessibilityLabel("Import screenshot")
            }
        }
        .navigationDestination(for: ScreenshotItem.self) { item in
            ScreenshotViewer(item: item)
        }
        .onChange(of: selection) { _, newValue in
            Task { await library.importImage(from: newValue) }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No screenshots yet")
                .font(.headline)
            Text("Tap the plus to import from Photos")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(40)
    }
}

struct ThumbnailCell: View {
    let item: ScreenshotItem
    private let imageStore = ImageStore()

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let ui = imageStore.loadImage(filename: item.thumbnailFilename) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 140)
                    .clipped()
                    .cornerRadius(10)
            } else {
                Rectangle().fill(Color.secondary.opacity(0.2))
                    .frame(height: 140)
                    .overlay(
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    )
                    .cornerRadius(10)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
        )
        .accessibilityLabel(item.title ?? "Screenshot")
    }
}
