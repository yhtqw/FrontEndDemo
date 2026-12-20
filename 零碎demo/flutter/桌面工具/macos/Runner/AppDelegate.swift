import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  var engine: FlutterEngine?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    let engine = FlutterEngine(name: "project", project: nil)
    self.engine = engine
    RegisterGeneratedPlugins(registry: engine)
    engine.run(withEntrypoint:nil)
  }
}
