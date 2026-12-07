import Carbon

final class GlobalShortcut {
    static let id = EventHotKeyID(signature: 0x514E6F74, id: 1) // QNot
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init?(keyCode: Int = kVK_F19, modifiers: Int = 0, action: @escaping () -> Void) {
        self.action = action
        let target = GetApplicationEventTarget()
        let types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(target, { _, event, context in
            var received = EventHotKeyID()
            guard let context,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &received) == noErr,
                  received.signature == GlobalShortcut.id.signature, received.id == GlobalShortcut.id.id else {
                return OSStatus(eventNotHandledErr)
            }
            // Consume both edges, but toggle just once when the key is released.
            if GetEventKind(event) == UInt32(kEventHotKeyReleased) {
                Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue().action()
            }
            return noErr
        }, types.count, types, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr,
              RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), Self.id, target,
                                  OptionBits(kEventHotKeyExclusive), &hotKey) == noErr else { return nil }
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
