import ApplicationServices
import Foundation

/// Query geometry only. Never fetch an element's value, selected text, title, or document.
enum InputPosition {
    static func point(in pid: pid_t) -> CGPoint? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.08)
        guard let raw = attribute(app, kAXFocusedUIElementAttribute), CFGetTypeID(raw) == AXUIElementGetTypeID()
        else { return nil }
        let field = raw as! AXUIElement
        AXUIElementSetMessagingTimeout(field, 0.08)
        guard let role = attribute(field, kAXRoleAttribute) as? String,
            [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role),
            attribute(field, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole
        else { return nil }

        // Prefer insertion geometry for multiline editors and use the control's center otherwise.
        if let selection = attribute(field, kAXSelectedTextRangeAttribute),
            CFGetTypeID(selection) == AXValueGetTypeID()
        {
            var rawRect: CFTypeRef?
            var rect = CGRect.zero
            if AXUIElementCopyParameterizedAttributeValue(
                field, kAXBoundsForRangeParameterizedAttribute as CFString, selection, &rawRect) == .success,
                let rawRect, CFGetTypeID(rawRect) == AXValueGetTypeID(),
                AXValueGetValue(rawRect as! AXValue, .cgRect, &rect), rect.height > 0
            {
                return CGPoint(x: rect.midX, y: rect.midY)
            }
        }
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard let position = attribute(field, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
            let dimensions = attribute(field, kAXSizeAttribute), CFGetTypeID(dimensions) == AXValueGetTypeID(),
            AXValueGetValue(position as! AXValue, .cgPoint, &origin),
            AXValueGetValue(dimensions as! AXValue, .cgSize, &size), size.width > 0, size.height > 0
        else { return nil }
        return CGPoint(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
    }

    private static func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }
}
