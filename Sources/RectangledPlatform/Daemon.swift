import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Darwin
import Dispatch
import RectangledCore
import os

public enum Daemon {
    public static let subsystem = "dev.alejgr.rectangled"

    public static func run(environment: [String: String], home: URL) -> Int32 {
        run(environment: environment, home: home, requiresAccessibility: true)
    }

    package static func run(environment: [String: String], home: URL, requiresAccessibility: Bool) -> Int32 {
        let logger = Logger(subsystem: subsystem, category: "service")
        let result = ConfigSchema.load(home: home, environment: environment)
        for diagnostic in result.diagnostics { logger.warning("\(diagnostic, privacy: .public)") }
        guard !requiresAccessibility || AXIsProcessTrusted() else {
            logger.notice("Grant Accessibility to the installed rectangled binary in System Settings, then run make restart")
            return EXIT_SUCCESS
        }

        let cache = home.appendingPathComponent("Library/Caches/rectangled")
        do {
            try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        } catch {
            logger.error("Could not create lock directory: \(error.localizedDescription, privacy: .public)")
            return EXIT_FAILURE
        }
        let lock = open(cache.appendingPathComponent("service.lock").path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard lock >= 0 else {
            logger.error("Could not open lock file: errno \(errno)")
            return EXIT_FAILURE
        }
        defer { close(lock) }
        guard flock(lock, LOCK_EX | LOCK_NB) == 0 else {
            if errno == EWOULDBLOCK {
                logger.notice("rectangled is already running")
                return EXIT_SUCCESS
            }
            logger.error("Could not lock instance: errno \(errno)")
            return EXIT_FAILURE
        }

        let config = result.configuration
        let service = WindowService(config: config, logger: logger, debug: environment["RECTANGLED_DEBUG"] == "1")
        guard let hotKeys = HotKeyService(logger: logger, execute: service.execute) else { return EXIT_FAILURE }
        let ignored = Set(config.strings("ignore.apps"))
        let disableOnActivation = config.text("behavior.enhanced_ui") == "disable-always"
        var isRegistered = false
        func update(for app: NSRunningApplication?) {
            if disableOnActivation, let app { AccessibilityWindow.disableEnhancedUI(AXUIElementCreateApplication(app.processIdentifier)) }
            let isIgnored = app?.bundleIdentifier.map(ignored.contains) ?? false
            if isRegistered && isIgnored {
                hotKeys.unregister()
                isRegistered = false
            } else if !isRegistered && !isIgnored {
                hotKeys.register(config.shortcuts)
                isRegistered = true
            }
        }
        var observer: NSObjectProtocol?
        if ignored.isEmpty && !disableOnActivation {
            update(for: nil)
        } else {
            let workspace = NSWorkspace.shared
            update(for: workspace.frontmostApplication)
            observer = workspace.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                                 object: nil, queue: .main) { notification in
                update(for: notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
            }
        }
        defer { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

        let loop = GetCurrentEventLoop()
        let signals = [SIGTERM, SIGINT].map { number in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .global(qos: .utility))
            source.setEventHandler { QuitEventLoop(loop) }
            source.resume()
            return source
        }
        defer { signals.forEach { $0.cancel() } }

        logger.info("Ready")
        let dispatcher = GetEventDispatcherTarget()
        while true {
            var event: EventRef?
            let status = ReceiveNextEvent(0, nil, -1, true, &event) // kEventDurationForever
            if status == eventLoopQuitErr { return EXIT_SUCCESS }
            guard status == noErr, let event else {
                logger.error("ReceiveNextEvent failed: \(status)")
                return EXIT_FAILURE
            }
            SendEventToEventTarget(event, dispatcher)
            ReleaseEvent(event)
        }
    }
}
