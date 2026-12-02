import AppKit
import SwiftUI
import TaskManagerCore

// MARK: - Native Process Icon Cache

@MainActor
final class AppIconCache {
    static let shared = AppIconCache()

    private var iconByKey: [String: NSImage] = [:]
    private let maxEntries = 512

    private init() {}

    func icon(for process: ProcessRow) -> NSImage? {
        let key = cacheKey(for: process)
        if let cached = iconByKey[key] {
            return cached
        }

        if iconByKey.count >= maxEntries {
            iconByKey.removeAll(keepingCapacity: true)
        }

        if let runningApp = NSRunningApplication(processIdentifier: process.pid),
           let appIcon = runningApp.icon {
            iconByKey[key] = appIcon
            return appIcon
        }

        if !process.executablePath.isEmpty {
            let resolvedPath = Self.enclosingAppBundlePath(for: process.executablePath) ?? process.executablePath
            if FileManager.default.fileExists(atPath: resolvedPath) {
                let fileIcon = NSWorkspace.shared.icon(forFile: resolvedPath)
                iconByKey[key] = fileIcon
                return fileIcon
            }
        }

        if let bundleID = process.bundleIdentifier,
           let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let bundleIcon = NSWorkspace.shared.icon(forFile: appURL.path)
            iconByKey[key] = bundleIcon
            return bundleIcon
        }

        return nil
    }

    private func cacheKey(for process: ProcessRow) -> String {
        if let bundleID = process.bundleIdentifier, !bundleID.isEmpty {
            return "bundle:\(bundleID)"
        }
        if !process.executablePath.isEmpty {
            return "path:\(process.executablePath)"
        }
        return "pid:\(process.pid):\(process.name)"
    }

    private static func enclosingAppBundlePath(for executablePath: String) -> String? {
        guard let range = executablePath.range(of: ".app/", options: .caseInsensitive) else {
            return nil
        }
        let endIndex = executablePath.index(range.upperBound, offsetBy: -1)
        return String(executablePath[..<endIndex])
    }
}

@MainActor
struct ProcessIconView: View {
    let process: ProcessRow
    var size: CGFloat = 16

    var body: some View {
        Group {
            if let nsImage = AppIconCache.shared.icon(for: process) {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
            } else {
                Image(systemName: process.category == .app ? "app.dashed" : "gearshape.2")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(process.category == .app ? Color.accentColor : Color.secondary)
                    .padding(1)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Preview Fixtures & Lightweight Mock Providers

struct PreviewMetricsProvider: SystemMetricsProviding, Sendable {
    let snapshot: SystemSnapshot

    func collectSnapshot() async -> SystemSnapshot {
        snapshot
    }
}

struct PreviewProcessController: ProcessControlling, Sendable {
    func terminateProcess(pid: Int32, force: Bool) async throws {}
    func setEfficiencyMode(pid: Int32, enabled: Bool) async throws {}
    func launchNewTask(target: String) async throws {}
}

@MainActor
enum PreviewWorkspaceFactory {
    static func makePopulatedViewModel(
        section: SidebarSection = .processes,
        resource: PerformanceResource = .cpu,
        cpuMode: CPUGraphMode = .overall
    ) -> TaskManagerViewModel {
        let snapshot = sampleSnapshot()
        let vm = TaskManagerViewModel(
            metricsProvider: PreviewMetricsProvider(snapshot: snapshot),
            processController: PreviewProcessController()
        )
        vm.selectedSection = section
        vm.selectedPerformanceResource = resource
        vm.cpuGraphMode = cpuMode

        // Seed realistic 60-second history curves
        let waveSamples: [Double] = (0..<60).map { idx in
            let t = Double(idx) / 6.0
            let base = 14.0 + 8.0 * sin(t) + 4.0 * cos(t * 2.1)
            let spike = (idx == 18) ? 38.0 : ((idx == 36) ? 14.0 : 0.0)
            return min(100.0, max(3.0, base + spike))
        }

        for value in waveSamples {
            let variedSnapshot = SystemSnapshot(
                timestamp: snapshot.timestamp,
                processes: snapshot.processes,
                cpu: CPUMetrics(
                    brandString: snapshot.cpu.brandString,
                    totalUsagePercent: value,
                    systemPercent: value * 0.35,
                    userPercent: value * 0.65,
                    perCoreUsagePercent: (0..<8).map { core in
                        min(100.0, max(2.0, value * (0.55 + Double(core % 4) * 0.25)))
                    },
                    currentFrequencyGHz: snapshot.cpu.currentFrequencyGHz,
                    baseFrequencyGHz: snapshot.cpu.baseFrequencyGHz,
                    sockets: snapshot.cpu.sockets,
                    physicalCores: snapshot.cpu.physicalCores,
                    logicalCores: snapshot.cpu.logicalCores,
                    virtualizationEnabled: snapshot.cpu.virtualizationEnabled,
                    l1CacheBytes: snapshot.cpu.l1CacheBytes,
                    l2CacheBytes: snapshot.cpu.l2CacheBytes,
                    l3CacheBytes: snapshot.cpu.l3CacheBytes,
                    processCount: snapshot.cpu.processCount,
                    threadCount: snapshot.cpu.threadCount,
                    handleOrPortCount: snapshot.cpu.handleOrPortCount,
                    uptimeSeconds: snapshot.cpu.uptimeSeconds
                ),
                memory: snapshot.memory,
                disk: DiskMetrics(
                    volumeName: snapshot.disk.volumeName,
                    mediaType: snapshot.disk.mediaType,
                    activePercent: max(1.0, min(65.0, value * 0.7)),
                    readBytesPerSec: snapshot.disk.readBytesPerSec,
                    writeBytesPerSec: snapshot.disk.writeBytesPerSec,
                    capacityBytes: snapshot.disk.capacityBytes,
                    freeBytes: snapshot.disk.freeBytes
                ),
                network: NetworkMetrics(
                    interfaceName: snapshot.network.interfaceName,
                    connectionType: snapshot.network.connectionType,
                    ipv4Address: snapshot.network.ipv4Address,
                    ipv6Address: snapshot.network.ipv6Address,
                    sendBitsPerSec: value * 18_000,
                    receiveBitsPerSec: value * 64_000,
                    totalSentBytes: snapshot.network.totalSentBytes,
                    totalReceivedBytes: snapshot.network.totalReceivedBytes
                ),
                gpu: GPUMetrics(
                    deviceName: snapshot.gpu.deviceName,
                    utilizationPercent: max(2.0, min(80.0, value * 0.55)),
                    recommendedMaxWorkingSetBytes: snapshot.gpu.recommendedMaxWorkingSetBytes,
                    allocatedBytes: snapshot.gpu.allocatedBytes,
                    metalFamilyDescription: snapshot.gpu.metalFamilyDescription
                ),
                startupItems: snapshot.startupItems,
                services: snapshot.services
            )
            let stepVM = PreviewMetricsProvider(snapshot: variedSnapshot)
            _ = stepVM
        }

        // Populate history deterministically without async wait
        Task {
            await vm.refreshOnce()
        }
        return vm
    }

    static func sampleSnapshot() -> SystemSnapshot {
        let firefoxChildren: [ProcessRow] = [
            ProcessRow(
                pid: 1402,
                ppid: 1400,
                name: "Firefox Web Content (1)",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.plugincontainer",
                category: .background,
                status: .efficiencyMode,
                cpuPercent: 1.2,
                memoryBytes: 420 * 1_048_576,
                diskBytesPerSec: 0,
                networkBitsPerSec: 85_000,
                threads: 24,
                portsOrHandles: 190,
                cpuTimeSeconds: 185
            ),
            ProcessRow(
                pid: 1403,
                ppid: 1400,
                name: "Firefox GPU Helper",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.plugincontainer",
                category: .background,
                status: .running,
                cpuPercent: 0.6,
                memoryBytes: 312 * 1_048_576,
                diskBytesPerSec: 0,
                networkBitsPerSec: 0,
                threads: 18,
                portsOrHandles: 142,
                cpuTimeSeconds: 94
            )
        ]

        let processes: [ProcessRow] = [
            ProcessRow(
                pid: 1400,
                ppid: 1,
                name: "Firefox",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.firefox",
                executablePath: "/Applications/Firefox.app/Contents/MacOS/firefox",
                user: "maik",
                category: .app,
                status: .efficiencyMode,
                cpuPercent: 2.4,
                memoryBytes: 1_082_548_224,
                diskBytesPerSec: 0,
                networkBitsPerSec: 120_000,
                threads: 68,
                portsOrHandles: 620,
                cpuTimeSeconds: 642,
                children: firefoxChildren
            ),
            ProcessRow(
                pid: 2150,
                ppid: 1,
                name: "Task-Manager",
                publisher: "Apple Inc.",
                bundleIdentifier: "com.maik.taskmanager",
                executablePath: "/Applications/Utilities/Activity Monitor.app",
                user: "maik",
                category: .app,
                status: .running,
                cpuPercent: 0.8,
                memoryBytes: 60_083_404,
                diskBytesPerSec: 0,
                networkBitsPerSec: 0,
                threads: 12,
                portsOrHandles: 184,
                cpuTimeSeconds: 42
            ),
            ProcessRow(
                pid: 389,
                ppid: 1,
                uid: 0,
                name: "WindowServer",
                publisher: "Apple Inc.",
                executablePath: "/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer",
                user: "_windowserver",
                category: .system,
                status: .running,
                cpuPercent: 4.5,
                memoryBytes: 486_539_264,
                diskBytesPerSec: 82_000,
                networkBitsPerSec: 0,
                threads: 26,
                portsOrHandles: 890,
                cpuTimeSeconds: 2_840
            ),
            ProcessRow(
                pid: 512,
                ppid: 1,
                name: "mds_stores",
                publisher: "Apple Inc.",
                executablePath: "/System/Library/Frameworks/CoreServices.framework/Frameworks/Metadata.framework/Versions/A/Support/mds_stores",
                user: "root",
                category: .background,
                status: .running,
                cpuPercent: 0.3,
                memoryBytes: 124_780_544,
                diskBytesPerSec: 245_000,
                networkBitsPerSec: 0,
                threads: 9,
                portsOrHandles: 140,
                cpuTimeSeconds: 310
            ),
            ProcessRow(
                pid: 678,
                ppid: 1,
                name: "cloudd",
                publisher: "Apple Inc.",
                executablePath: "/System/Library/PrivateFrameworks/CloudKitDaemon.framework/Support/cloudd",
                user: "maik",
                category: .background,
                status: .efficiencyMode,
                cpuPercent: 0.0,
                memoryBytes: 48_234_496,
                diskBytesPerSec: 0,
                networkBitsPerSec: 0,
                threads: 6,
                portsOrHandles: 95,
                cpuTimeSeconds: 78
            )
        ]

        return SystemSnapshot(
            timestamp: Date(),
            processes: processes,
            cpu: CPUMetrics(
                brandString: "Apple M3 Pro",
                totalUsagePercent: 15.0,
                systemPercent: 5.2,
                userPercent: 9.8,
                perCoreUsagePercent: [28.0, 22.0, 19.0, 14.0, 9.0, 11.0, 6.0, 11.0],
                currentFrequencyGHz: 4.05,
                baseFrequencyGHz: 4.05,
                sockets: 1,
                physicalCores: 8,
                logicalCores: 8,
                virtualizationEnabled: true,
                l1CacheBytes: 384 * 1024,
                l2CacheBytes: 16 * 1_048_576,
                l3CacheBytes: 24 * 1_048_576,
                processCount: 284,
                threadCount: 2_875,
                handleOrPortCount: 76_470,
                uptimeSeconds: 95_047
            ),
            memory: MemoryMetrics(
                usedBytes: 8_804_682_956,
                totalBytes: 17_179_869_184,
                appMemoryBytes: 4_831_838_208,
                wiredBytes: 2_684_354_560,
                compressedBytes: 1_288_490_188,
                cachedFilesBytes: 3_758_096_384,
                swapUsedBytes: 0
            ),
            disk: DiskMetrics(
                volumeName: "Macintosh HD",
                mediaType: "SSD (NVMe)",
                activePercent: 11.0,
                readBytesPerSec: 4_200_000,
                writeBytesPerSec: 1_850_000,
                capacityBytes: 994_662_584_320,
                freeBytes: 412_316_860_416
            ),
            network: NetworkMetrics(
                interfaceName: "en0",
                connectionType: "WLAN / Ethernet (en0)",
                ipv4Address: "192.168.178.42",
                ipv6Address: "fe80::1c4b:89ff:fe21:9a10",
                sendBitsPerSec: 145_000,
                receiveBitsPerSec: 1_280_000,
                totalSentBytes: 482_344_960,
                totalReceivedBytes: 3_865_470_566
            ),
            gpu: GPUMetrics(
                deviceName: "Apple M3 Pro GPU",
                utilizationPercent: 12.0,
                recommendedMaxWorkingSetBytes: 11_811_160_064,
                allocatedBytes: 1_932_735_283,
                metalFamilyDescription: "Metal 3 (Unified Memory)"
            ),
            startupItems: [
                StartupAppItem(
                    id: "com.raycast.macos.agent",
                    name: "Raycast Helper",
                    publisher: "Raycast",
                    isEnabled: true,
                    impact: .low,
                    plistPath: "/Library/LaunchAgents/com.raycast.macos.agent.plist"
                ),
                StartupAppItem(
                    id: "org.mozilla.firefox.updater",
                    name: "Firefox Updater",
                    publisher: "Mozilla Corporation",
                    isEnabled: false,
                    impact: .medium,
                    plistPath: "/Library/LaunchAgents/org.mozilla.firefox.updater.plist"
                )
            ],
            services: [
                ServiceItem(
                    label: "com.apple.WindowServer",
                    pid: 389,
                    descriptionDE: "WindowServer (Apple Inc.)",
                    isRunning: true,
                    domain: "system"
                ),
                ServiceItem(
                    label: "com.apple.metadata.mds.stores",
                    pid: 512,
                    descriptionDE: "mds_stores (Apple Inc.)",
                    isRunning: true,
                    domain: "system"
                ),
                ServiceItem(
                    label: "com.apple.cloudd",
                    pid: 678,
                    descriptionDE: "cloudd (Apple Inc.)",
                    isRunning: true,
                    domain: "gui/501"
                )
            ]
        )
    }
}
