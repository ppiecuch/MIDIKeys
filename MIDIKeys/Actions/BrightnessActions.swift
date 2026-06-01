import Foundation
import IOKit
import IOKit.graphics

// MARK: - BrightnessActions
//
// ⚠ Experimental: brightness control relies on private IOKit APIs that may not
// work on all hardware (especially Apple Silicon with ProMotion displays or
// external monitors).  Failures are silent – the app simply won't change brightness.

enum BrightnessActions {

    // MARK: - Public API

    static func getBrightness() -> Float? {
        forEachDisplay { service in
            var brightness: Float = 0
            let result = IODisplayGetFloatParameter(service, 0,
                                                    kIODisplayBrightnessKey as CFString,
                                                    &brightness)
            if result == kIOReturnSuccess { return brightness }
            return nil
        }
    }

    static func setBrightness(_ value: Float) {
        let clamped = max(0, min(1, value))
        iterateDisplays { service in
            IODisplaySetFloatParameter(service, 0,
                                       kIODisplayBrightnessKey as CFString,
                                       clamped)
        }
    }

    static func adjustBrightness(by step: Float) {
        let current = getBrightness() ?? 0.5
        setBrightness(current + step)
    }

    // MARK: - Private

    /// Iterate all IODisplayConnect services; closure returns non-nil to short-circuit.
    @discardableResult
    private static func forEachDisplay<T>(_ block: (io_object_t) -> T?) -> T? {
        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IODisplayConnect"),
            &iter
        ) == kIOReturnSuccess else { return nil }
        defer { IOObjectRelease(iter) }

        while case let service = IOIteratorNext(iter), service != 0 {
            defer { IOObjectRelease(service) }
            if let result = block(service) { return result }
        }
        return nil
    }

    private static func iterateDisplays(_ block: (io_object_t) -> Void) {
        forEachDisplay { service -> Bool? in
            block(service)
            return nil  // continue iterating
        }
    }
}
