# macOS Human Interface Guidelines (HIG) & Accessibility Checklist

Use this checklist to ensure views feel genuinely macOS-native and accessible.

## 1. Pointer, Hover & Context Menus
- **Hover Feedback**: Subtle row/button highlight on pointer hover using `@State private var isHovered = false` + `.onHover { isHovered = $0 }`, while ensuring all hover-revealed actions remain reachable via `.contextMenu` and keyboard shortcuts!
- **Context Menus**: Attach `.contextMenu` to selectable rows/cards with destructive items marked `role: .destructive` and separated by `Divider()`.
- **Tooltips**: Add `.help("...")` descriptions on compact toolbar buttons and status icons.

## 2. Keyboard-First Navigation
- **Standard Shortcuts**:
  - `Cmd+N` — New item
  - `Cmd+F` — Focus search field
  - `Cmd+,` — Settings (automatic via `Settings` scene)
  - `Delete` / `Cmd+Backspace` — Delete selected item(s) (`DeleteCommand()`)
  - `Space` — Quick Look / toggle preview or primary item state where idiomatic
  - `Escape` — Cancel modal sheet, popover, or inline edit (`.keyboardShortcut(.cancelAction)`)
  - `Return` — Confirm dialog or commit inline edit (`.keyboardShortcut(.defaultAction)`)
- **Focus Management**: Manage field focus explicitly with `@FocusState` when opening sheets or quick-entry views so the user can type immediately without clicking.

## 3. Typography, Colors & Materials
- Use dynamic system typography (`.headline`, `.body`, `.subheadline`, `.caption`, `.monospacedDigit()` for counters, timers, and due dates).
- Never hardcode `#FFFFFF` or `#000000` backgrounds—use `Color(nsColor: .windowBackgroundColor)`, `Color(nsColor: .controlBackgroundColor)`, `Color(nsColor: .separatorColor)`, or SwiftUI `.background(.regularMaterial)`.
- Check `accessibilityReduceTransparency` before relying solely on translucent materials for text legibility.

## 4. VoiceOver & Motion Accessibility
- **Icon-Only Buttons**: Always provide `.accessibilityLabel("...")` (or `Button("Label", systemImage: "plus") { ... }.labelStyle(.iconOnly)` which automatically preserves the accessibility label and tooltip!).
- **Grouped Rows**: Combine decorative icons and multi-line labels in complex rows with `.accessibilityElement(children: .combine)` and expose row actions via `.accessibilityAction(named: ...)`.
- **Reduce Motion**: Gate spring/scale animations with `@Environment(\.accessibilityReduceMotion) private var reduceMotion`, falling back to `.opacity` or no animation when `reduceMotion` is `true`.
