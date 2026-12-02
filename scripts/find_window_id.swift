import CoreGraphics
import Foundation

// Prints the window ID of the first on-screen "Task-Manager" main window.
let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
    exit(1)
}
for window in list {
    let owner = window[kCGWindowOwnerName as String] as? String ?? ""
    let layer = window[kCGWindowLayer as String] as? Int ?? 0
    let bounds = window[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
    if owner == "TaskManagerApp" || owner == "Task-Manager", layer == 0, (bounds["Width"] ?? 0) > 400 {
        print(window[kCGWindowNumber as String] as? Int ?? 0)
        exit(0)
    }
}
exit(2)
