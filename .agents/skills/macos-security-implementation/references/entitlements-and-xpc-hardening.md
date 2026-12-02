# Entitlements, Hardened Runtime, XPC & Privacy Manifest Hardening

## 1. Minimal macOS `.entitlements` Baseline

A clean, sandboxed macOS client app `.entitlements` should start minimal:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.files.user-selected.read-write</key>
    <true/>
</dict>
</plist>
```

### High-Risk Entitlements (Never Enable Without Explicit Justification)
- `com.apple.security.cs.disable-library-validation`: Allows loading arbitrary unsigned/third-party dylibs—prime dylib hijacking vector on macOS.
- `com.apple.security.cs.allow-dyld-environment-variables`: Enables `DYLD_INSERT_LIBRARIES` code injection.
- `com.apple.security.cs.allow-unsigned-executable-memory`: Weakens W^X memory protection; use `com.apple.security.cs.allow-jit` instead if a JS/WASM JIT engine is genuinely required.
- `com.apple.security.temporary-exception.*`: Rejected by Mac App Store review unless strictly documented and threatens sandbox isolation.

## 2. Hardening `NSXPCConnection` (Privileged Helpers / XPC Services)

If the app communicates with an XPC service or `SMAppService` daemon/agent:
1. **Verify Peer Identity**: On macOS 13+, enforce code-signing requirements directly on the listener/connection (`connection.setCodeSigningRequirement(...)`) anchored to your Apple Developer Team ID and exact bundle identifier:
   ```swift
   let requirement = """
   anchor apple generic and identifier "com.example.TaskManager" \
   and certificate leaf[subject.OU] = "TEAMID1234"
   """
   newConnection.setCodeSigningRequirement(requirement)
   ```
2. **Restrict `NSXPCInterface` Classes**: Only pass value-like `NSSecureCoding`-compliant classes, explicitly whitelisting collection element classes via `interface.setClasses(_:for:argumentIndex:ofReply:)`.
3. **Never Pass Raw Shell Commands Over XPC**: Expose narrow, high-level operations with strict enum/typed arguments instead of arbitrary file paths or command strings.

## 3. App Privacy Manifest (`PrivacyInfo.xcprivacy`)

Include a `PrivacyInfo.xcprivacy` resource in the app target declaring:
- `NSPrivacyTracking` (`false` unless tracking across apps/sites)
- `NSPrivacyAccessedAPITypes` for any Required Reason APIs used (such as `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1`, or `NSPrivacyAccessedAPICategoryFileTimestamp` with reason `C617.1`).
