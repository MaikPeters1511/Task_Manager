# Keychain, Touch ID & CryptoKit Reference Recipes (Swift 6)

## 1. Sendable Data Protection Keychain Store

Note: `kSecUseDataProtectionKeychain: true` requires a signed macOS app bundle with valid provisioning/entitlements (as opposed to an unsigned command-line binary).

```swift
import Foundation
import LocalAuthentication
import Security

enum KeychainError: Error, Sendable {
    case unexpectedStatus(OSStatus)
    case invalidData
    case accessControlCreationFailed
}

struct KeychainVault: Sendable {
    let service: String

    func saveSecret(_ data: Data, account: String, requireBiometrics: Bool = false) throws {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true
        ]

        // Delete existing item first to ensure clean attribute update
        SecItemDelete(query as CFDictionary)

        query[kSecValueData] = data
        if requireBiometrics {
            var error: Unmanaged<CFError>?
            guard let access = SecAccessControlCreateWithFlags(
                nil,
                kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                .userPresence,
                &error
            ) else {
                throw KeychainError.accessControlCreationFailed
            }
            query[kSecAttrAccessControl] = access
        } else {
            query[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        }

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func readSecret(account: String, promptReason: String? = nil) throws -> Data? {
        let context = LAContext()
        if let promptReason {
            context.localizedReason = promptReason
        }

        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne,
            kSecUseAuthenticationContext: context
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
        guard let data = item as? Data else {
            throw KeychainError.invalidData
        }
        return data
    }

    func deleteSecret(account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}
```

## 2. Authenticated Symmetric Encryption (`CryptoKit` AES-GCM)

Always authenticate associated metadata (`authenticatedData`, such as record ID or schema version) so ciphertexts cannot be swapped across records undetected:

```swift
import CryptoKit
import Foundation

enum VaultCryptoError: Error, Sendable {
    case invalidCombinedPayload
}

enum VaultCrypto {
    static func generateKey() -> SymmetricKey {
        SymmetricKey(size: .bits256)
    }

    static func encrypt(_ plaintext: Data, using key: SymmetricKey, contextAAD: Data) throws -> Data {
        let sealedBox = try AES.GCM.seal(plaintext, using: key, authenticating: contextAAD)
        guard let combined = sealedBox.combined else {
            throw VaultCryptoError.invalidCombinedPayload
        }
        return combined
    }

    static func decrypt(_ combined: Data, using key: SymmetricKey, contextAAD: Data) throws -> Data {
        let sealedBox = try AES.GCM.SealedBox(combined: combined)
        return try AES.GCM.open(sealedBox, using: key, authenticating: contextAAD)
    }
}
```
