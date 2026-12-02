import Foundation
import os
import TaskManagerCore

public final class MockMetricsProvider: SystemMetricsProviding, Sendable {
    private struct State: Sendable {
        var snapshots: [SystemSnapshot]
        var callCount: Int = 0
    }

    private let state: OSAllocatedUnfairLock<State>

    public init(snapshots: [SystemSnapshot]) {
        let fallback = snapshots.isEmpty ? [Self.windows11GermanSampleSnapshot()] : snapshots
        self.state = OSAllocatedUnfairLock(initialState: State(snapshots: fallback))
    }

    public convenience init(snapshot: SystemSnapshot = MockMetricsProvider.windows11GermanSampleSnapshot()) {
        self.init(snapshots: [snapshot])
    }

    public var collectCallCount: Int {
        state.withLock { $0.callCount }
    }

    public func enqueueSnapshot(_ snapshot: SystemSnapshot) {
        state.withLock { $0.snapshots.append(snapshot) }
    }

    public func collectSnapshot() async -> SystemSnapshot {
        state.withLock { state in
            let index = min(state.callCount, state.snapshots.count - 1)
            state.callCount += 1
            return state.snapshots[index]
        }
    }

    public static func windows11GermanSampleSnapshot(
        timestamp: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> SystemSnapshot {
        let firefoxChildren: [ProcessRow] = [
            ProcessRow(
                pid: 2101,
                ppid: 2100,
                uid: 501,
                name: "Firefox Web Content",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.plugincontainer",
                executablePath: "/Applications/Firefox.app/Contents/MacOS/plugin-container.app/Contents/MacOS/plugin-container",
                user: "maik",
                category: .background,
                status: .running,
                cpuPercent: 8.4,
                memoryBytes: 512 * 1_048_576,
                diskBytesPerSec: 1_048_576,
                networkBitsPerSec: 3_200_000,
                threads: 28,
                portsOrHandles: 190,
                cpuTimeSeconds: 412.5
            ),
            ProcessRow(
                pid: 2102,
                ppid: 2100,
                uid: 501,
                name: "Firefox GPU Helper",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.firefox.gpu",
                executablePath: "/Applications/Firefox.app/Contents/MacOS/firefox",
                user: "maik",
                category: .background,
                status: .running,
                cpuPercent: 3.1,
                memoryBytes: 256 * 1_048_576,
                diskBytesPerSec: 0,
                networkBitsPerSec: 0,
                threads: 14,
                portsOrHandles: 112,
                cpuTimeSeconds: 185.0
            ),
            ProcessRow(
                pid: 2103,
                ppid: 2100,
                uid: 501,
                name: "Firefox Socket Process",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.firefox.socket",
                executablePath: "/Applications/Firefox.app/Contents/MacOS/firefox",
                user: "maik",
                category: .background,
                status: .efficiencyMode,
                cpuPercent: 0.7,
                memoryBytes: 96 * 1_048_576,
                diskBytesPerSec: 0,
                networkBitsPerSec: 1_300_000,
                threads: 8,
                portsOrHandles: 64,
                cpuTimeSeconds: 42.2
            )
        ]

        let processes: [ProcessRow] = [
            ProcessRow(
                pid: 2100,
                ppid: 1,
                uid: 501,
                name: "Firefox",
                publisher: "Mozilla Corporation",
                bundleIdentifier: "org.mozilla.firefox",
                executablePath: "/Applications/Firefox.app/Contents/MacOS/firefox",
                user: "maik",
                category: .app,
                status: .running,
                cpuPercent: 14.2,
                memoryBytes: 1_082_548_224,
                diskBytesPerSec: 2_097_152,
                networkBitsPerSec: 4_500_000,
                threads: 72,
                portsOrHandles: 640,
                cpuTimeSeconds: 980.4,
                children: firefoxChildren
            ),
            ProcessRow(
                pid: 3100,
                ppid: 1,
                uid: 501,
                name: "Task-Manager",
                publisher: "Maik Systems",
                bundleIdentifier: "de.maik.TaskManager",
                executablePath: "/Applications/TaskManager.app/Contents/MacOS/TaskManagerApp",
                user: "maik",
                category: .app,
                status: .running,
                cpuPercent: 2.4,
                memoryBytes: 60_083_405,
                diskBytesPerSec: 0,
                networkBitsPerSec: 0,
                threads: 12,
                portsOrHandles: 145,
                cpuTimeSeconds: 34.8,
                children: []
            ),
            ProcessRow(
                pid: 4100,
                ppid: 1,
                uid: 501,
                name: "Acrobat Update Service",
                publisher: "Adobe Inc.",
                bundleIdentifier: "com.adobe.ARMDC.Communicator",
                executablePath: "/Library/Application Support/Adobe/ARMDC/Application/Acrobat Update Helper.app/Contents/MacOS/Acrobat Update Helper",
                user: "maik",
                category: .background,
                status: .efficiencyMode,
                cpuPercent: 0.3,
                memoryBytes: 25 * 1_048_576,
                diskBytesPerSec: 524_288,
                networkBitsPerSec: 100_000,
                threads: 4,
                portsOrHandles: 48,
                cpuTimeSeconds: 9.1,
                children: []
            ),
            ProcessRow(
                pid: 450,
                ppid: 1,
                uid: 88,
                name: "WindowServer",
                publisher: "Apple Inc.",
                bundleIdentifier: nil,
                executablePath: "/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer",
                user: "_windowserver",
                category: .system,
                status: .running,
                cpuPercent: 5.8,
                memoryBytes: 400 * 1_048_576,
                diskBytesPerSec: 0,
                networkBitsPerSec: 0,
                threads: 19,
                portsOrHandles: 820,
                cpuTimeSeconds: 2_310.0,
                children: []
            ),
            ProcessRow(
                pid: 512,
                ppid: 1,
                uid: 0,
                name: "mds_stores",
                publisher: "Apple Inc.",
                bundleIdentifier: nil,
                executablePath: "/System/Library/Frameworks/CoreServices.framework/Frameworks/Metadata.framework/Versions/A/Support/mds_stores",
                user: "root",
                category: .background,
                status: .running,
                cpuPercent: 1.5,
                memoryBytes: 128 * 1_048_576,
                diskBytesPerSec: 8_388_608,
                networkBitsPerSec: 0,
                threads: 9,
                portsOrHandles: 210,
                cpuTimeSeconds: 512.0,
                children: []
            )
        ]

        let l1Cache: UInt64 = 384 * 1_024
        let l2Cache: UInt64 = 16 * 1_048_576
        let l3Cache: UInt64 = 24 * 1_048_576
        let uptime: TimeInterval = 218_795

        let cpu = CPUMetrics(
            brandString: "Apple M3 Pro",
            totalUsagePercent: 24.2,
            systemPercent: 7.3,
            userPercent: 16.9,
            perCoreUsagePercent: [38.0, 31.5, 22.0, 19.5, 14.0, 20.2],
            currentFrequencyGHz: 4.05,
            baseFrequencyGHz: 3.00,
            sockets: 1,
            physicalCores: 6,
            logicalCores: 6,
            virtualizationEnabled: true,
            l1CacheBytes: l1Cache,
            l2CacheBytes: l2Cache,
            l3CacheBytes: l3Cache,
            processCount: 8,
            threadCount: 166,
            handleOrPortCount: 2_229,
            uptimeSeconds: uptime
        )

        let memory = MemoryMetrics(
            usedBytes: UInt64(6.6 * 1_073_741_824),
            totalBytes: UInt64(15.8 * 1_073_741_824),
            appMemoryBytes: UInt64(4.1 * 1_073_741_824),
            wiredBytes: UInt64(1.7 * 1_073_741_824),
            compressedBytes: UInt64(0.8 * 1_073_741_824),
            cachedFilesBytes: UInt64(3.2 * 1_073_741_824),
            swapUsedBytes: UInt64(0.2 * 1_073_741_824)
        )

        let disk = DiskMetrics(
            volumeName: "Macintosh HD",
            mediaType: "SSD (NVMe)",
            activePercent: 18.5,
            readBytesPerSec: 11_010_048,
            writeBytesPerSec: 4_194_304,
            capacityBytes: 512 * 1_073_741_824,
            freeBytes: 248 * 1_073_741_824
        )

        let network = NetworkMetrics(
            interfaceName: "en0",
            connectionType: "WLAN",
            ipv4Address: "192.168.178.42",
            ipv6Address: "fe80::1c2b:3eff:fe4d:5e6f",
            sendBitsPerSec: 1_200_000,
            receiveBitsPerSec: 4_600_000,
            totalSentBytes: 184_549_376,
            totalReceivedBytes: 943_718_400
        )

        let gpu = GPUMetrics(
            deviceName: "Apple M3 Pro GPU",
            utilizationPercent: 16.0,
            recommendedMaxWorkingSetBytes: 12 * 1_073_741_824,
            allocatedBytes: 2 * 1_073_741_824,
            metalFamilyDescription: "Metal 3"
        )

        let startupItems = [
            StartupAppItem(
                id: "com.adobe.ARMDC.Communicator",
                name: "Acrobat Update Service",
                publisher: "Adobe Inc.",
                isEnabled: true,
                impact: .medium,
                plistPath: "/Library/LaunchAgents/com.adobe.ARMDCHelper.plist"
            )
        ]

        let services = [
            ServiceItem(
                label: "com.adobe.ARMDC.Communicator",
                pid: 4100,
                descriptionDE: "Adobe Acrobat Update-Dienst",
                isRunning: true,
                domain: "gui/501"
            ),
            ServiceItem(
                label: "com.apple.metadata.mds.index",
                pid: 512,
                descriptionDE: "Spotlight-Indizierungsdienst",
                isRunning: true,
                domain: "system"
            )
        ]

        return SystemSnapshot(
            timestamp: timestamp,
            processes: processes,
            cpu: cpu,
            memory: memory,
            disk: disk,
            network: network,
            gpu: gpu,
            startupItems: startupItems,
            services: services
        )
    }
}

public final class MockProcessController: ProcessControlling, Sendable {
    public struct TerminateCall: Sendable, Equatable {
        public let pid: Int32
        public let force: Bool
    }

    public struct EfficiencyCall: Sendable, Equatable {
        public let pid: Int32
        public let enabled: Bool
    }

    private struct State: Sendable {
        var terminatedCalls: [TerminateCall] = []
        var efficiencyCalls: [EfficiencyCall] = []
        var launchedTargets: [String] = []
        var nextError: (any Error & Sendable)?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    public init() {}

    public var terminatedCalls: [TerminateCall] {
        state.withLock { $0.terminatedCalls }
    }

    public var efficiencyCalls: [EfficiencyCall] {
        state.withLock { $0.efficiencyCalls }
    }

    public var launchedTargets: [String] {
        state.withLock { $0.launchedTargets }
    }

    public func setNextError(_ error: (any Error & Sendable)?) {
        state.withLock { $0.nextError = error }
    }

    public func terminateProcess(pid: Int32, force: Bool) async throws {
        try state.withLock { state in
            if let error = state.nextError {
                state.nextError = nil
                throw error
            }
            state.terminatedCalls.append(TerminateCall(pid: pid, force: force))
        }
    }

    public func setEfficiencyMode(pid: Int32, enabled: Bool) async throws {
        try state.withLock { state in
            if let error = state.nextError {
                state.nextError = nil
                throw error
            }
            state.efficiencyCalls.append(EfficiencyCall(pid: pid, enabled: enabled))
        }
    }

    public func launchNewTask(target: String) async throws {
        try state.withLock { state in
            if let error = state.nextError {
                state.nextError = nil
                throw error
            }
            state.launchedTargets.append(target)
        }
    }
}
