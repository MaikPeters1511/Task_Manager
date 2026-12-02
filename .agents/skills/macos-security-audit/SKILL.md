---
name: macos-security-audit
description: >-
  Performs a comprehensive security audit of a macOS Swift application covering App Sandbox and
  Hardened Runtime entitlements, Info.plist / ATS settings, Keychain & CryptoKit usage, XPC / deep-link
  input boundaries, file access scopes, Unified Logging privacy leaks, and code signing / notarization readiness.
  Use when asked to review security, audit code before release, or check entitlements and vulnerabilities.
---

# macOS Swift Security Audit Runbook

Follow this structured procedure when auditing a macOS Swift codebase or release build.

## Step 1: Run the Automated macOS Security Scanner

Execute the bundled static & configuration scanner first to inventory all `.swift`, `.plist`, `.entitlements`, and `.xcprivacy` files:
- Script: [scan_macos_security.sh](./scripts/scan_macos_security.sh)
- Command: `bash .agents/skills/macos-security-audit/scripts/scan_macos_security.sh`

## Step 2: Inspect Entitlements, Plists & Build Settings

1. **Entitlements (`*.entitlements`)**:
   - Confirm `com.apple.security.app-sandbox` is `true` (or explicitly documented if distributed outside Mac App Store with Developer ID + Hardened Runtime).
   - Flag any Hardened Runtime relaxations (`cs.disable-library-validation`, `cs.allow-dyld-environment-variables`, `cs.allow-unsigned-executable-memory`, `get-task-allow` in Release).
2. **`Info.plist` & URL Schemes**:
   - Verify `NSAppTransportSecurity` does not enable `NSAllowsArbitraryLoads` or insecure HTTP exceptions.
   - Check `CFBundleURLTypes` (custom URL schemes) and trace every `onOpenURL` / `application(_:open:)` handler for unvalidated path, SQL/predicate, or command injection.
3. **Build Configuration (`*.xcodeproj` / `Package.swift`)**:
   - Check `ENABLE_HARDENED_RUNTIME = YES` in Xcode build settings.
   - Review third-party SwiftPM dependencies (`Package.resolved`) for unpinned branches (`branch: "main"`) instead of exact semver tags or commit revisions.

## Step 3: Deep Code Review Across Trust Boundaries

Audit every place untrusted or sensitive data crosses a boundary:
- **Secrets**: Are API keys, passwords, sync tokens, or encryption keys ever stored in `UserDefaults`, `@AppStorage`, SwiftData plaintext attributes, or hardcoded string literals?
- **Cryptography**: Are nonces random per seal? Is associated data authenticated (`AES.GCM`)? Are keys stored in Data Protection Keychain?
- **File System & Bookmarks**: Are `startAccessingSecurityScopedResource()` calls balanced with `defer { stopAccessingSecurityScopedResource() }`? Are user-supplied filenames sanitized against `../` path traversal and symlink attacks?
- **Subprocesses & IPC**: If `Foundation.Process` is used, confirm it passes an explicit executable path (e.g., `/usr/bin/...`) and argument array—**never** `/bin/sh -c` with interpolated user strings! If XPC is used, verify `setCodeSigningRequirement` and `NSSecureCoding`.
- **Logging**: Check that `print()`/`NSLog()` are absent from sensitive paths and `os.Logger` interpolations do not mark PII or credentials `.public`.

## Step 4: Built App Bundle Verification (When `.app` Artifact Exists)

If a compiled `.app` bundle is available, verify code signing, Hardened Runtime flags (`flags=0x10000(runtime)`), and Gatekeeper assessment:
```bash
codesign -dv --verbose=4 --entitlements - Path/To/App.app
codesign --verify --deep --strict --verbose=2 Path/To/App.app
spctl -a -t exec -vv Path/To/App.app
```

## Step 5: Produce Severity-Graded Report

Summarize findings ordered by `CRITICAL` → `HIGH` → `MEDIUM` → `LOW` → `INFO`, citing exact file links (`[File.swift](file:///.../File.swift#L10-L25)`), concrete exploit/compliance impact, and drop-in Swift/plist remediation.
