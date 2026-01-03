import SwiftUI

struct ScreenshotViewer: View {
    @EnvironmentObject private var library: LibraryViewModel
    @State var item: ScreenshotItem

    @State private var showTools: Bool = true
    @State private var showSettings: Bool = false
    @State private var selectedColor: Color = .red

    private let imageStore = ImageStore()

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { proxy in
                ScrollView([.vertical, .horizontal], showsIndicators: true) {
                    if let ui = imageStore.loadImage(filename: item.filename) {
                        let image = Image(uiImage: ui)
                        VStack(spacing: 0) {
                            image
                                .resizable()
                                .scaledToFit()
                                .overlay(
                                    GridOverlayView(
                                        spacing: item.settings.spacing,
                                        color: item.settings.color.swiftUIColor,
                                        showHorizontal: item.settings.showHorizontal,
                                        offset: CGSize(width: item.settings.offsetX, height: item.settings.offsetY)
                                    )
                                    .gesture(dragGesture)
                                )
                                .contentShape(Rectangle())
                                .onTapGesture { withAnimation(.easeInOut) { showTools.toggle() } }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 80) // space for toolbar
                        .background(Color.black.opacity(0.02))
                        .onAppear { selectedColor = item.settings.color.swiftUIColor }
                    } else {
                        Text("Image missing")
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                }
            }

            if showTools { toolbar }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSettings, onDismiss: { persist() }) {
            GridSettingsSheet(settings: $item.settings)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .toolbar { ToolbarItem(placement: .principal) { Text(item.title ?? "Viewer") } }
    }

    private var toolbar: some View {
        HStack(spacing: 18) {
            Button { showSettings = true } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .accessibilityLabel("Grid settings")

            ColorPicker("Grid Color", selection: Binding(get: { item.settings.color.swiftUIColor }, set: { new in
                item.settings.color = ColorCodable(color: new)
                persist()
            }))
            .labelsHidden()
            .accessibilityLabel("Pick grid color")

            Button {
                item.settings.showHorizontal.toggle()
                persist()
            } label: {
                Image(systemName: item.settings.showHorizontal ? "square.grid.3x3" : "rectangle.grid.1x2")
            }
            .accessibilityLabel("Toggle horizontal lines")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.bottom, 20)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                item.settings.offsetX = value.translation.width
                item.settings.offsetY = value.translation.height
            }
            .onEnded { _ in persist() }
    }

    private func persist() {
        var updated = item
        updated.lastUsed = Date()
        library.update(updated)
    }
}

struct GridOverlayView: View {
    var spacing: CGFloat
    var color: Color
    var showHorizontal: Bool
    var offset: CGSize

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Canvas { context, _ in
                let s = max(1, spacing.isFinite ? spacing : 8)
                let stroke = StrokeStyle(lineWidth: 1, lineCap: .square)
                var path = Path()

                // Vertical lines
                var x: CGFloat = (offset.width).truncatingRemainder(dividingBy: s)
                if x < 0 { x += s }
                while x <= size.width { path.move(to: CGPoint(x: floor(x)+0.5, y: 0)); path.addLine(to: CGPoint(x: floor(x)+0.5, y: size.height)); x += s }

                // Horizontal lines
                if showHorizontal {
                    var y: CGFloat = (offset.height).truncatingRemainder(dividingBy: s)
                    if y < 0 { y += s }
                    while y <= size.height { path.move(to: CGPoint(x: 0, y: floor(y)+0.5)); path.addLine(to: CGPoint(x: size.width, y: floor(y)+0.5)); y += s }
                }

                context.stroke(path, with: .color(color.opacity(0.9)), style: stroke)
            }
        }
        .allowsHitTesting(false)
    }
}

struct GridSettingsSheet: View {
    @Binding var settings: GridSettings

    private let presets: [CGFloat] = [5, 8, 10, 16]
    @State private var custom: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Grid Size") {
                    Picker("Spacing", selection: $settings.spacing) {
                        ForEach(presets, id: \.self) { value in
                            Text("\(Int(value)) px").tag(value)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Custom")
                        TextField("px", text: Binding(get: { custom }, set: { new in
                            custom = new
                            if let v = Double(new) { settings.spacing = max(1, CGFloat(v)) }
                        }))
                        .keyboardType(.numberPad)
                    }
                }

                Section("Grid Color") {
                    HStack(spacing: 12) {
                        ForEach([Color.red, .green, .blue, .yellow, .orange, .purple, .cyan, .white], id: \.self) { c in
                            Circle().fill(c)
                                .frame(width: 28, height: 28)
                                .overlay(Circle().stroke(Color.black.opacity(0.1), lineWidth: 1))
                                .onTapGesture { settings.color = ColorCodable(color: c) }
                        }
                        Spacer()
                        ColorPicker("", selection: Binding(get: { settings.color.swiftUIColor }, set: { settings.color = ColorCodable(color: $0) }))
                            .labelsHidden()
                    }
                }

                Section("Horizontal grid") {
                    Toggle("Show horizontal lines", isOn: $settings.showHorizontal)
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview("ScreenshotViewer") {
    let sample = ScreenshotItem(
        filename: "sample.jpg",
        thumbnailFilename: "sample_thumb.jpg",
        createdAt: Date(),
        lastUsed: Date(),
        title: "Sample",
        settings: GridSettings(spacing: 8, color: ColorCodable(color: .red), showHorizontal: true, offsetX: 0, offsetY: 0)
    )
    return NavigationStack {
        ScreenshotViewer(item: sample)
            .environmentObject(LibraryViewModel())
    }
}
