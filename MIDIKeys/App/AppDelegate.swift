import Cocoa
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {

    // MARK: - Properties

    var statusBarItem: NSStatusItem!
    var popover: NSPopover!
    var eventMonitor: Any?

    // Brief flash timer for MIDI activity indicator
    private var activityTimer: Timer?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        createStatusBarItem()
        LaunchAtLoginHelper.shared.enforceSavedOption()
        _ = MIDIManager.shared  // warm up singleton
        ActionExecutor.shared.start()

        // Flash icon on every MIDI event
        NotificationCenter.default.addObserver(self,
            selector: #selector(onMIDIActivity),
            name: .midiEventReceived,
            object: nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        ActionExecutor.shared.stop()
    }

    // MARK: - Status Bar

    func createStatusBarItem() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusBarItem.button else { return }

        button.image = menuIcon(active: false)
        button.action = #selector(togglePopover)
        button.target = self

        createPopover()
    }

    private func menuIcon(active: Bool) -> NSImage? {
        let name = active ? "pianokeys.inverse" : "pianokeys"
        let img  = NSImage(systemSymbolName: name, accessibilityDescription: "MIDIKeys")
        img?.isTemplate = true
        return img
    }

    // MARK: - Popover

    func createPopover() {
        popover = NSPopover()
        popover.contentSize  = NSSize(width: 400, height: 520)
        popover.behavior     = .transient
        popover.animates     = false
        popover.delegate     = self
        popover.contentViewController = NSHostingController(rootView: ContentView())
    }

    @objc func togglePopover(_ sender: AnyObject?) {
        popover.isShown ? closePopover() : showPopover()
    }

    func showPopover() {
        guard let button = statusBarItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        PopoverEventManager.shared.onPopoverOpened()
        startEventMonitor()
    }

    func closePopover() {
        popover.performClose(nil)
        stopEventMonitor()
    }

    // MARK: - NSPopoverDelegate

    func popoverDidClose(_ notification: Notification) {
        stopEventMonitor()
    }

    // MARK: - Keyboard Event Monitor

    func startEventMonitor() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {   // ESC
                self?.closePopover()
                return nil
            }
            return event
        }
    }

    func stopEventMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    // MARK: - MIDI Activity Flash

    @objc private func onMIDIActivity() {
        DispatchQueue.main.async { [weak self] in
            self?.statusBarItem.button?.image = self?.menuIcon(active: true)
            self?.activityTimer?.invalidate()
            self?.activityTimer = Timer.scheduledTimer(withTimeInterval: 0.15,
                                                       repeats: false) { [weak self] _ in
                self?.statusBarItem.button?.image = self?.menuIcon(active: false)
            }
        }
    }
}

// MARK: - Notification names

extension Notification.Name {
    static let midiEventReceived = Notification.Name("MIDIEventReceived")
}
