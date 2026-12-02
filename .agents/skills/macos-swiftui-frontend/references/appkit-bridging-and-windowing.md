# AppKit Bridging, Custom Windows (`NSPanel`), and Vibrancy

SwiftUI covers ~85% of macOS UI, while strategic AppKit integration unlocks native superpowers (Spotlight-style floating HUDs, custom responder behavior, fine-grained `NSTextView` / `NSOutlineView`).

## 1. Bridging `NSView` Safely (`NSViewRepresentable`)

Always guard against recursive update loops between SwiftUI state and `Coordinator` delegate callbacks:

```swift
import AppKit
import SwiftUI

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
```

### Key Rules for `NSViewRepresentable`
- Never mutate `@Binding` values synchronously directly inside `updateNSView`; dispatch or guard equality (`if nsView.stringValue != text`) to avoid `"Modifying state during view update"` runtime warnings.
- Annotate `Coordinator` methods called from UI delegates as `@MainActor` when strict Swift 6 concurrency is enabled.

## 2. Floating Quick-Entry HUD (`NSPanel` + `NSHostingView`)

For a macOS Task Manager or productivity app, a Spotlight-like floating quick-capture panel should use `NSPanel` with `.nonactivatingPanel` so it appears over full-screen apps without stealing workspace space:

```swift
import AppKit
import SwiftUI

@MainActor
final class QuickEntryPanel<Content: View>: NSPanel {
    init(contentRect: NSRect, @ViewBuilder content: () -> Content) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView, .closable],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true

        contentView = NSHostingView(rootView: content())
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        close() // Pressing Escape dismisses the panel natively
    }
}
```

## 3. Native Drag & Drop (`Transferable`)

Prefer Swift's declarative `Transferable` protocol with custom `UTType` identifiers (`UTType(exportedAs: "...")` declared in `Info.plist`) over untyped string drag payloads so reordering tasks between sidebar lists and tables works natively.
