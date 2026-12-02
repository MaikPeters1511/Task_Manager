#if SCREENSHOT_EXPORT
import AppKit
import os
import SwiftUI
import TaskManagerCore

// Build-only helper (compiled with -DSCREENSHOT_EXPORT): renders the app's own views
// with deterministic demo data into PNG files. No screen-recording permission needed.

private final class DemoMetricsProvider: SystemMetricsProviding, Sendable {
    private let counter = OSAllocatedUnfairLock(initialState: 0)
    private let base: SystemSnapshot

    @MainActor
    init() {
        self.base = PreviewWorkspaceFactory.sampleSnapshot()
    }

    func collectSnapshot() async -> SystemSnapshot {
        let step = counter.withLock { value -> Int in
            defer { value += 1 }
            return value
        }
        let t = Double(step) / 6.0
        let spike = (step == 18) ? 38.0 : ((step == 36) ? 14.0 : 0.0)
        let cpu = min(100.0, max(3.0, 14.0 + 8.0 * sin(t) + 4.0 * cos(t * 2.1) + spike))
        let cores = (0..<8).map { core -> Double in
            let phase = Double(core) * 0.7
            let v = 12.0 + 10.0 * sin(t + phase) + 5.0 * cos(t * 1.7 + phase) + (step % 17 == core ? 25.0 : 0.0)
            return min(100.0, max(2.0, v))
        }
        let c = base.cpu
        return SystemSnapshot(
            timestamp: base.timestamp,
            processes: base.processes,
            cpu: CPUMetrics(
                brandString: c.brandString,
                totalUsagePercent: cpu,
                systemPercent: cpu * 0.35,
                userPercent: cpu * 0.65,
                perCoreUsagePercent: cores,
                currentFrequencyGHz: c.currentFrequencyGHz,
                baseFrequencyGHz: c.baseFrequencyGHz,
                sockets: c.sockets,
                physicalCores: c.physicalCores,
                logicalCores: c.logicalCores,
                virtualizationEnabled: c.virtualizationEnabled,
                l1CacheBytes: c.l1CacheBytes,
                l2CacheBytes: c.l2CacheBytes,
                l3CacheBytes: c.l3CacheBytes,
                processCount: c.processCount,
                threadCount: c.threadCount,
                handleOrPortCount: c.handleOrPortCount,
                uptimeSeconds: c.uptimeSeconds
            ),
            memory: base.memory,
            disk: DiskMetrics(
                volumeName: base.disk.volumeName,
                mediaType: base.disk.mediaType,
                activePercent: max(1.0, min(65.0, cpu * 0.9 + 4.0 * sin(t * 3))),
                readBytesPerSec: cpu * 400_000,
                writeBytesPerSec: cpu * 180_000,
                capacityBytes: base.disk.capacityBytes,
                freeBytes: base.disk.freeBytes
            ),
            network: NetworkMetrics(
                interfaceName: base.network.interfaceName,
                connectionType: base.network.connectionType,
                ipv4Address: base.network.ipv4Address,
                ipv6Address: base.network.ipv6Address,
                sendBitsPerSec: cpu * 18_000 * (1.0 + 0.5 * sin(t * 2)),
                receiveBitsPerSec: cpu * 64_000 * (1.0 + 0.4 * cos(t * 1.5)),
                totalSentBytes: base.network.totalSentBytes,
                totalReceivedBytes: base.network.totalReceivedBytes
            ),
            gpu: GPUMetrics(
                deviceName: base.gpu.deviceName,
                utilizationPercent: max(2.0, min(80.0, cpu * 0.55)),
                recommendedMaxWorkingSetBytes: base.gpu.recommendedMaxWorkingSetBytes,
                allocatedBytes: base.gpu.allocatedBytes,
                metalFamilyDescription: base.gpu.metalFamilyDescription
            ),
            startupItems: base.startupItems,
            services: base.services
        )
    }
}

@MainActor
enum ScreenshotExporter {
    private struct Shot {
        let name: String
        let section: SidebarSection
        let resource: PerformanceResource
        let cpuMode: CPUGraphMode
        let expandedSidebar: Bool
    }

    static func run(outputDirectory: String) async {
        let outURL = URL(fileURLWithPath: outputDirectory, isDirectory: true)
        try? FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

        let vm = TaskManagerViewModel(
            metricsProvider: DemoMetricsProvider(),
            processController: PreviewProcessController()
        )
        for _ in 0..<60 {
            await vm.refreshOnce()
        }
        vm.updateSpeed = .normal
        vm.expandedGroupPIDs.insert(1400)

        let window = NSWindow(
            contentRect: NSRect(x: 80, y: 80, width: 1120, height: 740),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Task-Manager"
        let host = NSHostingView(
            rootView: RootWorkspaceView()
                .environment(vm)
                .environment(WorkspaceUICoordinator())
        )
        window.contentView = host
        window.orderFrontRegardless()

        // 1) Splash screen (visible during the first ~2.2 s)
        try? await Task.sleep(for: .seconds(1.3))
        write(host, to: outURL.appendingPathComponent("00-start-logo.png"))
        try? await Task.sleep(for: .seconds(2.2))

        let shots: [Shot] = [
            Shot(name: "01-prozesse", section: .processes, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "02-leistung-cpu", section: .performance, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "03-leistung-cpu-kerne", section: .performance, resource: .cpu, cpuMode: .logicalProcessors, expandedSidebar: false),
            Shot(name: "04-leistung-arbeitsspeicher", section: .performance, resource: .memory, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "05-leistung-datentraeger", section: .performance, resource: .disk, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "06-leistung-netzwerk", section: .performance, resource: .network, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "07-leistung-gpu", section: .performance, resource: .gpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "08-app-verlauf", section: .appHistory, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "09-autostart", section: .startupApps, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "10-benutzer", section: .users, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "11-details", section: .details, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "12-dienste", section: .services, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "13-einstellungen", section: .settings, resource: .cpu, cpuMode: .overall, expandedSidebar: false),
            Shot(name: "14-navigation-erweitert", section: .processes, resource: .cpu, cpuMode: .overall, expandedSidebar: true)
        ]

        for shot in shots {
            vm.selectedSection = shot.section
            vm.selectedPerformanceResource = shot.resource
            vm.cpuGraphMode = shot.cpuMode
            vm.isSidebarExpanded = shot.expandedSidebar
            try? await Task.sleep(for: .milliseconds(700))
            write(host, to: outURL.appendingPathComponent("\(shot.name).png"))
        }
    }

    private static func write(_ view: NSView, to url: URL) {
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
#endif
