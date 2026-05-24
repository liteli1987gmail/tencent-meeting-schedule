import Cocoa
import CoreGraphics
import Foundation

struct MirrorWindow {
    let id: CGWindowID
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
}

enum CommandError: Error, CustomStringConvertible {
    case invalidArguments(String)
    case mirrorNotFound
    case invalidRelativePoint(Int, Int)
    case captureFailed(Int32)

    var description: String {
        switch self {
        case .invalidArguments(let usage):
            return usage
        case .mirrorNotFound:
            return "No visible iPhone Mirroring window found."
        case .invalidRelativePoint(let rx, let ry):
            return "Relative point must be within 0...1000: \(rx),\(ry)"
        case .captureFailed(let status):
            return "screencapture failed with exit status \(status)"
        }
    }
}

let usage = """
usage:
  iphone_mirror.swift find
  iphone_mirror.swift capture <output-directory> <step-name>
  iphone_mirror.swift relclick <rx> <ry>
  iphone_mirror.swift pickcol <rx> <ry> <steps> <direction>

relclick and pickcol send live UI events to the mirrored iPhone screen.
Coordinates are relative to the mirror window on a 0...1000 scale.
pickcol direction: 1 = later value, -1 = earlier value.
"""

func findMirrorWindow() -> MirrorWindow? {
    let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
    guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
        return nil
    }

    for window in windows {
        let owner = window[kCGWindowOwnerName as String] as? String ?? ""
        guard owner.contains("iPhone") || owner.contains("Mirroring") || owner.contains("镜像"),
              let number = window[kCGWindowNumber as String] as? NSNumber,
              let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
              let width = bounds["Width"],
              let height = bounds["Height"],
              width > 0,
              height > 0 else {
            continue
        }

        return MirrorWindow(
            id: CGWindowID(number.uint32Value),
            x: bounds["X"] ?? 0,
            y: bounds["Y"] ?? 0,
            width: width,
            height: height
        )
    }
    return nil
}

func requireMirrorWindow() throws -> MirrorWindow {
    guard let window = findMirrorWindow() else {
        throw CommandError.mirrorNotFound
    }
    return window
}

func activateMirrorIfRunning() {
    guard let app = NSRunningApplication.runningApplications(
        withBundleIdentifier: "com.apple.ScreenContinuity"
    ).first else {
        return
    }
    _ = app.activate()
    usleep(200_000)
}

func relativePoint(in window: MirrorWindow, rx: Int, ry: Int) throws -> CGPoint {
    guard (0...1000).contains(rx), (0...1000).contains(ry) else {
        throw CommandError.invalidRelativePoint(rx, ry)
    }
    return CGPoint(
        x: window.x + window.width * CGFloat(rx) / 1000.0,
        y: window.y + window.height * CGFloat(ry) / 1000.0
    )
}

func postClick(at point: CGPoint) {
    let source = CGEventSource(stateID: .hidSystemState)
    CGEvent(
        mouseEventSource: source,
        mouseType: .leftMouseDown,
        mouseCursorPosition: point,
        mouseButton: .left
    )?.post(tap: .cghidEventTap)
    usleep(80_000)
    CGEvent(
        mouseEventSource: source,
        mouseType: .leftMouseUp,
        mouseCursorPosition: point,
        mouseButton: .left
    )?.post(tap: .cghidEventTap)
}

func postScroll(at point: CGPoint, delta: Int32) {
    let source = CGEventSource(stateID: .hidSystemState)
    CGEvent(
        mouseEventSource: source,
        mouseType: .mouseMoved,
        mouseCursorPosition: point,
        mouseButton: .left
    )?.post(tap: .cghidEventTap)
    usleep(40_000)
    let event = CGEvent(
        scrollWheelEvent2Source: source,
        units: .pixel,
        wheelCount: 1,
        wheel1: delta,
        wheel2: 0,
        wheel3: 0
    )
    event?.location = point
    event?.post(tap: .cghidEventTap)
}

func capture(_ window: MirrorWindow, directory: String, step: String) throws {
    try FileManager.default.createDirectory(
        atPath: directory,
        withIntermediateDirectories: true,
        attributes: nil
    )
    let path = URL(fileURLWithPath: directory)
        .appendingPathComponent("step-\(step).png")
        .path
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    task.arguments = ["-l", "\(window.id)", "-x", path]
    try task.run()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else {
        throw CommandError.captureFailed(task.terminationStatus)
    }
    print(path)
}

func relClick(_ window: MirrorWindow, rx: Int, ry: Int) throws {
    activateMirrorIfRunning()
    let point = try relativePoint(in: window, rx: rx, ry: ry)
    postClick(at: point)
    print("click \(rx),\(ry)")
}

func pickColumn(_ window: MirrorWindow, rx: Int, ry: Int, steps: Int, direction: Int) throws {
    guard steps > 0, direction == 1 || direction == -1 else {
        throw CommandError.invalidArguments(usage)
    }
    activateMirrorIfRunning()
    let point = try relativePoint(in: window, rx: rx, ry: ry)
    postClick(at: point)
    usleep(250_000)

    let delta: Int32 = direction == 1 ? -35 : 35
    for _ in 0..<steps {
        postScroll(at: point, delta: delta)
        usleep(150_000)
    }
    print("pickcol \(rx),\(ry) steps=\(steps) direction=\(direction)")
}

do {
    let arguments = CommandLine.arguments
    guard arguments.count >= 2 else {
        throw CommandError.invalidArguments(usage)
    }

    switch arguments[1] {
    case "find":
        let window = try requireMirrorWindow()
        print("\(window.id) \(Int(window.x)) \(Int(window.y)) \(Int(window.width)) \(Int(window.height))")
    case "capture":
        guard arguments.count == 4 else {
            throw CommandError.invalidArguments(usage)
        }
        try capture(try requireMirrorWindow(), directory: arguments[2], step: arguments[3])
    case "relclick":
        guard arguments.count == 4,
              let rx = Int(arguments[2]),
              let ry = Int(arguments[3]) else {
            throw CommandError.invalidArguments(usage)
        }
        try relClick(try requireMirrorWindow(), rx: rx, ry: ry)
    case "pickcol":
        guard arguments.count == 6,
              let rx = Int(arguments[2]),
              let ry = Int(arguments[3]),
              let steps = Int(arguments[4]),
              let direction = Int(arguments[5]) else {
            throw CommandError.invalidArguments(usage)
        }
        try pickColumn(try requireMirrorWindow(), rx: rx, ry: ry, steps: steps, direction: direction)
    default:
        throw CommandError.invalidArguments(usage)
    }
} catch {
    fputs("\(error)\n", stderr)
    exit(1)
}
