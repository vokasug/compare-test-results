@preconcurrency import AppKit

@MainActor
final class KeyboardMonitor {
    private var monitor: Any?
    private let actionHandler: (NavigationAction) -> Void
    private let isEnabled: () -> Bool
    private let isSingle: () -> Bool

    init(
        actionHandler: @escaping (NavigationAction) -> Void,
        isEnabled: @escaping () -> Bool,
        isSingle: @escaping () -> Bool
    ) {
        self.actionHandler = actionHandler
        self.isEnabled = isEnabled
        self.isSingle = isSingle
    }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return MainActor.assumeIsolated {
                self.process(event)
            }
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    static func action(
        keyCode: UInt16,
        modifiers: NSEvent.ModifierFlags = [],
        isSingle: Bool
    ) -> NavigationAction? {
        let disallowed: NSEvent.ModifierFlags = [.command, .option, .shift, .control]
        guard modifiers.intersection(disallowed).isEmpty else { return nil }
        switch keyCode {
        case 123: return .previousFolder
        case 124: return .nextFolder
        case 125: return .nextFile
        case 126: return .previousFile
        case 53 where isSingle: return .exitSingle
        default: return nil
        }
    }

    private func process(_ event: NSEvent) -> NSEvent? {
        guard isEnabled(), shouldUseApplicationNavigation() else { return event }
        guard let action = Self.action(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags,
            isSingle: isSingle()
        ) else { return event }
        actionHandler(action)
        return nil
    }

    private func shouldUseApplicationNavigation() -> Bool {
        guard let application = NSApp, let keyWindow = application.keyWindow else { return false }
        guard application.modalWindow == nil, !keyWindow.isSheet, !(keyWindow is NSOpenPanel) else {
            return false
        }
        if let fieldEditor = keyWindow.firstResponder as? NSTextView, fieldEditor.isFieldEditor {
            return false
        }
        if keyWindow.firstResponder is NSTextField {
            return false
        }
        return true
    }
}
