import Foundation
import Observation

// MARK: - Language & Localization

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable, Codable {
    case german = "de"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .german: return "Deutsch"
        case .english: return "English"
        }
    }

    public var locale: Locale {
        switch self {
        case .german: return Locale(identifier: "de_DE")
        case .english: return Locale(identifier: "en_US")
        }
    }

    public func text(_ german: String, _ english: String) -> String {
        switch self {
        case .german: return german
        case .english: return english
        }
    }
}

// MARK: - Navigation & Settings

public enum SidebarSection: String, CaseIterable, Identifiable, Sendable, Codable {
    case processes
    case performance
    case appHistory
    case startupApps
    case users
    case details
    case services
    case settings

    public var id: String { rawValue }

    public var titleDE: String {
        title(in: .german)
    }

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .processes: return language.text("Prozesse", "Processes")
        case .performance: return language.text("Leistung", "Performance")
        case .appHistory: return language.text("App-Verlauf", "App history")
        case .startupApps: return language.text("Autostart von Apps", "Startup apps")
        case .users: return language.text("Benutzer", "Users")
        case .details: return "Details"
        case .services: return language.text("Dienste", "Services")
        case .settings: return language.text("Einstellungen", "Settings")
        }
    }

    public var systemImage: String {
        switch self {
        case .processes: return "square.grid.2x2"
        case .performance: return "waveform.path.ecg.rectangle"
        case .appHistory: return "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .startupApps: return "gauge.with.needle"
        case .users: return "person.2"
        case .details: return "list.bullet.rectangle"
        case .services: return "puzzlepiece.extension"
        case .settings: return "gearshape"
        }
    }

    public static var mainNavigationSections: [SidebarSection] {
        [.processes, .performance, .appHistory, .startupApps, .users, .details, .services]
    }
}

public enum UpdateSpeed: String, CaseIterable, Identifiable, Sendable, Codable {
    case high
    case normal
    case low
    case paused

    public var id: String { rawValue }

    public var titleDE: String {
        title(in: .german)
    }

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .high: return language.text("Hoch (0,5 s)", "High (0.5 s)")
        case .normal: return language.text("Normal (1,0 s)", "Normal (1.0 s)")
        case .low: return language.text("Niedrig (2,5 s)", "Low (2.5 s)")
        case .paused: return language.text("Angehalten", "Paused")
        }
    }

    public var intervalSeconds: TimeInterval? {
        switch self {
        case .high: return 0.5
        case .normal: return 1.0
        case .low: return 2.5
        case .paused: return nil
        }
    }
}

public enum CPUGraphMode: String, CaseIterable, Identifiable, Sendable, Codable {
    case overall
    case logicalProcessors

    public var id: String { rawValue }

    public var titleDE: String {
        title(in: .german)
    }

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .overall: return language.text("Gesamtauslastung", "Overall utilization")
        case .logicalProcessors: return language.text("Logische Prozessoren", "Logical processors")
        }
    }
}

public enum AppAppearancePreference: String, CaseIterable, Identifiable, Sendable, Codable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var titleDE: String {
        title(in: .german)
    }

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .system: return language.text("Systemeinstellung verwenden", "Use system setting")
        case .light: return language.text("Hell", "Light")
        case .dark: return language.text("Dunkel", "Dark")
        }
    }
}

public enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Sendable, Codable {
    case cpuAndMemory
    case cpuMemoryAndNetwork
    case cpuOnly
    case iconOnly

    public var id: String { rawValue }

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .cpuAndMemory:
            return language.text("CPU & Arbeitsspeicher", "CPU & Memory")
        case .cpuMemoryAndNetwork:
            return language.text("CPU, RAM & Netzwerk", "CPU, RAM & Network")
        case .cpuOnly:
            return language.text("Nur CPU", "CPU only")
        case .iconOnly:
            return language.text("Nur Symbol", "Icon only")
        }
    }
}

public struct MenuBarTelemetryReadout: Sendable, Equatable {
    public let mode: MenuBarDisplayMode
    public let showMetrics: Bool
    public let cpuFraction: Double
    public let memoryFraction: Double
    public let primaryLine: String?
    public let secondaryLine: String?
    public let networkDownLine: String?
    public let networkUpLine: String?
    public let accessibilitySummary: String

    public init(
        mode: MenuBarDisplayMode,
        showMetrics: Bool,
        cpuFraction: Double,
        memoryFraction: Double,
        primaryLine: String?,
        secondaryLine: String?,
        networkDownLine: String?,
        networkUpLine: String?,
        accessibilitySummary: String
    ) {
        self.mode = mode
        self.showMetrics = showMetrics
        self.cpuFraction = cpuFraction
        self.memoryFraction = memoryFraction
        self.primaryLine = primaryLine
        self.secondaryLine = secondaryLine
        self.networkDownLine = networkDownLine
        self.networkUpLine = networkUpLine
        self.accessibilitySummary = accessibilitySummary
    }
}

// MARK: - Process Domain

public enum ProcessCategory: String, Sendable, Codable, Comparable {
    case app
    case background
    case system

    private var sortOrder: Int {
        switch self {
        case .app: return 0
        case .background: return 1
        case .system: return 2
        }
    }

    public static func < (lhs: ProcessCategory, rhs: ProcessCategory) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }

    public var sectionTitleDE: String {
        sectionTitle(in: .german)
    }

    public func sectionTitle(in language: AppLanguage) -> String {
        switch self {
        case .app: return "Apps"
        case .background: return language.text("Hintergrundprozesse", "Background processes")
        case .system: return language.text("Systemprozesse", "System processes")
        }
    }
}

public enum ProcessStatus: String, Sendable, Codable, Equatable {
    case running
    case efficiencyMode
    case suspended

    public var labelDE: String {
        label(in: .german)
    }

    public func label(in language: AppLanguage) -> String {
        switch self {
        case .running: return ""
        case .efficiencyMode: return language.text("Effizienzmodus", "Efficiency mode")
        case .suspended: return language.text("Angehalten", "Suspended")
        }
    }

    fileprivate var sortRank: Int {
        switch self {
        case .efficiencyMode: return 0
        case .suspended: return 1
        case .running: return 2
        }
    }
}

public enum ProcessSortColumn: String, CaseIterable, Sendable, Codable {
    case name
    case status
    case cpu
    case memory
    case disk
    case network
}

public struct ProcessRow: Identifiable, Sendable, Equatable {
    public var id: Int32 { pid }
    public let pid: Int32
    public let ppid: Int32
    public let uid: uid_t
    public let name: String
    public let publisher: String
    public let bundleIdentifier: String?
    public let executablePath: String
    public let user: String
    public let category: ProcessCategory
    public var status: ProcessStatus
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let diskBytesPerSec: Double
    public let networkBitsPerSec: Double
    public let threads: Int
    public let portsOrHandles: Int
    public let cpuTimeSeconds: TimeInterval
    public var children: [ProcessRow]

    public init(
        pid: Int32,
        ppid: Int32 = 1,
        uid: uid_t = 501,
        name: String,
        publisher: String = "Apple Inc.",
        bundleIdentifier: String? = nil,
        executablePath: String = "",
        user: String = "maik",
        category: ProcessCategory,
        status: ProcessStatus = .running,
        cpuPercent: Double = 0,
        memoryBytes: UInt64 = 0,
        diskBytesPerSec: Double = 0,
        networkBitsPerSec: Double = 0,
        threads: Int = 1,
        portsOrHandles: Int = 10,
        cpuTimeSeconds: TimeInterval = 0,
        children: [ProcessRow] = []
    ) {
        self.pid = pid
        self.ppid = ppid
        self.uid = uid
        self.name = name
        self.publisher = publisher
        self.bundleIdentifier = bundleIdentifier
        self.executablePath = executablePath
        self.user = user
        self.category = category
        self.status = status
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.diskBytesPerSec = diskBytesPerSec
        self.networkBitsPerSec = networkBitsPerSec
        self.threads = threads
        self.portsOrHandles = portsOrHandles
        self.cpuTimeSeconds = cpuTimeSeconds
        self.children = children
    }

    public var totalGroupProcessCount: Int {
        1 + children.count
    }
}

// MARK: - Performance Domain

public enum PerformanceResource: String, CaseIterable, Identifiable, Sendable, Codable {
    case cpu
    case memory
    case disk
    case network
    case gpu

    public var id: String { rawValue }

    public var titleDE: String {
        title(in: .german)
    }

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return language.text("Arbeitsspeicher", "Memory")
        case .disk: return language.text("Datenträger 0", "Disk 0")
        case .network: return language.text("Netzwerk", "Network")
        case .gpu: return "GPU 0"
        }
    }
}

public struct CPUMetrics: Sendable, Equatable {
    public let brandString: String
    public let totalUsagePercent: Double
    public let systemPercent: Double
    public let userPercent: Double
    public let perCoreUsagePercent: [Double]
    public let currentFrequencyGHz: Double
    public let baseFrequencyGHz: Double
    public let sockets: Int
    public let physicalCores: Int
    public let logicalCores: Int
    public let virtualizationEnabled: Bool
    public let l1CacheBytes: UInt64
    public let l2CacheBytes: UInt64
    public let l3CacheBytes: UInt64
    public let processCount: Int
    public let threadCount: Int
    public let handleOrPortCount: Int
    public let uptimeSeconds: TimeInterval

    public init(
        brandString: String = "",
        totalUsagePercent: Double = 0,
        systemPercent: Double = 0,
        userPercent: Double = 0,
        perCoreUsagePercent: [Double] = [],
        currentFrequencyGHz: Double = 0,
        baseFrequencyGHz: Double = 0,
        sockets: Int = 1,
        physicalCores: Int = 1,
        logicalCores: Int = 1,
        virtualizationEnabled: Bool = true,
        l1CacheBytes: UInt64 = 0,
        l2CacheBytes: UInt64 = 0,
        l3CacheBytes: UInt64 = 0,
        processCount: Int = 0,
        threadCount: Int = 0,
        handleOrPortCount: Int = 0,
        uptimeSeconds: TimeInterval = 0
    ) {
        self.brandString = brandString
        self.totalUsagePercent = totalUsagePercent
        self.systemPercent = systemPercent
        self.userPercent = userPercent
        self.perCoreUsagePercent = perCoreUsagePercent
        self.currentFrequencyGHz = currentFrequencyGHz
        self.baseFrequencyGHz = baseFrequencyGHz
        self.sockets = sockets
        self.physicalCores = physicalCores
        self.logicalCores = logicalCores
        self.virtualizationEnabled = virtualizationEnabled
        self.l1CacheBytes = l1CacheBytes
        self.l2CacheBytes = l2CacheBytes
        self.l3CacheBytes = l3CacheBytes
        self.processCount = processCount
        self.threadCount = threadCount
        self.handleOrPortCount = handleOrPortCount
        self.uptimeSeconds = uptimeSeconds
    }
}

public struct MemoryMetrics: Sendable, Equatable {
    public let usedBytes: UInt64
    public let totalBytes: UInt64
    public let appMemoryBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64
    public let cachedFilesBytes: UInt64
    public let swapUsedBytes: UInt64

    public init(
        usedBytes: UInt64 = 0,
        totalBytes: UInt64 = 1,
        appMemoryBytes: UInt64 = 0,
        wiredBytes: UInt64 = 0,
        compressedBytes: UInt64 = 0,
        cachedFilesBytes: UInt64 = 0,
        swapUsedBytes: UInt64 = 0
    ) {
        self.usedBytes = usedBytes
        self.totalBytes = totalBytes
        self.appMemoryBytes = appMemoryBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
        self.cachedFilesBytes = cachedFilesBytes
        self.swapUsedBytes = swapUsedBytes
    }

    public var usagePercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, (Double(usedBytes) / Double(totalBytes)) * 100.0))
    }

    public var availableBytes: UInt64 {
        totalBytes > usedBytes ? (totalBytes - usedBytes) : 0
    }
}

public struct DiskMetrics: Sendable, Equatable {
    public let volumeName: String
    public let mediaType: String
    public let activePercent: Double
    public let readBytesPerSec: Double
    public let writeBytesPerSec: Double
    public let capacityBytes: UInt64
    public let freeBytes: UInt64

    public init(
        volumeName: String = "Macintosh HD",
        mediaType: String = "SSD (NVMe)",
        activePercent: Double = 0,
        readBytesPerSec: Double = 0,
        writeBytesPerSec: Double = 0,
        capacityBytes: UInt64 = 0,
        freeBytes: UInt64 = 0
    ) {
        self.volumeName = volumeName
        self.mediaType = mediaType
        self.activePercent = activePercent
        self.readBytesPerSec = readBytesPerSec
        self.writeBytesPerSec = writeBytesPerSec
        self.capacityBytes = capacityBytes
        self.freeBytes = freeBytes
    }
}

public struct NetworkMetrics: Sendable, Equatable {
    public let interfaceName: String
    public let connectionType: String
    public let ipv4Address: String
    public let ipv6Address: String
    public let sendBitsPerSec: Double
    public let receiveBitsPerSec: Double
    public let totalSentBytes: UInt64
    public let totalReceivedBytes: UInt64

    public init(
        interfaceName: String = "en0",
        connectionType: String = "WLAN / Ethernet",
        ipv4Address: String = "–",
        ipv6Address: String = "–",
        sendBitsPerSec: Double = 0,
        receiveBitsPerSec: Double = 0,
        totalSentBytes: UInt64 = 0,
        totalReceivedBytes: UInt64 = 0
    ) {
        self.interfaceName = interfaceName
        self.connectionType = connectionType
        self.ipv4Address = ipv4Address
        self.ipv6Address = ipv6Address
        self.sendBitsPerSec = sendBitsPerSec
        self.receiveBitsPerSec = receiveBitsPerSec
        self.totalSentBytes = totalSentBytes
        self.totalReceivedBytes = totalReceivedBytes
    }

    public var utilizationPercent: Double {
        let linkSpeedBits = 1_000_000_000.0
        return min(100, max(0, ((sendBitsPerSec + receiveBitsPerSec) / linkSpeedBits) * 100.0))
    }
}

public struct GPUMetrics: Sendable, Equatable {
    public let deviceName: String
    public let utilizationPercent: Double
    public let recommendedMaxWorkingSetBytes: UInt64
    public let allocatedBytes: UInt64
    public let metalFamilyDescription: String

    public init(
        deviceName: String = "Apple GPU",
        utilizationPercent: Double = 0,
        recommendedMaxWorkingSetBytes: UInt64 = 0,
        allocatedBytes: UInt64 = 0,
        metalFamilyDescription: String = "Metal 3"
    ) {
        self.deviceName = deviceName
        self.utilizationPercent = utilizationPercent
        self.recommendedMaxWorkingSetBytes = recommendedMaxWorkingSetBytes
        self.allocatedBytes = allocatedBytes
        self.metalFamilyDescription = metalFamilyDescription
    }
}

// MARK: - Secondary Pages Domain

public struct AppHistoryItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let publisher: String
    public let cpuTimeSeconds: TimeInterval
    public let networkBytes: UInt64
    public let peakMemoryBytes: UInt64

    public init(id: String, name: String, publisher: String, cpuTimeSeconds: TimeInterval, networkBytes: UInt64, peakMemoryBytes: UInt64) {
        self.id = id
        self.name = name
        self.publisher = publisher
        self.cpuTimeSeconds = cpuTimeSeconds
        self.networkBytes = networkBytes
        self.peakMemoryBytes = peakMemoryBytes
    }
}

public enum StartupImpact: String, Sendable, Codable {
    case high = "Hoch"
    case medium = "Mittel"
    case low = "Niedrig"
    case none = "Keine Auswirkung"

    public func title(in language: AppLanguage) -> String {
        switch self {
        case .high: return language.text("Hoch", "High")
        case .medium: return language.text("Mittel", "Medium")
        case .low: return language.text("Niedrig", "Low")
        case .none: return language.text("Keine Auswirkung", "None")
        }
    }
}

public struct StartupAppItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let publisher: String
    public var isEnabled: Bool
    public let impact: StartupImpact
    public let plistPath: String

    public init(id: String, name: String, publisher: String, isEnabled: Bool, impact: StartupImpact, plistPath: String) {
        self.id = id
        self.name = name
        self.publisher = publisher
        self.isEnabled = isEnabled
        self.impact = impact
        self.plistPath = plistPath
    }
}

public struct UserSessionSummary: Identifiable, Sendable, Equatable {
    public var id: uid_t { uid }
    public let uid: uid_t
    public let username: String
    public let fullName: String
    public let statusDE: String
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let processCount: Int
    public let processes: [ProcessRow]

    public init(uid: uid_t, username: String, fullName: String, statusDE: String = "Aktiv", cpuPercent: Double, memoryBytes: UInt64, processCount: Int, processes: [ProcessRow]) {
        self.uid = uid
        self.username = username
        self.fullName = fullName
        self.statusDE = statusDE
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.processCount = processCount
        self.processes = processes
    }

    public func status(in language: AppLanguage) -> String {
        guard language == .english else { return statusDE }
        switch statusDE {
        case "Aktiv": return "Active"
        case "Systemdienst": return "System service"
        default: return statusDE
        }
    }
}

public struct ServiceItem: Identifiable, Sendable, Equatable {
    public var id: String { label }
    public let label: String
    public let pid: Int32?
    public let descriptionDE: String
    public let isRunning: Bool
    public let domain: String

    public init(label: String, pid: Int32?, descriptionDE: String, isRunning: Bool, domain: String) {
        self.label = label
        self.pid = pid
        self.descriptionDE = descriptionDE
        self.isRunning = isRunning
        self.domain = domain
    }
}

public struct SystemSnapshot: Sendable, Equatable {
    public let timestamp: Date
    public let processes: [ProcessRow]
    public let cpu: CPUMetrics
    public let memory: MemoryMetrics
    public let disk: DiskMetrics
    public let network: NetworkMetrics
    public let gpu: GPUMetrics
    public let startupItems: [StartupAppItem]
    public let services: [ServiceItem]

    public init(
        timestamp: Date = Date(),
        processes: [ProcessRow] = [],
        cpu: CPUMetrics = CPUMetrics(),
        memory: MemoryMetrics = MemoryMetrics(),
        disk: DiskMetrics = DiskMetrics(),
        network: NetworkMetrics = NetworkMetrics(),
        gpu: GPUMetrics = GPUMetrics(),
        startupItems: [StartupAppItem] = [],
        services: [ServiceItem] = []
    ) {
        self.timestamp = timestamp
        self.processes = processes
        self.cpu = cpu
        self.memory = memory
        self.disk = disk
        self.network = network
        self.gpu = gpu
        self.startupItems = startupItems
        self.services = services
    }
}

// MARK: - Protocols

public protocol SystemMetricsProviding: Sendable {
    func collectSnapshot() async -> SystemSnapshot
}

public protocol ProcessControlling: Sendable {
    func terminateProcess(pid: Int32, force: Bool) async throws
    func setEfficiencyMode(pid: Int32, enabled: Bool) async throws
    func launchNewTask(target: String) async throws
}

// MARK: - Security Error Domain

public enum TaskSecurityError: Error, LocalizedError, Sendable, Equatable {
    case emptyTarget
    case unsafeCharactersDetected
    case pathTraversalDetected
    case disallowedShellExecutable
    case targetNotFound
    case protectedSystemProcess(pid: Int32)
    case unauthorizedProcessOwner(pid: Int32)
    case encryptionFailed
    case authenticationTagMismatch

    public var errorDescription: String? {
        localizedMessage(in: .german)
    }

    public func localizedMessage(in language: AppLanguage) -> String {
        switch self {
        case .emptyTarget:
            return language.text(
                "Bitte geben Sie den Namen oder Pfad einer App ein.",
                "Please enter the name or path of an app."
            )
        case .unsafeCharactersDetected:
            return language.text(
                "Der angegebene Pfad enthält nicht erlaubte Sonderzeichen.",
                "The specified path contains disallowed special characters."
            )
        case .pathTraversalDetected:
            return language.text(
                "Relative Pfadnavigation ('..') ist aus Sicherheitsgründen nicht zulässig.",
                "Relative path traversal ('..') is disallowed for security reasons."
            )
        case .disallowedShellExecutable:
            return language.text(
                "Direkte Shell-Interpreter dürfen über diesen Dialog nicht gestartet werden.",
                "Direct shell interpreters cannot be launched from this dialog."
            )
        case .targetNotFound:
            return language.text(
                "Die angegebene Anwendung oder Datei wurde nicht gefunden.",
                "The specified application or file could not be found."
            )
        case .protectedSystemProcess(let pid):
            return language.text(
                "Systemprozess (PID \(pid)) ist geschützt und kann nicht geändert werden.",
                "System process (PID \(pid)) is protected and cannot be modified."
            )
        case .unauthorizedProcessOwner(let pid):
            return language.text(
                "Keine Berechtigung für Prozess (PID \(pid)) eines anderen Systembenutzers.",
                "Insufficient permissions to modify process (PID \(pid)) owned by another user."
            )
        case .encryptionFailed:
            return language.text(
                "Verschlüsselung der Diagnosedaten fehlgeschlagen.",
                "Failed to encrypt diagnostic data."
            )
        case .authenticationTagMismatch:
            return language.text(
                "Integritätsprüfung der verschlüsselten Daten fehlgeschlagen.",
                "Integrity verification of the encrypted data failed."
            )
        }
    }
}

// MARK: - Ring Buffer & Heatmap

public struct MetricRingBuffer: Sendable, Equatable {
    public private(set) var samples: [Double]
    public let capacity: Int

    public init(capacity: Int = 60, initialValue: Double = 0.0) {
        let safeCapacity = max(1, capacity)
        self.capacity = safeCapacity
        self.samples = Array(repeating: initialValue, count: safeCapacity)
    }

    public mutating func append(_ value: Double) {
        let sanitized = value.isFinite ? value : 0.0
        if samples.count >= capacity {
            samples.removeFirst(samples.count - capacity + 1)
        }
        samples.append(sanitized)
    }
}

public enum ResourceHeatmap {
    public static func intensity(forPercent percent: Double) -> Double {
        guard percent.isFinite else { return 0.0 }
        return min(1.0, max(0.0, percent / 100.0))
    }

    public static func memoryIntensity(bytes: UInt64, totalMemoryBytes: UInt64) -> Double {
        guard totalMemoryBytes > 0 else { return 0.0 }
        let ratio = Double(bytes) / Double(totalMemoryBytes)
        return min(1.0, max(0.0, ratio))
    }
}

// MARK: - Bilingual Windows 11 / macOS Formatter (de_DE & en_US)

public typealias MetricFormatter = GermanMetricFormatter

public enum GermanMetricFormatter {
    private static func formatDecimal(
        _ value: Double,
        minFraction: Int,
        maxFraction: Int,
        grouping: Bool = true,
        language: AppLanguage = .german
    ) -> String {
        let safe = value.isFinite ? value : 0.0
        let style = FloatingPointFormatStyle<Double>(locale: language.locale)
            .precision(.fractionLength(minFraction...maxFraction))
            .grouping(grouping ? .automatic : .never)
        return safe.formatted(style)
    }

    public static func percent(_ value: Double, fractionDigits: Int = 0, language: AppLanguage = .german) -> String {
        let digits = max(0, fractionDigits)
        return "\(formatDecimal(value, minFraction: digits, maxFraction: digits, grouping: false, language: language))%"
    }

    public static func adaptiveCPUPercent(_ value: Double, language: AppLanguage = .german) -> String {
        if value <= 0.04 {
            return "0%"
        } else if value < 10.0 && abs(value.rounded() - value) >= 0.05 {
            return percent(value, fractionDigits: 1, language: language)
        } else {
            return percent(value.rounded(), fractionDigits: 0, language: language)
        }
    }

    public static func memoryMB(_ bytes: UInt64, language: AppLanguage = .german) -> String {
        let mib = Double(bytes) / 1_048_576.0
        return "\(formatDecimal(mib, minFraction: 1, maxFraction: 1, grouping: true, language: language)) MB"
    }

    public static func memoryGB(_ bytes: UInt64, fractionDigits: Int = 1, language: AppLanguage = .german) -> String {
        let gib = Double(bytes) / 1_073_741_824.0
        return "\(formatDecimal(gib, minFraction: fractionDigits, maxFraction: fractionDigits, grouping: true, language: language)) GB"
    }

    public static func memorySummaryGB(usedBytes: UInt64, totalBytes: UInt64, language: AppLanguage = .german) -> String {
        let usedGiB = Double(usedBytes) / 1_073_741_824.0
        let totalGiB = Double(max(1, totalBytes)) / 1_073_741_824.0
        let pct = totalBytes > 0 ? Int(((Double(usedBytes) / Double(totalBytes)) * 100.0).rounded()) : 0
        let usedStr = formatDecimal(usedGiB, minFraction: 1, maxFraction: 1, grouping: true, language: language)
        let totalStr = formatDecimal(totalGiB, minFraction: 1, maxFraction: 1, grouping: true, language: language)
        return "\(usedStr)/\(totalStr) GB (\(pct)%)"
    }

    public static func diskThroughput(_ bytesPerSec: Double, language: AppLanguage = .german) -> String {
        if bytesPerSec < 51_200 { // < ~0.05 MiB/s displays as 0 MB/s like Windows 11 Task-Manager
            return "0 MB/s"
        }
        let mibPerSec = bytesPerSec / 1_048_576.0
        return "\(formatDecimal(mibPerSec, minFraction: 1, maxFraction: 1, grouping: true, language: language)) MB/s"
    }

    public static func networkThroughput(_ bitsPerSec: Double, language: AppLanguage = .german) -> String {
        let unit = language.text("MBit/s", "Mbps")
        if bitsPerSec < 50_000 { // < 0.05 Mbit/s displays as 0 MBit/s / 0 Mbps in Prozesse table
            return "0 \(unit)"
        }
        let mbit = bitsPerSec / 1_000_000.0
        return "\(formatDecimal(mbit, minFraction: 1, maxFraction: 1, grouping: true, language: language)) \(unit)"
    }

    public static func networkKiloRate(_ kbit: Int, language: AppLanguage = .german) -> String {
        let unit = language.text("KBit/s", "Kbps")
        return "\(kbit) \(unit)"
    }

    public static func compactMenuBarNetworkRate(_ bitsPerSec: Double, language: AppLanguage = .german) -> String {
        let safe = max(0, bitsPerSec.isFinite ? bitsPerSec : 0)
        if safe >= 950_000 {
            let mbit = safe / 1_000_000.0
            let unit = language.text("MBit/s", "Mbps")
            return "\(formatDecimal(mbit, minFraction: 1, maxFraction: 1, grouping: false, language: language)) \(unit)"
        }
        let kbit = Int((safe / 1_000.0).rounded())
        return networkKiloRate(kbit, language: language)
    }

    public static func networkSidebarSummary(sendBitsPerSec: Double, receiveBitsPerSec: Double, language: AppLanguage = .german) -> String {
        let sendKbit = sendBitsPerSec / 1_000.0
        let recvKbit = receiveBitsPerSec / 1_000.0
        let sendPrefix = language.text("Ges.:", "S:")
        let recvPrefix = language.text("Empf.:", "R:")
        if max(sendKbit, recvKbit) >= 1_000.0 {
            let sStr = formatDecimal(sendKbit / 1_000.0, minFraction: 1, maxFraction: 1, language: language)
            let rStr = formatDecimal(recvKbit / 1_000.0, minFraction: 1, maxFraction: 1, language: language)
            let unit = language.text("MBit/s", "Mbps")
            return "\(sendPrefix) \(sStr) \(recvPrefix) \(rStr) \(unit)"
        } else {
            let sStr = sendKbit < 0.5 ? "0" : formatDecimal(sendKbit, minFraction: 1, maxFraction: 1, language: language)
            let rStr = recvKbit < 0.5 ? "0" : formatDecimal(recvKbit, minFraction: 1, maxFraction: 1, language: language)
            let unit = language.text("KBit/s", "Kbps")
            return "\(sendPrefix) \(sStr) \(recvPrefix) \(rStr) \(unit)"
        }
    }

    public static func frequencyGHz(_ ghz: Double, language: AppLanguage = .german) -> String {
        return "\(formatDecimal(ghz, minFraction: 2, maxFraction: 2, grouping: false, language: language)) GHz"
    }

    public static func uptime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        let hh = String(format: "%02d", hours)
        let mm = String(format: "%02d", minutes)
        let ss = String(format: "%02d", secs)
        return "\(days):\(hh):\(mm):\(ss)"
    }

    public static func durationHMS(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }

    public static func cacheSize(_ bytes: UInt64, language: AppLanguage = .german) -> String {
        guard bytes > 0 else { return language.text("Nicht zutreffend", "N/A") }
        if bytes >= 1_048_576 {
            let mb = Double(bytes) / 1_048_576.0
            return "\(formatDecimal(mb, minFraction: 1, maxFraction: 1, grouping: true, language: language)) MB"
        } else {
            let kb = Int((Double(bytes) / 1024.0).rounded())
            return "\(kb) KB"
        }
    }
}

// MARK: - Main Workspace ViewModel

@MainActor
@Observable
public final class TaskManagerViewModel {
    public static let languageDefaultsKey = "TaskManager.appLanguage"
    public static let menuBarDisplayModeDefaultsKey = "TaskManager.menuBarDisplayMode"
    public static let menuBarInsertedDefaultsKey = "TaskManager.isMenuBarInserted"

    public var selectedSection: SidebarSection = .processes
    public var selectedPerformanceResource: PerformanceResource = .cpu
    public var cpuGraphMode: CPUGraphMode = .overall
    public var appearancePreference: AppAppearancePreference = .system
    public var language: AppLanguage = .german {
        didSet {
            userDefaults?.set(language.rawValue, forKey: Self.languageDefaultsKey)
        }
    }
    public var isMenuBarInserted: Bool = true {
        didSet {
            userDefaults?.set(isMenuBarInserted, forKey: Self.menuBarInsertedDefaultsKey)
        }
    }
    public var menuBarDisplayMode: MenuBarDisplayMode = .cpuAndMemory {
        didSet {
            userDefaults?.set(menuBarDisplayMode.rawValue, forKey: Self.menuBarDisplayModeDefaultsKey)
        }
    }
    public var isSidebarExpanded: Bool = false
    public var searchQuery: String = ""
    public var sortColumn: ProcessSortColumn = .name
    public var sortAscending: Bool = true
    public var selectedPID: Int32?
    public var expandedGroupPIDs: Set<Int32> = []
    public var updateSpeed: UpdateSpeed = .normal {
        didSet {
            if isLiveMonitoringActive {
                rescheduleLiveMonitoringLoop()
            }
        }
    }
    public var isNewTaskSheetPresented: Bool = false

    public private(set) var latestSnapshot: SystemSnapshot = SystemSnapshot()
    public private(set) var cpuHistory = MetricRingBuffer(capacity: 60)
    public private(set) var perCoreCPUHistory: [MetricRingBuffer] = []
    public private(set) var memoryHistory = MetricRingBuffer(capacity: 60)
    public private(set) var diskHistory = MetricRingBuffer(capacity: 60)
    public private(set) var networkSendHistory = MetricRingBuffer(capacity: 60)
    public private(set) var networkReceiveHistory = MetricRingBuffer(capacity: 60)
    public private(set) var gpuHistory = MetricRingBuffer(capacity: 60)
    public private(set) var appHistory: [AppHistoryItem] = []
    public var lastErrorMessage: String?

    private var cumulativeAppHistory: [String: AppHistoryItem] = [:]
    private var localEfficiencyOverrides: Set<Int32> = []
    public private(set) var isLiveMonitoringActive: Bool = false
    private var liveMonitoringTask: Task<Void, Never>?

    private let metricsProvider: any SystemMetricsProviding
    private let processController: any ProcessControlling
    private let userDefaults: UserDefaults?

    public init(
        metricsProvider: any SystemMetricsProviding,
        processController: any ProcessControlling,
        userDefaults: UserDefaults? = nil
    ) {
        self.metricsProvider = metricsProvider
        self.processController = processController
        self.userDefaults = userDefaults
        if let rawLanguage = userDefaults?.string(forKey: Self.languageDefaultsKey),
           let storedLanguage = AppLanguage(rawValue: rawLanguage) {
            self.language = storedLanguage
        }
        if let rawMode = userDefaults?.string(forKey: Self.menuBarDisplayModeDefaultsKey),
           let storedMode = MenuBarDisplayMode(rawValue: rawMode) {
            self.menuBarDisplayMode = storedMode
        }
        if let defaults = userDefaults,
           defaults.object(forKey: Self.menuBarInsertedDefaultsKey) != nil {
            self.isMenuBarInserted = defaults.bool(forKey: Self.menuBarInsertedDefaultsKey)
        }
    }

    public func startLiveMonitoring() {
        guard !isLiveMonitoringActive else { return }
        isLiveMonitoringActive = true
        rescheduleLiveMonitoringLoop()
    }

    public func stopLiveMonitoring() {
        isLiveMonitoringActive = false
        liveMonitoringTask?.cancel()
        liveMonitoringTask = nil
    }

    private func rescheduleLiveMonitoringLoop() {
        liveMonitoringTask?.cancel()
        let speed = updateSpeed
        liveMonitoringTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.refreshOnce()
            guard let intervalSeconds = speed.intervalSeconds else {
                return
            }
            let sleepNanoseconds = UInt64(max(0.2, intervalSeconds) * 1_000_000_000)
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: sleepNanoseconds)
                    try Task.checkCancellation()
                    await self.refreshOnce()
                } catch {
                    break
                }
            }
        }
    }

    public var menuBarTelemetry: MenuBarTelemetryReadout {
        menuBarTelemetry(for: menuBarDisplayMode)
    }

    public func menuBarTelemetry(for mode: MenuBarDisplayMode) -> MenuBarTelemetryReadout {
        let cpuVal = latestSnapshot.cpu.totalUsagePercent
        let memVal = latestSnapshot.memory.usagePercent
        let cpuFraction = min(1.0, max(0.0, cpuVal / 100.0))
        let memoryFraction = min(1.0, max(0.0, memVal / 100.0))
        let cpuPct = GermanMetricFormatter.percent(cpuVal.rounded(), fractionDigits: 0, language: language)
        let memPct = GermanMetricFormatter.percent(memVal.rounded(), fractionDigits: 0, language: language)
        let downRate = "↓ \(GermanMetricFormatter.compactMenuBarNetworkRate(latestSnapshot.network.receiveBitsPerSec, language: language))"
        let upRate = "↑ \(GermanMetricFormatter.compactMenuBarNetworkRate(latestSnapshot.network.sendBitsPerSec, language: language))"

        let baseSummary = language.text(
            "Task-Manager: CPU \(cpuPct), Arbeitsspeicher \(memPct)",
            "Task Manager: CPU \(cpuPct), Memory \(memPct)"
        )

        switch mode {
        case .cpuAndMemory:
            return MenuBarTelemetryReadout(
                mode: .cpuAndMemory,
                showMetrics: true,
                cpuFraction: cpuFraction,
                memoryFraction: memoryFraction,
                primaryLine: "CPU \(cpuPct)",
                secondaryLine: "RAM \(memPct)",
                networkDownLine: nil,
                networkUpLine: nil,
                accessibilitySummary: baseSummary
            )
        case .cpuMemoryAndNetwork:
            return MenuBarTelemetryReadout(
                mode: .cpuMemoryAndNetwork,
                showMetrics: true,
                cpuFraction: cpuFraction,
                memoryFraction: memoryFraction,
                primaryLine: "CPU \(cpuPct)",
                secondaryLine: "RAM \(memPct)",
                networkDownLine: downRate,
                networkUpLine: upRate,
                accessibilitySummary: "\(baseSummary), \(downRate), \(upRate)"
            )
        case .cpuOnly:
            return MenuBarTelemetryReadout(
                mode: .cpuOnly,
                showMetrics: true,
                cpuFraction: cpuFraction,
                memoryFraction: memoryFraction,
                primaryLine: cpuPct,
                secondaryLine: nil,
                networkDownLine: nil,
                networkUpLine: nil,
                accessibilitySummary: baseSummary
            )
        case .iconOnly:
            return MenuBarTelemetryReadout(
                mode: .iconOnly,
                showMetrics: false,
                cpuFraction: cpuFraction,
                memoryFraction: memoryFraction,
                primaryLine: nil,
                secondaryLine: nil,
                networkDownLine: nil,
                networkUpLine: nil,
                accessibilitySummary: baseSummary
            )
        }
    }

    public func topCPUProcesses(limit: Int = 3) -> [ProcessRow] {
        guard limit > 0 else { return [] }
        let sorted = latestSnapshot.processes.sorted { lhs, rhs in
            if lhs.cpuPercent != rhs.cpuPercent {
                return lhs.cpuPercent > rhs.cpuPercent
            }
            if lhs.memoryBytes != rhs.memoryBytes {
                return lhs.memoryBytes > rhs.memoryBytes
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        return Array(sorted.prefix(limit))
    }

    public func tr(_ german: String, _ english: String) -> String {
        language.text(german, english)
    }

    public func localizedErrorMessage(for error: any Error) -> String {
        if let secError = error as? TaskSecurityError {
            return secError.localizedMessage(in: language)
        }
        if let vaultError = error as? KeychainVaultError {
            return vaultError.localizedMessage(in: language)
        }
        return error.localizedDescription
    }

    public func refreshOnce() async {
        var snapshot = await metricsProvider.collectSnapshot()

        if !localEfficiencyOverrides.isEmpty {
            let updatedProcesses = snapshot.processes.map { row -> ProcessRow in
                var copy = row
                if localEfficiencyOverrides.contains(copy.pid) {
                    copy.status = .efficiencyMode
                }
                copy.children = copy.children.map { child in
                    var childCopy = child
                    if localEfficiencyOverrides.contains(childCopy.pid) {
                        childCopy.status = .efficiencyMode
                    }
                    return childCopy
                }
                return copy
            }
            snapshot = SystemSnapshot(
                timestamp: snapshot.timestamp,
                processes: updatedProcesses,
                cpu: snapshot.cpu,
                memory: snapshot.memory,
                disk: snapshot.disk,
                network: snapshot.network,
                gpu: snapshot.gpu,
                startupItems: snapshot.startupItems,
                services: snapshot.services
            )
        }

        latestSnapshot = snapshot

        cpuHistory.append(snapshot.cpu.totalUsagePercent)

        let coreValues = snapshot.cpu.perCoreUsagePercent
        if perCoreCPUHistory.count != coreValues.count {
            perCoreCPUHistory = coreValues.map { value in
                var buf = MetricRingBuffer(capacity: 60, initialValue: 0.0)
                buf.append(value)
                return buf
            }
        } else {
            for idx in coreValues.indices {
                perCoreCPUHistory[idx].append(coreValues[idx])
            }
        }

        memoryHistory.append(snapshot.memory.usagePercent)
        diskHistory.append(snapshot.disk.activePercent)
        networkSendHistory.append(snapshot.network.sendBitsPerSec / 1_000.0) // KBit/s
        networkReceiveHistory.append(snapshot.network.receiveBitsPerSec / 1_000.0) // KBit/s
        gpuHistory.append(snapshot.gpu.utilizationPercent)

        updateCumulativeAppHistory(from: snapshot.processes)
    }

    private func updateCumulativeAppHistory(from processes: [ProcessRow]) {
        for process in processes where process.category == .app {
            let key = process.bundleIdentifier ?? process.name
            let existing = cumulativeAppHistory[key]
            let combinedCPUTime = process.cpuTimeSeconds + process.children.reduce(0.0) { $0 + $1.cpuTimeSeconds }
            let approxNetBytes = UInt64(max(0, (process.networkBitsPerSec + process.children.reduce(0.0) { $0 + $1.networkBitsPerSec }) / 8.0))
            let combinedMem = process.memoryBytes + process.children.reduce(UInt64(0)) { $0 + $1.memoryBytes }

            cumulativeAppHistory[key] = AppHistoryItem(
                id: key,
                name: process.name,
                publisher: process.publisher,
                cpuTimeSeconds: max(existing?.cpuTimeSeconds ?? 0, combinedCPUTime),
                networkBytes: (existing?.networkBytes ?? 0) + approxNetBytes,
                peakMemoryBytes: max(existing?.peakMemoryBytes ?? 0, combinedMem)
            )
        }
        appHistory = cumulativeAppHistory.values.sorted { $0.cpuTimeSeconds > $1.cpuTimeSeconds }
    }

    public var appProcesses: [ProcessRow] {
        let filtered = latestSnapshot.processes.filter { $0.category == .app && matchesSearch($0, includeChildren: true) }
        return sortRows(filtered)
    }

    public var backgroundProcesses: [ProcessRow] {
        let filtered = latestSnapshot.processes.filter { $0.category != .app && matchesSearch($0, includeChildren: true) }
        return sortRows(filtered)
    }

    public var allFlatDetailsProcesses: [ProcessRow] {
        var flat: [ProcessRow] = []
        for parent in latestSnapshot.processes {
            var cleanParent = parent
            let children = parent.children
            cleanParent.children = []
            if matchesSearch(cleanParent, includeChildren: false) {
                flat.append(cleanParent)
            }
            for child in children where matchesSearch(child, includeChildren: false) {
                flat.append(child)
            }
        }
        return sortRows(flat)
    }

    public var filteredServices: [ServiceItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return latestSnapshot.services }
        return latestSnapshot.services.filter { service in
            service.label.localizedStandardContains(trimmed)
                || service.descriptionDE.localizedStandardContains(trimmed)
                || (service.pid.map { String($0).contains(trimmed) } ?? false)
        }
    }

    public var filteredStartupItems: [StartupAppItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return latestSnapshot.startupItems }
        return latestSnapshot.startupItems.filter { item in
            item.name.localizedStandardContains(trimmed)
                || item.publisher.localizedStandardContains(trimmed)
                || item.id.localizedStandardContains(trimmed)
        }
    }

    public var userSessions: [UserSessionSummary] {
        var flat: [ProcessRow] = []
        for row in latestSnapshot.processes {
            var parentOnly = row
            let children = row.children
            parentOnly.children = []
            flat.append(parentOnly)
            flat.append(contentsOf: children)
        }
        let grouped = Dictionary(grouping: flat, by: \.uid)
        return grouped.map { uid, procs in
            let username = procs.first?.user ?? "uid-\(uid)"
            let fullName = uid == getuid() ? NSFullUserName() : username
            let totalCPU = procs.reduce(0.0) { $0 + $1.cpuPercent }
            let totalMem = procs.reduce(UInt64(0)) { $0 + $1.memoryBytes }
            return UserSessionSummary(
                uid: uid,
                username: username,
                fullName: fullName.isEmpty ? username : fullName,
                statusDE: uid == getuid() ? "Aktiv" : "Systemdienst",
                cpuPercent: totalCPU,
                memoryBytes: totalMem,
                processCount: procs.count,
                processes: sortRows(procs)
            )
        }
        .sorted { lhs, rhs in
            if lhs.uid == getuid() { return true }
            if rhs.uid == getuid() { return false }
            return lhs.memoryBytes > rhs.memoryBytes
        }
    }

    public var selectedProcess: ProcessRow? {
        guard let pid = selectedPID else { return nil }
        for row in latestSnapshot.processes {
            if row.pid == pid { return row }
            if let child = row.children.first(where: { $0.pid == pid }) {
                return child
            }
        }
        return nil
    }

    public func toggleGroupExpansion(pid: Int32) {
        if expandedGroupPIDs.contains(pid) {
            expandedGroupPIDs.remove(pid)
        } else {
            expandedGroupPIDs.insert(pid)
        }
    }

    public func toggleSort(column: ProcessSortColumn) {
        if sortColumn == column {
            sortAscending.toggle()
        } else {
            sortColumn = column
            switch column {
            case .name, .status:
                sortAscending = true
            case .cpu, .memory, .disk, .network:
                sortAscending = false
            }
        }
    }

    public func endSelectedTask(force: Bool = false) async {
        guard let pid = selectedPID else { return }
        lastErrorMessage = nil
        do {
            try await processController.terminateProcess(pid: pid, force: force)
            localEfficiencyOverrides.remove(pid)
        } catch {
            lastErrorMessage = localizedErrorMessage(for: error)
        }
    }

    public func toggleEfficiencyModeForSelectedTask() async {
        guard let process = selectedProcess else { return }
        lastErrorMessage = nil
        let targetEnabled = process.status != .efficiencyMode
        do {
            try await processController.setEfficiencyMode(pid: process.pid, enabled: targetEnabled)
            if targetEnabled {
                localEfficiencyOverrides.insert(process.pid)
            } else {
                localEfficiencyOverrides.remove(process.pid)
            }
            applyImmediateStatusChange(pid: process.pid, status: targetEnabled ? .efficiencyMode : .running)
        } catch {
            lastErrorMessage = localizedErrorMessage(for: error)
        }
    }

    public func runNewTask(input: String) async {
        lastErrorMessage = nil
        do {
            try await processController.launchNewTask(target: input)
        } catch {
            lastErrorMessage = localizedErrorMessage(for: error)
        }
    }

    private func applyImmediateStatusChange(pid: Int32, status: ProcessStatus) {
        let updated = latestSnapshot.processes.map { row -> ProcessRow in
            var copy = row
            if copy.pid == pid {
                copy.status = status
            }
            copy.children = copy.children.map { child in
                var c = child
                if c.pid == pid { c.status = status }
                return c
            }
            return copy
        }
        latestSnapshot = SystemSnapshot(
            timestamp: latestSnapshot.timestamp,
            processes: updated,
            cpu: latestSnapshot.cpu,
            memory: latestSnapshot.memory,
            disk: latestSnapshot.disk,
            network: latestSnapshot.network,
            gpu: latestSnapshot.gpu,
            startupItems: latestSnapshot.startupItems,
            services: latestSnapshot.services
        )
    }

    private func matchesSearch(_ row: ProcessRow, includeChildren: Bool) -> Bool {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }

        let directMatch = row.name.localizedStandardContains(query)
            || row.publisher.localizedStandardContains(query)
            || String(row.pid).contains(query)
            || (row.bundleIdentifier?.localizedStandardContains(query) ?? false)

        if directMatch { return true }
        if includeChildren {
            return row.children.contains { matchesSearch($0, includeChildren: false) }
        }
        return false
    }

    private func sortRows(_ rows: [ProcessRow]) -> [ProcessRow] {
        rows.sorted { lhs, rhs in
            let orderedAscending: Bool
            switch sortColumn {
            case .name:
                let cmp = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                if cmp == .orderedSame {
                    orderedAscending = lhs.pid < rhs.pid
                } else {
                    orderedAscending = (cmp == .orderedAscending)
                }
            case .status:
                if lhs.status.sortRank == rhs.status.sortRank {
                    orderedAscending = lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                } else {
                    orderedAscending = lhs.status.sortRank < rhs.status.sortRank
                }
            case .cpu:
                if lhs.cpuPercent == rhs.cpuPercent {
                    orderedAscending = lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                } else {
                    orderedAscending = lhs.cpuPercent < rhs.cpuPercent
                }
            case .memory:
                if lhs.memoryBytes == rhs.memoryBytes {
                    orderedAscending = lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                } else {
                    orderedAscending = lhs.memoryBytes < rhs.memoryBytes
                }
            case .disk:
                if lhs.diskBytesPerSec == rhs.diskBytesPerSec {
                    orderedAscending = lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                } else {
                    orderedAscending = lhs.diskBytesPerSec < rhs.diskBytesPerSec
                }
            case .network:
                if lhs.networkBitsPerSec == rhs.networkBitsPerSec {
                    orderedAscending = lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                } else {
                    orderedAscending = lhs.networkBitsPerSec < rhs.networkBitsPerSec
                }
            }
            return sortAscending ? orderedAscending : !orderedAscending
        }
    }
}
