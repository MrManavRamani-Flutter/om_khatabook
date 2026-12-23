import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    var windowFrame = self.frame
    windowFrame.size = NSSize(width: 1240, height: 800)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 900, height: 600)
    self.title = "OM Mavtar Group Khata Book"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    let pickerChannel = FlutterMethodChannel(
      name: "om_khatabook/file_picker",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    pickerChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickJsonFile" else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.main.async {
        let panel = NSOpenPanel()
        panel.title = "Select OM Mavtar Backup JSON File"
        panel.prompt = "Choose"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true
        if let window = self {
          panel.beginSheetModal(for: window) { response in
            result(response == .OK ? panel.url?.path : nil)
          }
        } else {
          let response = panel.runModal()
          result(response == .OK ? panel.url?.path : nil)
        }
      }
    }

    let iconChannel = FlutterMethodChannel(
      name: "om_khatabook/app_icon",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    iconChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setAppIcon" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any]
      let preset = args?["preset"] as? String ?? "assets/logo/app_logo.png"
      let shouldRestart = args?["restart"] as? Bool ?? false
      UserDefaults.standard.set(preset, forKey: "flutter.om_selected_logo_preset_v1")
      UserDefaults.standard.synchronize()
      let ok = self?.applyBundleAndDesktopIcon(preset: preset) ?? false
      result(ok)

      if shouldRestart {
        let bundlePath = Bundle.main.bundlePath
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
          let task = Process()
          task.launchPath = "/usr/bin/open"
          task.arguments = ["-n", bundlePath]
          try? task.run()
          NSApplication.shared.terminate(nil)
        }
      }
    }

    super.awakeFromNib()

    if let savedPreset = UserDefaults.standard.string(
      forKey: "flutter.om_selected_logo_preset_v1"
    ), !savedPreset.isEmpty {
      _ = applyBundleAndDesktopIcon(preset: savedPreset)
    }
  }

  private func resizedIcon(_ source: NSImage, size: Int = 512) -> NSImage {
    guard let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil,
      pixelsWide: size,
      pixelsHigh: size,
      bitsPerSample: 8,
      samplesPerPixel: 4,
      hasAlpha: true,
      isPlanar: false,
      colorSpaceName: .deviceRGB,
      bytesPerRow: 0,
      bitsPerPixel: 0
    ) else {
      return source
    }
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    source.draw(
      in: NSRect(x: 0, y: 0, width: size, height: size),
      from: NSRect(origin: .zero, size: source.size),
      operation: .copy,
      fraction: 1.0
    )
    NSGraphicsContext.restoreGraphicsState()
    let out = NSImage(size: NSSize(width: size, height: size))
    out.addRepresentation(rep)
    return out
  }

  private func applyBundleAndDesktopIcon(preset: String) -> Bool {
    let bundlePath = Bundle.main.bundlePath
    let assetPath = bundlePath
      + "/Contents/Frameworks/App.framework/Resources/flutter_assets/"
      + preset
    guard let rawImage = NSImage(contentsOfFile: assetPath) else {
      return false
    }
    let image = resizedIcon(rawImage, size: 512)

    // 1. Force-refresh live Dock icon every single time
    NSApplication.shared.applicationIconImage = nil
    NSApplication.shared.applicationIconImage = image

    // 2. Apply explicit icon to bundle, /Applications & Desktop .app and invalidate Finder/LS cache
    var targets = [
      bundlePath,
      "/Applications/OM Mavtar Khata Book.app",
      NSHomeDirectory() + "/Desktop/OM Mavtar Khata Book.app",
    ]
    if let desktopUrl = FileManager.default.urls(
      for: .desktopDirectory,
      in: .userDomainMask
    ).first {
      targets.append(
        desktopUrl.appendingPathComponent("OM Mavtar Khata Book.app").path
      )
    }
    let fm = FileManager.default
    let lsregisterPath =
      "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
    for target in Set(targets) {
      if fm.fileExists(atPath: target) {
        NSWorkspace.shared.setIcon(nil, forFile: target, options: [])
        NSWorkspace.shared.setIcon(image, forFile: target, options: [])
        try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: target)
        NSWorkspace.shared.noteFileSystemChanged(target)
        if fm.isExecutableFile(atPath: lsregisterPath) {
          let lsTask = Process()
          lsTask.launchPath = lsregisterPath
          lsTask.arguments = ["-f", target]
          try? lsTask.run()
        }
      }
    }
    return true
  }
}
