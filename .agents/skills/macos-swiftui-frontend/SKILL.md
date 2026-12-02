---
name: macos-swiftui-frontend
description: >-
  Architects and implements native macOS user interfaces in Swift 6 using SwiftUI and AppKit.
  Use this skill when creating or refactoring macOS views, scenes (WindowGroup, Settings, MenuBarExtra),
  NavigationSplitView/Table layouts, @Observable/@MainActor state models, keyboard shortcuts, or AppKit bridges.
---

# macOS SwiftUI & AppKit Frontend Workflow

Follow this workflow whenever designing or building native macOS user interfaces in Swift.

## 1. Choose the Right macOS Scene Architecture

Structure the `@main` `App` entry point using native macOS scenes rather than shoehorning everything into a single view:

- **`WindowGroup`**: Document-like or multi-window primary workspaces. Configure `.defaultSize(width:height:)` and `.windowResizability(.contentMinSize)`.
- **`Window("Title", id: "...")`**: Single-instance utility windows (e.g., Activity Monitor, Quick Inspector, About window).
- **`Settings`**: Standard macOS Preferences window (`Cmd+,`) organized with `TabView` and `.formStyle(.grouped)`.
- **`MenuBarExtra`**: Status-bar icon + popover/menu (`MenuBarExtraStyle.window` for rich SwiftUI popovers, `.menu` for lightweight native `NSMenu` items).
- **`Commands`**: Attach `.commands { ... }` to scenes to expose `CommandMenu`, `CommandGroup`, and global keyboard shortcuts in the macOS menu bar.

## 2. State Management & Swift 6 Concurrency

1. **Observation Framework**:
   - Annotate view models and stores with `@Observable` and `@MainActor`:
     ```swift
     import Observation
     import SwiftUI

     @MainActor
     @Observable
     final class TaskWorkspaceModel {
         var tasks: [TaskItem] = []
         var selectedTaskIDs: Set<TaskItem.ID> = []
         var searchQuery: String = ""
         var isInspectorPresented: Bool = true
     }
     ```
   - Own root models with `@State private var model = TaskWorkspaceModel()`, pass down via `.environment(model)` or explicit properties, and derive bindings inside child views using `@Bindable var model = model`.
2. **Lifecycle & Async Loading**:
   - Prefer `.task(id: triggerValue) { ... }` over `.onAppear` so SwiftUI automatically cancels in-flight async work when the view disappears or `triggerValue` changes.

## 3. Idiomatic macOS Layout Patterns

- **Multi-Column Navigation**: Use `NavigationSplitView` (Sidebar → Content List/Table → Detail) or pair a 2-column layout with `.inspector(isPresented:)` for toggleable right-hand detail drawers.
- **Dense Data Views**: Prefer macOS `Table` with multi-selection (`Set<Item.ID>`), `KeyPathComparator` sorting, and `.contextMenu(forSelectionType:)` with primary double-click action over plain vertical stacks when displaying structured rows.
- **Toolbars & Search**: Place primary actions in `.toolbar { ToolbarItemGroup(...) }` using SF Symbols with labels (so macOS Icon & Text customization works) and attach `.searchable(text:placement: .sidebar)` or `.toolbar`.
- **Window Constraints**: Always set realistic `.frame(minWidth: ..., minHeight: ...)` on root scene content to prevent broken collapsed layouts when resizing windows.

## 4. Deep-Dive References (Progressive Disclosure)

Read these companion references only when needed:
- **AppKit Bridging, `NSPanel` Quick-Entry HUDs & Vibrancy**: [appkit-bridging-and-windowing.md](./references/appkit-bridging-and-windowing.md)
- **macOS Human Interface Guidelines, Keyboard Navigation & Accessibility**: [macos-hig-and-accessibility.md](./references/macos-hig-and-accessibility.md)

## 5. TDD & Verification Steps

1. Follow `macos-swift-tdd` (`.agents/skills/macos-swift-tdd/SKILL.md`): write `@MainActor` Swift Testing specs for ViewModel filtering, sorting, and formatting first (Red → Green → Refactor).
2. Ensure every new view file includes `#Preview` macros for light/dark or empty/populated states.
3. Build and test the target (`swift test` and `swift build`) with zero Swift 6 concurrency warnings.
4. Run `.agents/skills/macos-ui-polish-and-verification/scripts/check_frontend_patterns.sh` to verify HIG and accessibility conventions.
