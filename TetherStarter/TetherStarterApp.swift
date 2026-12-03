import SwiftUI
import UniformTypeIdentifiers

@main
struct TetherStarterApp: App {
    var body: some Scene {
        WindowGroup("Tether") { ContentView() }
            .defaultSize(width: 1400, height: 900)
    }
}

struct ContentView: View {
    @StateObject private var camera = CameraController()
    @StateObject private var live = LiveViewController()

    @State private var mode: Mode = .live
    @State private var reference: NSImage?
    @State private var overlayOpacity = 0.35

    enum Mode: String, CaseIterable { case live = "Live", lastShot = "Last shot" }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            HStack(spacing: 0) {
                stage
                Divider()
                sidebar.frame(width: 300)
            }
        }
        // ⌘K shoots without touching the camera.
        .background(Button("") { camera.takePicture() }
            .keyboardShortcut("k", modifiers: .command).hidden())
        .onChange(of: camera.latestURL) { _, _ in mode = .lastShot }
    }

    // MARK: Main area: live feed or last shot, with the reference on top

    private var stage: some View {
        ZStack {
            Color.black
            switch mode {
            case .live:
                LiveVideoView(session: live.session)
            case .lastShot:
                if let img = camera.latestImage {
                    Image(nsImage: img).resizable().scaledToFit()
                } else {
                    Text("No shots yet").foregroundStyle(.secondary)
                }
            }
            if let reference {
                Image(nsImage: reference).resizable().scaledToFit()
                    .opacity(overlayOpacity)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.image, .fileURL], isTargeted: nil) { providers in
            loadReference(from: providers)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 16) {
            Picker("", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented).frame(width: 200)

            Picker("Video source", selection: $live.selectedID) {
                ForEach(live.sources, id: \.uniqueID) { Text($0.localizedName).tag(Optional($0.uniqueID)) }
            }
            .frame(width: 260)

            Spacer()

            Button {
                camera.takePicture()
            } label: {
                Label("Capture", systemImage: "camera.aperture")
            }
            .controlSize(.large)
            .disabled(!camera.canTakePicture)
            .help("⌘K")
        }
        .padding(10)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox("Camera") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(camera.cameraName ?? "Not connected").bold()
                    Text(camera.status).font(.caption).foregroundStyle(.secondary)
                    Button("Show in Finder") { camera.revealFolder() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("Reference overlay") {
                VStack(alignment: .leading, spacing: 8) {
                    if reference == nil {
                        Text("Drop a reference image on the view, or choose one.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Choose…") { chooseReference() }
                        if reference != nil { Button("Clear") { reference = nil } }
                    }
                    Slider(value: $overlayOpacity, in: 0...1) { Text("Opacity") }
                        .disabled(reference == nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("Log") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(camera.log.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.system(size: 10, design: .monospaced))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let err = live.error { Text(err).font(.caption).foregroundStyle(.red) }
        }
        .padding(12)
    }

    // MARK: Reference loading

    private func chooseReference() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url { reference = NSImage(contentsOf: url) }
    }

    private func loadReference(from providers: [NSItemProvider]) -> Bool {
        guard let p = providers.first else { return false }
        _ = p.loadObject(ofClass: URL.self) { url, _ in
            guard let url, let img = NSImage(contentsOf: url) else { return }
            DispatchQueue.main.async { reference = img }
        }
        return true
    }
}
