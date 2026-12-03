import AVFoundation
import SwiftUI

/// Shows the HDMI capture card (e.g. Elgato Cam Link) as live view.
final class LiveViewController: ObservableObject {
    @Published var sources: [AVCaptureDevice] = []
    @Published var selectedID: String? { didSet { start() } }
    @Published var error: String?

    let session = AVCaptureSession()

    init() {
        refresh()
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                if !granted { self.error = "Camera access denied in System Settings > Privacy." }
                self.refresh()
                if self.selectedID == nil { self.selectedID = self.sources.first?.uniqueID }
            }
        }
    }

    func refresh() {
        var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera]
        if #available(macOS 14.0, *) { types.append(.external) } else { types.append(.externalUnknown) }
        sources = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video,
                                                   position: .unspecified).devices
    }

    private func start() {
        guard let id = selectedID, let device = AVCaptureDevice(uniqueID: id) else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            self.session.beginConfiguration()
            self.session.inputs.forEach { self.session.removeInput($0) }
            do {
                let input = try AVCaptureDeviceInput(device: device)
                if self.session.canAddInput(input) { self.session.addInput(input) }
                self.session.sessionPreset = .high
            } catch {
                DispatchQueue.main.async { self.error = error.localizedDescription }
            }
            self.session.commitConfiguration()
            if !self.session.isRunning { self.session.startRunning() }
        }
    }
}

struct LiveVideoView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspect
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
