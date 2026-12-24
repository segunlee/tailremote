import AppKit
import Carbon
import IOKit.hidsystem

struct KoreanSwitch {
    private var last: TimeInterval = -.infinity

    mutating func accept(_ time: TimeInterval) -> Bool {
        guard time - last >= 0.15 else { return false }
        last = time
        return true
    }

    static let abc = "com.apple.keylayout.ABC"
    static let korean = "com.apple.inputmethod.Korean.2SetKorean"

    static func target(_ current: String) -> String {
        current == korean ? abc : korean
    }

    @MainActor static func toggle() -> Bool {
        func id(_ source: TISInputSource) -> String? {
            guard let value = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
            return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
        }
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let name = id(current),
              let list = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource],
              let english = list.first(where: { id($0) == abc }),
              let hangul = list.first(where: { id($0) == korean }) else { return false }
        return TISSelectInputSource(target(name) == abc ? english : hangul) == noErr
    }
}

@MainActor
final class KoreanCapture: NSObject {
    static let shared = KoreanCapture()
    private let token = UUID().uuidString
    private let setting = "KoreanViewerCapture"
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var forwarded: [Int64: pid_t] = [:]
    private var space = false
    private var gate = KoreanSwitch()

    var enabled: Bool { tap != nil }

    func marked(_ url: URL) -> URL {
        guard enabled, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.fragment == nil else { return url }
        parts.fragment = "tr-ko-" + token
        return parts.url ?? url
    }

    func menuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "원격 단축키 및 한영 전환", action: #selector(change), keyEquivalent: "")
        item.target = self
        item.state = tap == nil ? .off : .on
        return item
    }

    @objc private func change() {
        if let tap {
            CFMachPortInvalidate(tap)
            if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
            self.tap = nil
            source = nil
            forwarded.removeAll()
            space = false
            UserDefaults.standard.set(false, forKey: setting)
        } else {
            UserDefaults.standard.set(true, forKey: setting)
            start()
            if tap == nil {
                let alert = NSAlert()
                alert.messageText = "손쉬운 사용 권한이 필요합니다"
                alert.informativeText = "시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 TailRemote를 허용하고 앱을 다시 실행하세요."
                alert.runModal()
            }
        }
    }

    func start() {
        guard UserDefaults.standard.bool(forKey: setting), tap == nil, AXIsProcessTrusted() else { return }
        let mask = [CGEventType.keyDown, .keyUp, .flagsChanged].reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, _ in
                MainActor.assumeIsolated {
                    KoreanCapture.shared.consume(type, event) ? nil : Unmanaged.passUnretained(event)
                }
            }, userInfo: nil) else { return }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    private func viewer() -> pid_t? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              AppDelegate.isRecognizedChromiumAppModeBundleID(app.bundleIdentifier ?? "") else { return nil }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.06)
        var window: CFTypeRef?
        var title: CFTypeRef?
        guard AXUIElementCopyAttributeValue(ax, kAXFocusedWindowAttribute as CFString, &window) == .success,
              let window, CFGetTypeID(window) == AXUIElementGetTypeID(),
              AXUIElementCopyAttributeValue(window as! AXUIElement, kAXTitleAttribute as CFString, &title) == .success,
              (title as? String)?.contains("[tr-ko-" + token + "]") == true else { return nil }
        return app.processIdentifier
    }

    nonisolated static func isShortcut(_ type: CGEventType, _ key: Int64, _ mods: CGEventFlags) -> Bool {
        guard type == .keyDown else { return false }
        // Shift-only typing and unmodified text stay on the normal IME path.
        return !mods.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty
            || [96, 97, 98, 99, 100, 101, 103, 105, 106, 107, 109, 111, 113, 118, 120, 122, 64, 79, 80, 90].contains(key)
    }

    private func consume(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            forwarded.removeAll()
            space = false
            return false
        }
        guard event.getIntegerValueField(.eventSourceUnixProcessID) == 0 else { return false }
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        if key == 49 && space {
            if type == .keyUp { space = false }
            return true
        }
        let mods = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        let caps = key == 57 && type == .flagsChanged && mods.isEmpty
        let cmd = key == 49 && type == .keyDown && mods == .maskCommand
        if !caps && !cmd {
            // Route physical chords straight to the marked Chromium process,
            // bypassing session-wide hotkeys registered by local window managers.
            let previous = forwarded[key]
            if type == .keyUp { forwarded[key] = nil }
            guard previous != nil || Self.isShortcut(type, key, mods) else { return false }
            guard let pid = viewer(), previous == nil || previous == pid else {
                return previous != nil
            }
            guard let copy = event.copy() else { return false }
            if type == .keyDown { forwarded[key] = pid }
            // Chromium handles Command equivalents before the DOM. The viewer
            // tracks the physical modifier separately. Keep native clipboard events.
            if mods.contains(.maskCommand) && !(mods == .maskCommand && [7, 8, 9].contains(key)) {
                copy.flags.remove(.maskCommand)
            }
            copy.setIntegerValueField(.eventSourceUnixProcessID, value: Int64(getpid()))
            copy.postToPid(pid)
            return true
        }
        guard let pid = viewer() else { return false }
        if cmd { space = true }
        if caps { restoreCaps(!event.flags.contains(.maskAlphaShift)) }
        guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0,
              gate.accept(ProcessInfo.processInfo.systemUptime) else { return true }

        // F18 with a reserved modifier chord bypasses local system shortcuts.
        for down in [true, false] {
            let marker = CGEvent(keyboardEventSource: nil, virtualKey: 79, keyDown: down)
            marker?.flags = [.maskControl, .maskAlternate, .maskShift]
            marker?.postToPid(pid)
        }
        return true
    }

    private func restoreCaps(_ locked: Bool) {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOHIDSystem"))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connection) == KERN_SUCCESS else { return }
        defer { IOServiceClose(connection) }
        IOHIDSetModifierLockState(connection, Int32(kIOHIDCapsLockState), locked)
    }
}
