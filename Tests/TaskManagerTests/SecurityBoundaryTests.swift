import Foundation
import Testing
@testable import TaskManagerCore

@Suite("Safe Task Validator & Signal Authorization")
struct SafeTaskValidatorTests {
    @Test("Rejects empty and whitespace-only task targets", arguments: [
        "",
        "   ",
        "\t\n "
    ])
    func rejectsEmptyTargets(rawInput: String) {
        #expect(throws: TaskSecurityError.emptyTarget) {
            _ = try SafeTaskValidator.validateTargetPath(rawInput)
        }
    }

    @Test("Rejects shell metacharacters in task targets", arguments: [
        "/Applications/Calculator.app; id",
        "/Applications/Calculator.app | cat",
        "/Applications/Calculator.app & whoami",
        "/Applications/`uname`.app",
        "/Applications/$HOME/Calculator.app"
    ])
    func rejectsShellMetacharacters(rawInput: String) {
        #expect(throws: TaskSecurityError.unsafeCharactersDetected) {
            _ = try SafeTaskValidator.validateTargetPath(rawInput)
        }
    }

    @Test("Rejects relative path traversal sequences", arguments: [
        "../Calculator.app",
        "/Applications/../System/Library/CoreServices/Finder.app",
        "/Users/Shared/../../etc/passwd"
    ])
    func rejectsPathTraversal(rawInput: String) {
        #expect(throws: TaskSecurityError.pathTraversalDetected) {
            _ = try SafeTaskValidator.validateTargetPath(rawInput)
        }
    }

    @Test("Rejects direct shell and interpreter executables", arguments: [
        "/bin/sh",
        "/bin/zsh",
        "/bin/bash",
        "/usr/bin/env",
        "/opt/homebrew/bin/bash",
        "/usr/bin/osascript",
        "/usr/bin/python3"
    ])
    func rejectsDisallowedShellExecutables(shellPath: String) {
        #expect(throws: TaskSecurityError.disallowedShellExecutable) {
            _ = try SafeTaskValidator.validateTargetPath(shellPath)
        }
    }

    @Test("Rejects existing non-app script files such as .command or .sh")
    func rejectsNonAppBundleScriptFiles() throws {
        let fileManager = FileManager.default
        let scriptURL = fileManager.temporaryDirectory
            .appendingPathComponent("UnsafeScript_\(UUID().uuidString).command")
        try Data("echo test".utf8).write(to: scriptURL)
        defer {
            try? fileManager.removeItem(at: scriptURL)
        }

        #expect(throws: TaskSecurityError.disallowedShellExecutable) {
            _ = try SafeTaskValidator.validateTargetPath(scriptURL.path)
        }
    }

    @Test("Rejects non-existent target paths")
    func rejectsMissingTargetPath() {
        let missingPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("NonExistentTaskManagerTarget_\(UUID().uuidString).app")
            .path
        #expect(throws: TaskSecurityError.targetNotFound) {
            _ = try SafeTaskValidator.validateTargetPath(missingPath)
        }
    }

    @Test("Accepts an existing safe application bundle path")
    func acceptsExistingSafeApplicationBundle() throws {
        let fileManager = FileManager.default
        let tempAppURL = fileManager.temporaryDirectory
            .appendingPathComponent("SafeTaskCalculator_\(UUID().uuidString).app", isDirectory: true)
        try fileManager.createDirectory(at: tempAppURL, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: tempAppURL)
        }

        let validatedURL = try SafeTaskValidator.validateTargetPath(tempAppURL.path)
        #expect(validatedURL.standardizedFileURL.path == tempAppURL.standardizedFileURL.path)
    }

    @Test("Rejects signals targeting launchd or kernel PIDs (pid <= 1)", arguments: [
        Int32(-1),
        Int32(0),
        Int32(1)
    ])
    func rejectsProtectedSystemPIDs(pid: Int32) {
        #expect(throws: TaskSecurityError.protectedSystemProcess(pid: pid)) {
            try SafeTaskValidator.authorizeSignal(pid: pid, processUID: 501, currentUID: 501)
        }
    }

    @Test("Rejects signals targeting processes owned by another UID")
    func rejectsForeignUIDProcessSignal() {
        #expect(throws: TaskSecurityError.unauthorizedProcessOwner(pid: 450)) {
            try SafeTaskValidator.authorizeSignal(pid: 450, processUID: 88, currentUID: 501)
        }
    }

    @Test("Permits signals when PID > 1 and process UID matches current UID")
    func authorizesSameOwnerProcessSignal() throws {
        try SafeTaskValidator.authorizeSignal(pid: 2100, processUID: 501, currentUID: 501)
    }
}

@Suite("Diagnostic Vault Sealer (CryptoKit AES-GCM)")
struct DiagnosticVaultSealerTests {
    private let validKey = Data(repeating: 0x42, count: 32)

    @Test("Seals and decrypts diagnostic payload round-trip")
    func roundTripSealAndOpen() throws {
        let sealer = DiagnosticVaultSealer()
        let plaintext = Data("Task-Manager Diagnosebericht: CPU 24,2%, RAM 6,6 GB".utf8)

        let ciphertext = try sealer.seal(plaintext, keyData: validKey)
        #expect(!ciphertext.isEmpty)
        #expect(ciphertext != plaintext)

        let opened = try sealer.open(ciphertext, keyData: validKey)
        #expect(opened == plaintext)
    }

    @Test("Produces distinct ciphertexts for identical plaintexts using random nonces")
    func distinctCiphertextsPerSeal() throws {
        let sealer = DiagnosticVaultSealer()
        let plaintext = Data("Deterministischer Klartext mit zufälligem Nonce".utf8)

        let first = try sealer.seal(plaintext, keyData: validKey)
        let second = try sealer.seal(plaintext, keyData: validKey)

        #expect(!first.isEmpty)
        #expect(!second.isEmpty)
        #expect(first != second)
    }

    @Test("Rejects tampered ciphertext or authentication tag")
    func rejectsTamperedCiphertext() throws {
        let sealer = DiagnosticVaultSealer()
        let plaintext = Data("Integritätsgeschützter Diagnoseeintrag".utf8)

        var ciphertext = try sealer.seal(plaintext, keyData: validKey)
        try #require(ciphertext.count >= 28)

        ciphertext[ciphertext.count - 1] ^= 0xFF

        #expect(throws: TaskSecurityError.self) {
            _ = try sealer.open(ciphertext, keyData: validKey)
        }
    }

    @Test("Rejects invalid symmetric key lengths", arguments: [
        0,
        16,
        31,
        64
    ])
    func rejectsInvalidKeyLengths(byteCount: Int) {
        let sealer = DiagnosticVaultSealer()
        let badKey = Data(repeating: 0xAA, count: byteCount)
        let payload = Data("Geheimer Bericht".utf8)

        #expect(throws: TaskSecurityError.self) {
            _ = try sealer.seal(payload, keyData: badKey)
        }
        #expect(throws: TaskSecurityError.self) {
            _ = try sealer.open(Data(repeating: 0x11, count: 48), keyData: badKey)
        }
    }
}
