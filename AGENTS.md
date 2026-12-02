# macOS Swift Application — Agent & Skill Architecture

This workspace targets a native **macOS application written in Swift 6** (SwiftUI + AppKit, App Sandbox, Hardened Runtime).

## Custom Agents (`.agents/agents/`)

Delegate specialized work to the dedicated workspace agents (or select them directly as your active agent):

| Agent | Role & When to Delegate |
| :--- | :--- |
| `macos-tdd` | **macOS Swift 6 TDD & Test Architect**. Delegate writing failing Swift Testing (`@Suite`, `@Test`, `#expect`) specs first (Red), protocol-mockable OS providers, ViewModel unit tests, and test hygiene verification. |
| `macos-frontend` | **macOS UI/UX Specialist (SwiftUI & AppKit)**. Delegate view design, window/scene management (`WindowGroup`, `Settings`, `MenuBarExtra`, `NSPanel`), `@Observable` + `@MainActor` state models, animations, keyboard shortcuts, and Apple HIG / VoiceOver polish. |
| `macos-security` | **macOS Security Engineer (Swift)**. Delegate Keychain + Touch ID (`LocalAuthentication`), `CryptoKit` encryption, `.entitlements` / App Sandbox / Hardened Runtime setup, Security-Scoped Bookmarks, XPC peer validation, TLS pinning, and `os.Logger` privacy hardening. |
| `macos-security-auditor` | **Read-Only Security Auditor Subagent**. Invoke in parallel after feature work or before releases for independent vulnerability, plist, and entitlement reviews without file modifications. |

## Workspace Skills (`.agents/skills/`)

- **`macos-swift-tdd`**: Strict Red → Green → Refactor Test-Driven Development workflow in Swift 6 (`import Testing`, `@MainActor` ViewModel specs, deterministic mocks, and `scripts/check_tdd_coverage.sh`).
- **`macos-swiftui-frontend`**: Architecture & patterns for macOS scenes, `NavigationSplitView`/`Table`, `@Observable`, `NSViewRepresentable`, `NSPanel`, and HIG/Accessibility.
- **`macos-ui-polish-and-verification`**: Post-implementation UI review workflow and automated frontend pattern check (`scripts/check_frontend_patterns.sh`).
- **`macos-security-implementation`**: Production Swift 6 recipes for Data Protection Keychain, Touch ID, `CryptoKit` AES-GCM, App Sandbox, XPC hardening, and `PrivacyInfo.xcprivacy`.
- **`macos-security-audit`**: Threat-boundary audit runbook and static security/entitlements scanner (`scripts/scan_macos_security.sh`).

## Core Project Rules

1. **Test-Driven Development (TDD First)**: Follow strict Red → Green → Refactor using Swift 6 `Testing` (`@Suite`, `@Test`, `#expect`). Write failing unit tests before implementing models, ViewModels, or security validators, and keep tests deterministic without `sleep()`.
2. **Swift 6 Strict Concurrency**: Annotate UI view models and AppKit bridges with `@MainActor`; prefer `@Observable` over `ObservableObject` and `.task` over `.onAppear` for async work.
3. **macOS-Native UX**: Never ship iOS-style idioms (`NavigationView`, missing keyboard shortcuts, unlabeled icon buttons, or unconstrained window sizes).
4. **Zero Plaintext Secrets**: Never store tokens, passwords, or keys in `UserDefaults`, `@AppStorage`, source code, or unencrypted files—always use the Data Protection Keychain.
5. **Privacy-Redacted Logging**: Use `os.Logger` with explicit `privacy: .private` / `.sensitive` annotations instead of `print()` or `NSLog()`.
