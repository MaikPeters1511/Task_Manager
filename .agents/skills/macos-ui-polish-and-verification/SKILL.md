---
name: macos-ui-polish-and-verification
description: >-
  Audits, polishes, and verifies macOS SwiftUI & AppKit frontend code for Apple HIG compliance,
  Swift 6 @MainActor concurrency safety, keyboard navigation, VoiceOver accessibility, dark/light
  appearance, and SwiftUI rendering performance. Use after building UI features or during frontend reviews.
---

# macOS UI Polish & Verification Workflow

Run this workflow to review, polish, and verify macOS frontend code before finishing a UI task.

## Steps

### 1. Run Automated Frontend Pattern Check
Execute the workspace pattern checker script to spot common iOS-isms, hardcoded colors, missing `@MainActor` annotations, and unlabeled icon buttons:
- Script: [check_frontend_patterns.sh](./scripts/check_frontend_patterns.sh)
- Command: `bash .agents/skills/macos-ui-polish-and-verification/scripts/check_frontend_patterns.sh`

### 2. Layout & Window Resizing Audit
Inspect every scene and top-level view:
- Does the window specify `.frame(minWidth:minHeight:)` or `.defaultSize(...)` so content cannot collapse to zero width?
- Do long task titles truncate cleanly (`.lineLimit(1)` / `.truncationMode(.tail)`) or wrap cleanly without pushing trailing metadata off-screen (`Spacer(minLength: 8)` / `.layoutPriority(1)`)?
- Are empty states handled with `ContentUnavailableView("No Tasks", systemImage: "checklist", description: Text("..."))`?
- Are loading/error states non-jarring and layout-stable?

### 3. Keyboard & Focus Walkthrough
Trace the user journey without a mouse/trackpad:
- Can the user create, edit, complete, search, and delete an item purely via keyboard?
- Do modals/sheets bind `.keyboardShortcut(.cancelAction)` and `.keyboardShortcut(.defaultAction)`?
- Does `@FocusState` focus the primary text field automatically when creating/editing an item?

### 4. SwiftUI Rendering & Concurrency Check
- Ensure `@Observable` models only read the properties actually displayed in each subview (extract row views like `TaskRowView(task: task)` so toggling one item doesn't invalidate the entire list).
- Avoid expensive formatters (`DateFormatter`, `ISO8601DateFormatter`) allocated inside `var body: some View`—use modern Swift `FormatStyle` (`date.formatted(date: .abbreviated, time: .shortened)`) or cached static formatters.
- Confirm zero compiler warnings under Swift 6 strict concurrency (`swift build` or `xcodebuild`).
