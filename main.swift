import Cocoa
import ApplicationServices

// AquaMousePTT — Ultra-lightweight macOS daemon (<3 MB RAM, 0% idle CPU)
// Maps Mouse Button 4 (buttonNumber == 3, MX Master 3S Back side button)
// -> Hold/Release Left Control + Left Option (Aqua Voice Push-to-Talk).
// Swallows Mouse Button 4 so browsers / IDEs / Logic Pro never navigate Back while dictating.

final class AquaPTTController {
    private var eventTap: CFMachPort?
    private var isHeld = false
    private let postQueue = DispatchQueue(label: "local.mouse-ptt-mac.post")
    private let logPath = ProcessInfo.processInfo.environment["MOUSE_PTT_LOG"] ?? (NSHomeDirectory() + "/Library/Logs/mouse-ptt-mac.log")

    func log(_ msg: String) {
        let df = ISO8601DateFormatter()
        let line = "[\(df.string(from: Date()))] \(msg)\n"
        fputs(line, stderr)
        if let fh = FileHandle(forWritingAtPath: logPath) {
            fh.seekToEndOfFile()
            fh.write(Data(line.utf8))
            fh.closeFile()
        } else {
            FileManager.default.createFile(atPath: logPath, contents: Data(line.utf8))
        }
    }

    private func sendAquaHotkey(down: Bool) {
        postQueue.async {
            let src = CGEventSource(stateID: .hidSystemState)
            let lCtrlMask: UInt64 = CGEventFlags.maskControl.rawValue | 0x000001
            let bothMask: UInt64  = CGEventFlags.maskControl.rawValue | CGEventFlags.maskAlternate.rawValue | 0x000021

            if down {
                if let c = CGEvent(keyboardEventSource: src, virtualKey: 59, keyDown: true) {
                    c.type = .flagsChanged
                    c.flags = CGEventFlags(rawValue: lCtrlMask)
                    c.post(tap: .cghidEventTap)
                }
                usleep(18_000)
                if let o = CGEvent(keyboardEventSource: src, virtualKey: 58, keyDown: true) {
                    o.type = .flagsChanged
                    o.flags = CGEventFlags(rawValue: bothMask)
                    o.post(tap: .cghidEventTap)
                }
            } else {
                if let o = CGEvent(keyboardEventSource: src, virtualKey: 58, keyDown: false) {
                    o.type = .flagsChanged
                    o.flags = CGEventFlags(rawValue: lCtrlMask)
                    o.post(tap: .cghidEventTap)
                }
                usleep(18_000)
                if let c = CGEvent(keyboardEventSource: src, virtualKey: 59, keyDown: false) {
                    c.type = .flagsChanged
                    c.flags = []
                    c.post(tap: .cghidEventTap)
                }
            }
        }
    }

    func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
                log("Re-enabled CGEventTap after macOS timeout")
            }
            return Unmanaged.passUnretained(event)
        }

        let btn = event.getIntegerValueField(.mouseEventButtonNumber)
        // macOS CGEvent button numbers: 0=Left, 1=Right, 2=Middle(MB3), 3=Back(MB4), 4=Forward(MB5)
        guard btn == 3 else {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .otherMouseDown:
            if !isHeld {
                isHeld = true
                log("MB4 DOWN -> Aqua Voice START (ControlLeft+AltLeft down)")
                sendAquaHotkey(down: true)
            }
            return nil // Swallow Mouse Button 4 so Back navigation never fires!

        case .otherMouseUp:
            if isHeld {
                isHeld = false
                log("MB4 UP   -> Aqua Voice STOP (ControlLeft+AltLeft up)")
                sendAquaHotkey(down: false)
            }
            return nil // Swallow Mouse Button 4 release

        case .otherMouseDragged:
            // Swallow drag while MB4 is held for Push-to-Talk
            return isHeld ? nil : Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    func start() {
        log("AquaMousePTT starting (PID=\(ProcessInfo.processInfo.processIdentifier))...")
        let mask: CGEventMask =
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue) |
            (1 << CGEventType.otherMouseDragged.rawValue)

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        var loggedWait = false

        while true {
            let trusted = AXIsProcessTrusted()
            if trusted {
                if let tap = CGEvent.tapCreate(
                    tap: .cgSessionEventTap,
                    place: .headInsertEventTap,
                    options: .defaultTap,
                    eventsOfInterest: mask,
                    callback: { proxy, type, event, userInfo in
                        guard let userInfo = userInfo else { return Unmanaged.passUnretained(event) }
                        let ctrl = Unmanaged<AquaPTTController>.fromOpaque(userInfo).takeUnretainedValue()
                        return ctrl.handleEvent(proxy: proxy, type: type, event: event)
                    },
                    userInfo: refcon
                ) {
                    self.eventTap = tap
                    let runLoopSrc = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
                    CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSrc, .commonModes)
                    CGEvent.tapEnable(tap: tap, enable: true)
                    log("READY: CGEventTap active! Listening for Mouse Button 4 (buttonNumber=3) -> Aqua Voice Push-to-Talk.")
                    CFRunLoopRun()
                    return
                }
            }
            if !loggedWait {
                log("WAITING_PERMISSION: Accessibility (Универсальный доступ) required for AquaMousePTT.app — polling every 2s...")
                loggedWait = true
            }
            sleep(2)
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let ctrl = AquaPTTController()
ctrl.start()
