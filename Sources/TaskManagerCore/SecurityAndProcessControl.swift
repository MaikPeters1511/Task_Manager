import AppKit
import CryptoKit
import Darwin
import Foundation
import OSLog
import Security

// MARK: - Unified Privacy-Safe Security Logger

public enum AppSecurityLogger: Sendable {
    private static let logger = Logger(subsystem: "com.maik.taskmanager", category: "security")

    public static func logProcessSignal(action: String, pid: Int32, force: Bool) {
        logger.notice(
            "Process control action=\(action, privacy: .public) pid=\(pid, privacy: .public) force=\(force, privacy: .public)"
        )
    }

    public static func logEfficiencyModeChanged(pid: Int32, enabled: Bool) {
        logger.info(
            "Efficiency mode updated pid=\(pid, privacy: .public) enabled=\(enabled, privacy: .public)"
        )
    }

    public static func logTaskLaunched(url: URL) {
        logger.notice(
            "Launched validated target path=\(url.path, privacy: .private)"
        )
    }

    public static func logSecurityRejection(reason: String, target: String) {
        logger.error(
            "Security boundary rejected input reason=\(reason, privacy: .public) target=\(target, privacy: .private)"
        )
    }

    public static func logVaultEvent(_ event: String) {
        logger.info("Diagnostic vault event=\(event, privacy: .public)")
    }
}

// MARK: - Safe Task Path & Signal Authorization Validator

public enum SafeTaskValidator: Sendable {
    private static let forbiddenMetacharacters: Set<Character> = [
        ";", "|", "&", "`", "$", "\n", "\r", ">", "<", "\0"
    ]

    private static let disallowedInterpreterDirectories: Set<String> = [
        "/bin",
        "/usr/bin",
        "/private/bin",
        "/sbin",
        "/usr/sbin"
    ]

    private static let disallowedInterpreterNames: Set<String> = [
        "sh",
        "zsh",
        "bash",
        "csh",
        "tcsh",
        "ksh",
        "dash",
        "env",
        "osascript",
        "python",
        "python3",
        "perl",
        "ruby"
    ]

    private static let disallowedScriptExtensions: Set<String> = [
        "sh", "zsh", "bash", "command", "tool", "terminal", "py", "pl", "rb", "scpt", "applescript"
    ]

    public static func validateTargetPath(_ rawInput: String) throws -> URL {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TaskSecurityError.emptyTarget
        }

        if trimmed.contains(where: { forbiddenMetacharacters.contains($0) }) {
            AppSecurityLogger.logSecurityRejection(reason: "unsafe_metacharacters", target: trimmed)
            throw TaskSecurityError.unsafeCharactersDetected
        }

        if trimmed.contains("..") || trimmed.split(separator: "/").contains("..") {
            AppSecurityLogger.logSecurityRejection(reason: "path_traversal", target: trimmed)
            throw TaskSecurityError.pathTraversalDetected
        }

        let standardizedURL = URL(fileURLWithPath: trimmed).standardizedFileURL
        if isDisallowedInterpreter(standardizedURL) {
            AppSecurityLogger.logSecurityRejection(reason: "disallowed_interpreter", target: trimmed)
            throw TaskSecurityError.disallowedShellExecutable
        }

        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: standardizedURL.path) {
            let resolvedURL = standardizedURL.resolvingSymlinksInPath()
            if isDisallowedInterpreter(resolvedURL) || resolvedURL.pathExtension.lowercased() != "app" {
                AppSecurityLogger.logSecurityRejection(reason: "non_app_bundle_rejected", target: trimmed)
                throw TaskSecurityError.disallowedShellExecutable
            }
            return resolvedURL
        }

        if !trimmed.contains("/"), let resolvedAppURL = resolveSimpleApplicationName(trimmed, fileManager: fileManager) {
            let canonicalAppURL = resolvedAppURL.resolvingSymlinksInPath()
            if isDisallowedInterpreter(canonicalAppURL) || canonicalAppURL.pathExtension.lowercased() != "app" {
                AppSecurityLogger.logSecurityRejection(reason: "disallowed_interpreter", target: trimmed)
                throw TaskSecurityError.disallowedShellExecutable
            }
            return canonicalAppURL
        }

        AppSecurityLogger.logSecurityRejection(reason: "target_not_found", target: trimmed)
        throw TaskSecurityError.targetNotFound
    }

    public static func authorizeSignal(
        pid: Int32,
        processUID: uid_t,
        currentUID: uid_t = getuid()
    ) throws {
        if pid <= 1 {
            AppSecurityLogger.logSecurityRejection(reason: "protected_system_pid", target: String(pid))
            throw TaskSecurityError.protectedSystemProcess(pid: pid)
        }

        if processUID != currentUID {
            AppSecurityLogger.logSecurityRejection(reason: "foreign_uid_process", target: String(pid))
            throw TaskSecurityError.unauthorizedProcessOwner(pid: pid)
        }
    }

    private static func isDisallowedInterpreter(_ url: URL) -> Bool {
        let candidates = [url.standardizedFileURL, url.resolvingSymlinksInPath()]
        for candidate in candidates {
            let binaryName = candidate.lastPathComponent.lowercased()
            let ext = candidate.pathExtension.lowercased()
            if disallowedInterpreterNames.contains(binaryName) || disallowedScriptExtensions.contains(ext) {
                return true
            }
        }
        return false
    }

    private static func resolveSimpleApplicationName(_ name: String, fileManager: FileManager) -> URL? {
        let strippedName = name.lowercased().hasSuffix(".app")
            ? String(name.dropLast(4))
            : name

        var candidateBundleNames: [String] = ["\(strippedName).app"]
        if strippedName.caseInsensitiveCompare("Rechner") == .orderedSame {
            candidateBundleNames.append("Calculator.app")
        } else if strippedName.caseInsensitiveCompare("Aktivitätsanzeige") == .orderedSame {
            candidateBundleNames.append("Activity Monitor.app")
        }

        let searchRoots = [
            "/System/Applications",
            "/System/Applications/Utilities",
            "/Applications"
        ]

        for root in searchRoots {
            let rootURL = URL(fileURLWithPath: root, isDirectory: true)
            for bundleName in candidateBundleNames {
                let candidateURL = rootURL.appendingPathComponent(bundleName, isDirectory: true).standardizedFileURL
                if fileManager.fileExists(atPath: candidateURL.path) {
                    return candidateURL
                }
            }
        }

        return nil
    }
}

// MARK: - CryptoKit AES-GCM Diagnostic Vault Sealer

public struct DiagnosticVaultSealer: Sendable {
    private static let requiredKeyByteCount = 32

    public init() {}

    public func seal(_ plaintext: Data, keyData: Data) throws -> Data {
        guard keyData.count == Self.requiredKeyByteCount else {
            throw TaskSecurityError.encryptionFailed
        }

        let symmetricKey = SymmetricKey(data: keyData)
        do {
            let nonce = AES.GCM.Nonce()
            let sealedBox = try AES.GCM.seal(plaintext, using: symmetricKey, nonce: nonce)
            guard let combined = sealedBox.combined else {
                throw TaskSecurityError.encryptionFailed
            }
            return combined
        } catch let securityError as TaskSecurityError {
            throw securityError
        } catch {
            throw TaskSecurityError.encryptionFailed
        }
    }

    public func open(_ combinedCiphertext: Data, keyData: Data) throws -> Data {
        guard keyData.count == Self.requiredKeyByteCount else {
            throw TaskSecurityError.encryptionFailed
        }

        let symmetricKey = SymmetricKey(data: keyData)
        do {
            let sealedBox = try AES.GCM.SealedBox(combined: combinedCiphertext)
            return try AES.GCM.open(sealedBox, using: symmetricKey)
        } catch {
            throw TaskSecurityError.authenticationTagMismatch
        }
    }
}

// MARK: - Data Protection Keychain Diagnostic Vault

public enum KeychainVaultError: Error, LocalizedError, Sendable, Equatable {
    case unexpectedStatus(OSStatus)
    case invalidKeyMaterial

    public var errorDescription: String? {
        localizedMessage(in: .german)
    }

    public func localizedMessage(in language: AppLanguage) -> String {
        switch self {
        case .unexpectedStatus(let status):
            return language.text(
                "Schlüsselbundzugriff fehlgeschlagen (Status \(status)).",
                "Keychain access failed (status \(status))."
            )
        case .invalidKeyMaterial:
            return language.text(
                "Ungültiges Schlüsselmaterial im Datenschutz-Schlüsselbund.",
                "Invalid key material in Data Protection Keychain."
            )
        }
    }
}

public struct KeychainDiagnosticVault: Sendable {
    private static let ephemeralAdHocKey = OSAllocatedUnfairLock<Data?>(initialState: nil)

    public let service: String
    public let account: String

    public init(
        service: String = "com.maik.taskmanager.diagnostics",
        account: String = "diagnostic-snapshot-aes256"
    ) {
        self.service = service
        self.account = account
    }

    public func loadOrCreateSymmetricKey() throws -> SymmetricKey {
        do {
            if let existingKeyData = try readKeyData() {
                guard existingKeyData.count == 32 else {
                    throw KeychainVaultError.invalidKeyMaterial
                }
                AppSecurityLogger.logVaultEvent("loaded_existing_key")
                return SymmetricKey(data: existingKeyData)
            }

            let generatedKey = SymmetricKey(size: .bits256)
            let rawKeyData = generatedKey.withUnsafeBytes { Data($0) }
            try saveKeyData(rawKeyData)
            AppSecurityLogger.logVaultEvent("generated_and_stored_key")
            return generatedKey
        } catch KeychainVaultError.unexpectedStatus(errSecMissingEntitlement) {
            // Ad-hoc signed local builds lack Apple provisioning profiles for secd (-34018);
            // keep an ephemeral in-memory 256-bit key in RAM only (never UserDefaults or disk).
            let cached = Self.ephemeralAdHocKey.withLock { slot -> Data in
                if let existing = slot { return existing }
                let fresh = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
                slot = fresh
                return fresh
            }
            AppSecurityLogger.logVaultEvent("using_ephemeral_ram_key_adhoc_build")
            return SymmetricKey(data: cached)
        }
    }

    public func saveKeyData(_ keyData: Data) throws {
        guard keyData.count == 32 else {
            throw KeychainVaultError.invalidKeyMaterial
        }

        let matchQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true
        ]

        let addQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecAttrSynchronizable: false,
            kSecValueData: keyData
        ]

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        if addStatus == errSecDuplicateItem {
            let updateAttrs: [CFString: Any] = [kSecValueData: keyData]
            let updateStatus = SecItemUpdate(matchQuery as CFDictionary, updateAttrs as CFDictionary)
            guard updateStatus == errSecSuccess else {
                throw KeychainVaultError.unexpectedStatus(updateStatus)
            }
            return
        }

        guard addStatus == errSecSuccess else {
            throw KeychainVaultError.unexpectedStatus(addStatus)
        }
    }

    public func readKeyData() throws -> Data? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainVaultError.unexpectedStatus(status)
        }
        guard let data = item as? Data, data.count == 32 else {
            throw KeychainVaultError.invalidKeyMaterial
        }
        return data
    }

    public func deleteKey() throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecUseDataProtectionKeychain: true
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainVaultError.unexpectedStatus(status)
        }
        AppSecurityLogger.logVaultEvent("deleted_key")
    }

    public func sealSnapshot(_ plaintext: Data) throws -> Data {
        let key = try loadOrCreateSymmetricKey()
        let keyData = key.withUnsafeBytes { Data($0) }
        return try DiagnosticVaultSealer().seal(plaintext, keyData: keyData)
    }

    public func openSnapshot(_ combinedCiphertext: Data) throws -> Data {
        let key = try loadOrCreateSymmetricKey()
        let keyData = key.withUnsafeBytes { Data($0) }
        return try DiagnosticVaultSealer().open(combinedCiphertext, keyData: keyData)
    }
}

// MARK: - Live macOS Process Controller

public struct LiveMacProcessController: ProcessControlling, Sendable {
    public init() {}

    public func terminateProcess(pid: Int32, force: Bool) async throws {
        try Self.authorizeLiveProcess(pid: pid)

        let terminatedViaAppKit = await MainActor.run { () -> Bool in
            guard let runningApp = NSRunningApplication(processIdentifier: pid) else {
                return false
            }
            return force ? runningApp.forceTerminate() : runningApp.terminate()
        }

        if !terminatedViaAppKit {
            let signal = force ? SIGKILL : SIGTERM
            let result = Darwin.kill(pid, signal)
            if result != 0 && errno != ESRCH {
                if errno == EPERM || errno == EACCES {
                    throw TaskSecurityError.unauthorizedProcessOwner(pid: pid)
                }
                throw TaskSecurityError.targetNotFound
            }
        }

        AppSecurityLogger.logProcessSignal(
            action: force ? "forceTerminate" : "terminate",
            pid: pid,
            force: force
        )
    }

    public func setEfficiencyMode(pid: Int32, enabled: Bool) async throws {
        try Self.authorizeLiveProcess(pid: pid)

        let targetNice: Int32 = enabled ? 15 : 0
        let result = Darwin.setpriority(PRIO_PROCESS, id_t(pid), targetNice)
        if result != 0 {
            let err = errno
            if err == ESRCH {
                throw TaskSecurityError.targetNotFound
            }
            if err == EPERM || err == EACCES {
                throw TaskSecurityError.unauthorizedProcessOwner(pid: pid)
            }
        }

        AppSecurityLogger.logEfficiencyModeChanged(pid: pid, enabled: enabled)
    }

    public func launchNewTask(target: String) async throws {
        let url = try SafeTaskValidator.validateTargetPath(target)
        let configuration = NSWorkspace.OpenConfiguration()
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        AppSecurityLogger.logTaskLaunched(url: url)
    }

    private static func authorizeLiveProcess(pid: Int32) throws {
        let currentUID = getuid()
        if pid <= 1 {
            try SafeTaskValidator.authorizeSignal(
                pid: pid,
                processUID: currentUID,
                currentUID: currentUID
            )
        }

        var bsdInfo = proc_bsdinfo()
        let bsdSize = Int32(MemoryLayout<proc_bsdinfo>.stride)
        let bytesRead = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, bsdSize)
        guard bytesRead == bsdSize else {
            let err = errno
            if err == EPERM || err == EACCES {
                throw TaskSecurityError.unauthorizedProcessOwner(pid: pid)
            }
            throw TaskSecurityError.targetNotFound
        }

        try SafeTaskValidator.authorizeSignal(
            pid: pid,
            processUID: bsdInfo.pbi_uid,
            currentUID: currentUID
        )
    }
}
