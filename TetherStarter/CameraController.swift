import AppKit
import Foundation
import ImageCaptureCore

/// Finds the camera over USB, opens a session, fires the shutter,
/// and downloads every new shot into `saveFolder`.
final class CameraController: NSObject, ObservableObject {
    @Published var status = "Looking for camera…"
    @Published var cameraName: String?
    @Published var canTakePicture = false
    @Published var latestImage: NSImage?
    @Published var latestURL: URL?
    @Published var log: [String] = []

    let saveFolder: URL
    private let browser = ICDeviceBrowser()
    private var camera: ICCameraDevice?
    /// Items present before this is true were already on the card; ignore them.
    private var catalogReady = false

    override init() {
        let day = ISO8601DateFormatter.string(from: Date(), timeZone: .current,
                                              formatOptions: [.withFullDate])
        saveFolder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures/Tether/\(day)", isDirectory: true)
        super.init()
        try? FileManager.default.createDirectory(at: saveFolder, withIntermediateDirectories: true)

        browser.delegate = self
        let mask = ICDeviceTypeMask.camera.rawValue | ICDeviceLocationTypeMask.local.rawValue
        browser.browsedDeviceTypeMask = ICDeviceTypeMask(rawValue: mask)!

        browser.requestControlAuthorization { _ in
            self.browser.requestContentsAuthorization { _ in
                DispatchQueue.main.async { self.browser.start() }
            }
        }
    }

    func takePicture() {
        guard let camera else { return }
        note("Shutter")
        camera.requestTakePicture()
    }

    func revealFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([latestURL ?? saveFolder])
    }

    // MARK: - Helpers

    private func note(_ s: String) {
        DispatchQueue.main.async {
            self.log.insert("\(Date().formatted(date: .omitted, time: .standard))  \(s)", at: 0)
            if self.log.count > 200 { self.log.removeLast() }
        }
    }

    private func setStatus(_ s: String) {
        DispatchQueue.main.async { self.status = s }
        note(s)
    }

    private func download(_ file: ICCameraFile) {
        let options: [ICDownloadOption: Any] = [
            .downloadsDirectoryURL: saveFolder,
            .overwrite: true,
        ]
        note("Downloading \(file.name ?? "file")")
        file.requestDownload(options: options) { filename, error in
            if let error { self.note("Download failed: \(error.localizedDescription)"); return }
            guard let filename else { return }
            let url = self.saveFolder.appendingPathComponent(filename)
            let preview = Self.fastPreview(url)
            DispatchQueue.main.async {
                self.latestURL = url
                if let preview { self.latestImage = preview }
            }
            self.note("Saved \(filename)")
        }
    }

    /// Uses the JPEG embedded in the RAW (or the JPEG itself) so the shot shows instantly.
    static func fastPreview(_ url: URL) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3000,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: .zero)
    }
}

// MARK: - Device browser

extension CameraController: ICDeviceBrowserDelegate {
    func deviceBrowser(_ browser: ICDeviceBrowser, didAdd device: ICDevice, moreComing: Bool) {
        guard camera == nil, let cam = device as? ICCameraDevice else { return }
        camera = cam
        cam.delegate = self
        DispatchQueue.main.async { self.cameraName = cam.name }
        setStatus("Found \(cam.name ?? "camera"), opening session…")
        cam.requestOpenSession()
    }

    func deviceBrowser(_ browser: ICDeviceBrowser, didRemove device: ICDevice, moreGoing: Bool) {
        guard device == camera else { return }
        camera = nil
        catalogReady = false
        DispatchQueue.main.async {
            self.cameraName = nil
            self.canTakePicture = false
        }
        setStatus("Camera disconnected. Waiting for it to come back…")
    }
}

// MARK: - Camera device

extension CameraController: ICCameraDeviceDelegate {
    func device(_ device: ICDevice, didOpenSessionWithError error: Error?) {
        if let error { setStatus("Session failed: \(error.localizedDescription)"); return }
        setStatus("Session open")
        camera?.requestEnableTethering()
        updateCapabilities()
    }

    func deviceDidBecomeReady(withCompleteContentCatalog device: ICCameraDevice) {
        catalogReady = true
        updateCapabilities()
        setStatus("Ready. Shoot from the camera or the app.")
    }

    func cameraDevice(_ camera: ICCameraDevice, didAdd items: [ICCameraItem]) {
        guard catalogReady else { return }
        for case let file as ICCameraFile in items { download(file) }
    }

    func cameraDeviceDidChangeCapability(_ camera: ICCameraDevice) { updateCapabilities() }

    func cameraDevice(_ camera: ICCameraDevice, didReceivePTPEvent eventData: Data) {
        note("PTP event (\(eventData.count) bytes)")
    }

    private func updateCapabilities() {
        let can = camera?.capabilities.contains(ICCameraDeviceCanTakePicture) ?? false
        DispatchQueue.main.async { self.canTakePicture = can }
        if !can { note("Camera doesn't report remote shutter. Use the camera's button.") }
    }

    // Required by the protocols; not used yet.
    func didRemove(_ device: ICDevice) {}
    func device(_ device: ICDevice, didCloseSessionWithError error: Error?) {}
    func deviceDidBecomeReady(_ device: ICDevice) {}
    func deviceDidChangeName(_ device: ICDevice) {}
    func deviceDidChangeSharingState(_ device: ICDevice) {}
    func cameraDevice(_ camera: ICCameraDevice, didRemove items: [ICCameraItem]) {}
    func cameraDevice(_ camera: ICCameraDevice, didRenameItems items: [ICCameraItem]) {}
    func cameraDevice(_ camera: ICCameraDevice, didReceiveThumbnail thumbnail: CGImage?,
                      for item: ICCameraItem, error: Error?) {}
    func cameraDevice(_ camera: ICCameraDevice, didReceiveMetadata metadata: [AnyHashable: Any]?,
                      for item: ICCameraItem, error: Error?) {}
    func cameraDeviceDidRemoveAccessRestriction(_ device: ICDevice) {}
    func cameraDeviceDidEnableAccessRestriction(_ device: ICDevice) {}
}
