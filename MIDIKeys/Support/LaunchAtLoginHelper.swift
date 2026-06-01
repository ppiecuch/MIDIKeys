import Foundation
import ServiceManagement

class LaunchAtLoginHelper {

    static let shared = LaunchAtLoginHelper()

    func enforceSavedOption() {
        let enabled = UserDefaults.standard.bool(forKey: "startAtLogin")
        setEnabled(enabled)
    }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "startAtLogin")
        if #available(macOS 13.0, *) {
            do {
                if enabled { try SMAppService.mainApp.register() }
                else        { try SMAppService.mainApp.unregister() }
            } catch {
                print("[LaunchAtLogin] \(error)")
            }
        }
    }

    func isEnabled() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return UserDefaults.standard.bool(forKey: "startAtLogin")
    }
}
