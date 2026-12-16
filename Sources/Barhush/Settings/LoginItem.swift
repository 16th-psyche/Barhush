import Observation
import ServiceManagement

@Observable
final class LoginItem {
    private(set) var isOn = false
    private(set) var needsApproval = false

    func refresh() {
        let status = SMAppService.mainApp.status
        isOn = status == .enabled || status == .requiresApproval
        needsApproval = status == .requiresApproval
    }

    func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Barhush: could not change Open at login: %@", error.localizedDescription)
        }
        refresh()
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
