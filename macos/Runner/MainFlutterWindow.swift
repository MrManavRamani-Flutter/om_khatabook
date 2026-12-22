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
      let ok = self?.applyBundleAndDesktopIcon(preset: preset) ?? false
      result(ok)

      if shouldRestart {
        let bundlePath = Bundle.main.bundlePath
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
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

  private func applyBundleAndDesktopIcon(preset: String) -> Bool {
    let bundlePath = Bundle.main.bundlePath
    let assetPath = bundlePath
      + "/Contents/Frameworks/App.framework/Resources/flutter_assets/"
      + preset
    guard let image = NSImage(contentsOfFile: assetPath) else {
      return false
    }

    // 1. Update live Dock icon immediately
    NSApplication.shared.applicationIconImage = image

    // 2. Update Finder / Desktop / Applications bundle icon without breaking code signature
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
    for target in Set(targets) {
      if fm.fileExists(atPath: target) {
        NSWorkspace.shared.setIcon(image, forFile: target, options: [])
        NSWorkspace.shared.noteFileSystemChanged(target)
      }
    }
    return true
  }
}
