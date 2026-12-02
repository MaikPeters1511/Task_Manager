---
name: macos-security-implementation
description: >-
  Implements secure macOS features in Swift 6: Data Protection Keychain, Touch ID / LocalAuthentication,
  CryptoKit authenticated encryption, App Sandbox & Hardened Runtime entitlements, Security-Scoped Bookmarks,
  NSXPCConnection peer verification, TLS pinning, and privacy-redacted Unified Logging (os.Logger).
  Use whenever adding authentication, secret storage, encryption, file permissions, IPC, or networking.
---

# macOS Security Implementation Playbook (Swift 6)

Follow these playbooks whenever building security-sensitive components in a macOS Swift app.

## 1. Secrets & Biometric Storage (Keychain + Touch ID)

- Store API tokens, symmetric keys, OAuth refresh tokens, and user secrets exclusively in the **macOS Data Protection Keychain** (`kSecUseDataProtectionKeychain: true`).
- Scope items tightly to the app's bundle/access group and device (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
- Require Touch ID / user presence (`SecAccessControlCreateWithFlags(..., .userPresence, ...)`) for high-sensitivity vault actions.
- See production-ready Swift 6 code in [keychain-and-cryptokit-recipes.md](./references/keychain-and-cryptokit-recipes.md).

## 2. Authenticated Encryption & Hashing (`CryptoKit`)

- **Symmetric Encryption**: Use `AES.GCM.seal(_:using:authenticating:)` or `ChaChaPoly.seal(...)` with a fresh random nonce (default `AES.GCM.Nonce()`) per encryption operation. Persist `sealedBox.combined` (`nonce || ciphertext || tag`).
- **Key Derivation**: Derive keys from user passphrases using `HKDF<SHA256>` (after memory-hard KDF/Argon2/PBKDF2 with random salt and high iteration count—never raw `SHA256(password)`!).
- **Hardware-Backed Keys**: When signing or performing key agreement bound to the Mac's hardware, check `SecureEnclave.isAvailable` and use `SecureEnclave.P256` with graceful fallback.
- Reference recipes: [keychain-and-cryptokit-recipes.md](./references/keychain-and-cryptokit-recipes.md).

## 3. App Sandbox, Hardened Runtime & File Access

1. Keep `com.apple.security.app-sandbox = true` enabled in every app target's `.entitlements`.
2. Add capability entitlements strictly on demand:
   - Outgoing HTTPS client requests only: `com.apple.security.network.client = true` (do **not** add `network.server` unless listening on a socket).
   - User-chosen file read/write via `NSOpenPanel`/`NSSavePanel`: `com.apple.security.files.user-selected.read-write = true`.
3. Persist external file/folder access across launches with **Security-Scoped Bookmarks** (`bookmarkData(options: .withSecurityScope)`), and always bracket access:
   ```swift
   guard url.startAccessingSecurityScopedResource() else {
       throw FileAccessError.securityScopeDenied
   }
   defer { url.stopAccessingSecurityScopedResource() }
   ```
4. For Hardened Runtime rules, XPC peer code-signing validation, and `PrivacyInfo.xcprivacy`, read [entitlements-and-xpc-hardening.md](./references/entitlements-and-xpc-hardening.md).

## 4. Privacy-Safe Unified Logging (`os.Logger`)

Replace all `print()` / `NSLog()` calls in production targets with `os.Logger`:

```swift
import OSLog

extension Logger {
    static let security = Logger(subsystem: Bundle.main.bundleIdentifier ?? "app", category: "security")
}

// Always redact user identifiers, file paths, and tokens:
Logger.security.info("Vault unlocked for account \(accountID, privacy: .private(mask: .hash))")
Logger.security.error("Token refresh failed with HTTP status \(statusCode, privacy: .public)")
```

## 5. TDD & Validation Steps

1. Follow `macos-swift-tdd` (`.agents/skills/macos-swift-tdd/SKILL.md`): write positive and negative security unit tests (`#expect(throws:)`) before implementing security validators, CryptoKit sealing, or Keychain helpers.
2. Validate plist/entitlement XML syntax:
   `plutil -lint <path-to-Info.plist-or-entitlements>`
3. Run `swift test` with Swift 6 strict concurrency enabled.
4. Run the security scanner script:
   `bash .agents/skills/macos-security-audit/scripts/scan_macos_security.sh`
