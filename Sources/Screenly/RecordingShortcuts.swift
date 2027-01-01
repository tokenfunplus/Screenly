import AppKit
import Carbon.HIToolbox
import ScreenlyCore

enum RecordingAction: UInt32, CaseIterable {
    case record = 1
    case pause, mark, draw

    var title: String {
        switch self {
        case .record: L("Start or stop")
        case .pause: L("Pause or resume")
        case .mark: L("Add marker")
        case .draw: L("Annotate")
        }
    }

    static let letters: [(String, Int)] = [
        ("R", kVK_ANSI_R), ("P", kVK_ANSI_P), ("M", kVK_ANSI_M), ("D", kVK_ANSI_D),
        ("B", kVK_ANSI_B), ("K", kVK_ANSI_K), ("J", kVK_ANSI_J), ("S", kVK_ANSI_S),
        ("L", kVK_ANSI_L), ("G", kVK_ANSI_G), ("A", kVK_ANSI_A), ("T", kVK_ANSI_T),
    ]

    var defaultLetter: String {
        Self.letters[Int(rawValue) - 1].0
    }
}

/// Carbon claims only the selected combinations. This does not require Input Monitoring.
@MainActor
final class RecordingShortcuts {
    private static let signature: OSType = 0x534C_5952
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private weak var studio: Studio?

    init(studio: Studio) {
        self.studio = studio
    }

    func uninstall() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs = []
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }

    func install(keys: [String]) -> Bool {
        uninstall()
        guard keys.count == RecordingAction.allCases.count, Set(keys).count == keys.count else { return false }
        var hotKey = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var value = EventHotKeyID()
                let code = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &value)
                guard code == noErr, value.signature == 0x534C_5952,
                    let action = RecordingAction(rawValue: value.id)
                else { return OSStatus(eventNotHandledErr) }
                let shortcuts = Unmanaged<RecordingShortcuts>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { shortcuts.studio?.performRecordingAction(action) }
                return noErr
            }, 1, &hotKey, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return false }
        for (action, label) in zip(RecordingAction.allCases, keys) {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: action.rawValue)
            guard let key = RecordingAction.letters.first(where: { $0.0 == label }),
                RegisterEventHotKey(
                    UInt32(key.1), UInt32(controlKey | shiftKey | cmdKey), id,
                    GetApplicationEventTarget(), 0, &ref) == noErr, let ref
            else {
                uninstall()
                return false
            }
            refs.append(ref)
        }
        return true
    }

    deinit {
        for ref in refs { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}
