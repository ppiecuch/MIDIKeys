import Foundation

class PopoverEventManager {

    static let shared = PopoverEventManager()

    private var onOpenedCallback: (() -> Void)?

    func registerOnPopoverOpened(_ callback: @escaping () -> Void) {
        onOpenedCallback = callback
    }

    func onPopoverOpened() {
        onOpenedCallback?()
    }
}
