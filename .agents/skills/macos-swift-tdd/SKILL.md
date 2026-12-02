---
name: macos-swift-tdd
description: >-
  Enforces strict Test-Driven Development (Red-Green-Refactor) in Swift 6 for macOS applications
  using Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`, `#require`) and XCTest.
  Use before implementing any model, service, security boundary, or `@Observable` `@MainActor` ViewModel.
---

# macOS Swift 6 Test-Driven Development (TDD) Workflow

Every feature, bugfix, security boundary, and `@MainActor` `@Observable` ViewModel MUST be developed using strict **Red → Green → Refactor** Test-Driven Development.

## 1. The Iron Law of TDD (Red → Green → Refactor)

1. **RED — Write Failing Tests First**:
   - Define lightweight protocol boundaries or minimal stub types if needed so the test target compiles, or write tests against the target API before production logic exists.
   - Express exact behavioral specifications using Swift 6 `Testing` (`@Suite`, `@Test`, `#expect`, `#require`).
   - Run `swift test` and **observe the failure** (compilation failure on missing symbol or failing `#expect` assertion). Never skip watching a test fail first.
2. **GREEN — Write the Minimum Production Code to Pass**:
   - Implement clean, Swift 6 strict-concurrency-compliant production logic (`Sendable`, `@MainActor` where appropriate) that satisfies all test expectations.
   - Run `swift test` and confirm **0 failures** and **0 concurrency warnings**.
3. **REFACTOR — Clean Up Under Green Tests**:
   - Extract helpers, optimize data structures (e.g., ring buffers, pre-sorted comparators), and remove duplication while keeping `swift test` green after every change.

## 2. Architecture for Testability on macOS

To keep unit tests fast (< 100 ms), deterministic, and sandbox-safe:

- **Protocol-Backed System Providers**:
  Wrap OS calls (`sysctl`, Mach `host_processor_info`, `proc_pidinfo`, `NSWorkspace`, `SecItemCopyMatching`, network sockets) behind `Sendable` protocols:
  ```swift
  public protocol SystemMetricsProviding: Sendable {
      func fetchSnapshot() async -> SystemSnapshot
  }
  ```
- **Deterministic Clocks & Samples**:
  Pass timestamps or deterministic sample sequences into ViewModels and ring buffers instead of calling `Task.sleep` in unit tests.
- **`@MainActor` ViewModel Testing**:
  Annotate UI state test suites with `@MainActor` so `@Observable` ViewModels are exercised safely under Swift 6 strict concurrency:
  ```swift
  import Testing
  @testable import TaskManagerCore

  @Suite("Process Workspace ViewModel")
  @MainActor
  struct ProcessWorkspaceViewModelTests {
      @Test("Filters processes by name, publisher, or PID")
      func filtersProcessesByQuery() async {
          let mockProvider = MockMetricsProvider.sampleWindows11Fixture()
          let viewModel = TaskManagerViewModel(provider: mockProvider)
          await viewModel.refreshOnce()

          viewModel.searchQuery = "Firefox"
          #expect(viewModel.filteredAppGroups.count == 1)
          #expect(viewModel.filteredAppGroups.first?.name == "Firefox")
      }
  }
  ```

## 3. Security & Edge-Case Test Checklist

Always include negative and boundary tests alongside happy-path tests:
- **Empty & Extreme States**: 0 processes, 0-byte memory, 100%+ multi-core CPU saturation, counter wrap-around or monotonic deltas.
- **Locale & Formatting**: Explicit `Locale(identifier: "de_DE")` verification when testing localized units (`MB/s`, `MBit/s`, `GHz`).
- **Input Validation & Security**: Path traversal rejection (`../`), invalid executable URLs, empty queries, disallowed system PIDs (`pid <= 1`), and typed `Error` throws via `#expect(throws: ...)`.

## 4. Deep-Dive References & Verification Script

- **Swift Testing Recipes & Mock Patterns**: [swift-testing-patterns.md](./references/swift-testing-patterns.md)
- **Automated TDD Verification Script**: `bash .agents/skills/macos-swift-tdd/scripts/check_tdd_coverage.sh`
