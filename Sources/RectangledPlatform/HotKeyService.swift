import Carbon.HIToolbox
import Darwin
import RectangledCore
import os

final class HotKeyService {
    private static let signature: OSType = 0x52444C44 // RDLD
    private var handler: EventHandlerRef?
    private var registered: [EventHotKeyRef] = []
    private var actions: [UInt32: WindowAction] = [:]
    private let logger: Logger
    private let execute: (WindowAction) -> Void

    init?(logger: Logger, execute: @escaping (WindowAction) -> Void) {
        self.logger = logger
        self.execute = execute
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            return Unmanaged<HotKeyService>.fromOpaque(context).takeUnretainedValue().dispatch(event)
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else {
            logger.error("InstallEventHandler failed: \(status)")
            return nil
        }
    }

    deinit {
        unregister()
        if let handler { RemoveEventHandler(handler) }
    }

    func register(_ bindings: [WindowAction: Shortcut]) {
        unregister()
        for (index, action) in WindowAction.allCases.enumerated() {
            guard let binding = bindings[action] else { continue }
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index + 1))
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(binding.keyCode, mask(binding.modifiers), id,
                                             GetApplicationEventTarget(), 0, &reference)
            if status == noErr, let reference {
                registered.append(reference)
                actions[id.id] = action
            } else {
                logger.warning("Could not register \(action.rawValue, privacy: .public): \(status)")
            }
        }
        logger.info("Registered \(self.registered.count) global shortcuts")
    }

    func unregister() {
        for reference in registered { UnregisterEventHotKey(reference) }
        registered.removeAll()
        actions.removeAll()
    }

    private func dispatch(_ event: EventRef) -> OSStatus {
        var id = EventHotKeyID()
        let status = GetEventParameter(event, OSType(kEventParamDirectObject), OSType(typeEventHotKeyID),
                                       nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard status == noErr, id.signature == Self.signature, let action = actions[id.id] else {
            return OSStatus(eventNotHandledErr)
        }
        execute(action)
        return noErr
    }

    private func mask(_ modifiers: Shortcut.Modifiers) -> UInt32 {
        var flags: UInt32 = 0
        if modifiers.contains(.control) { flags |= UInt32(controlKey) }
        if modifiers.contains(.option) { flags |= UInt32(optionKey) }
        if modifiers.contains(.command) { flags |= UInt32(cmdKey) }
        if modifiers.contains(.shift) { flags |= UInt32(shiftKey) }
        if modifiers.contains(.function) { flags |= UInt32(kEventKeyModifierFnMask) }
        return flags
    }
}
