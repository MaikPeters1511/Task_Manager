import Foundation
import Testing
@testable import TaskManagerCore

@Suite("Menu Bar Status Icon Data Display & Persistence")
struct MenuBarStatusTests {
    @Test("MenuBarDisplayMode exposes all modes and localized titles in German and English")
    func displayModeLocalization() {
        #expect(MenuBarDisplayMode.allCases == [
            .cpuAndMemory,
            .cpuMemoryAndNetwork,
            .cpuOnly,
            .iconOnly
        ])

        #expect(MenuBarDisplayMode.cpuAndMemory.title(in: .german) == "CPU & Arbeitsspeicher")
        #expect(MenuBarDisplayMode.cpuAndMemory.title(in: .english) == "CPU & Memory")
        #expect(MenuBarDisplayMode.cpuMemoryAndNetwork.title(in: .german) == "CPU, RAM & Netzwerk")
        #expect(MenuBarDisplayMode.cpuMemoryAndNetwork.title(in: .english) == "CPU, RAM & Network")
        #expect(MenuBarDisplayMode.cpuOnly.title(in: .german) == "Nur CPU")
        #expect(MenuBarDisplayMode.cpuOnly.title(in: .english) == "CPU only")
        #expect(MenuBarDisplayMode.iconOnly.title(in: .german) == "Nur Symbol")
        #expect(MenuBarDisplayMode.iconOnly.title(in: .english) == "Icon only")
    }

    @Test("Builds compact status bar telemetry readout for each MenuBarDisplayMode in DE and EN")
    @MainActor
    func buildsStatusBarReadoutForModes() async {
        let provider = MockMetricsProvider(snapshot: MockMetricsProvider.windows11GermanSampleSnapshot())
        let controller = MockProcessController()
        let vm = TaskManagerViewModel(metricsProvider: provider, processController: controller)
        await vm.refreshOnce()

        // Default mode is CPU & Memory
        #expect(vm.menuBarDisplayMode == .cpuAndMemory)
        #expect(vm.isMenuBarInserted == true)

        let cpuRamReadout = vm.menuBarTelemetry
        #expect(cpuRamReadout.showMetrics == true)
        #expect(cpuRamReadout.primaryLine == "CPU 24%")
        #expect(cpuRamReadout.secondaryLine == "RAM 42%")
        #expect(cpuRamReadout.networkDownLine == nil)
        #expect(cpuRamReadout.networkUpLine == nil)
        let validCpuFraction = (cpuRamReadout.cpuFraction > 0.24 && cpuRamReadout.cpuFraction < 0.25)
        let validMemFraction = (cpuRamReadout.memoryFraction > 0.41 && cpuRamReadout.memoryFraction < 0.43)
        let summaryHasCpu = cpuRamReadout.accessibilitySummary.contains("CPU 24%")
        #expect(validCpuFraction)
        #expect(validMemFraction)
        #expect(summaryHasCpu)

        // CPU, RAM & Network mode
        vm.menuBarDisplayMode = .cpuMemoryAndNetwork
        let netReadoutDE = vm.menuBarTelemetry
        #expect(netReadoutDE.showMetrics == true)
        #expect(netReadoutDE.primaryLine == "CPU 24%")
        #expect(netReadoutDE.secondaryLine == "RAM 42%")
        #expect(netReadoutDE.networkDownLine == "↓ 4,6 MBit/s")
        #expect(netReadoutDE.networkUpLine == "↑ 1,2 MBit/s")

        vm.language = .english
        let netReadoutEN = vm.menuBarTelemetry
        #expect(netReadoutEN.networkDownLine == "↓ 4.6 Mbps")
        #expect(netReadoutEN.networkUpLine == "↑ 1.2 Mbps")
        let summaryHasMemory = netReadoutEN.accessibilitySummary.contains("Memory")
        #expect(summaryHasMemory)

        // CPU Only mode
        vm.menuBarDisplayMode = .cpuOnly
        let cpuOnlyReadout = vm.menuBarTelemetry
        #expect(cpuOnlyReadout.showMetrics == true)
        #expect(cpuOnlyReadout.primaryLine == "24%")
        #expect(cpuOnlyReadout.secondaryLine == nil)
        #expect(cpuOnlyReadout.networkDownLine == nil)

        // Icon Only mode
        vm.menuBarDisplayMode = .iconOnly
        let iconReadout = vm.menuBarTelemetry
        #expect(iconReadout.showMetrics == false)
        #expect(iconReadout.primaryLine == nil)
        #expect(iconReadout.secondaryLine == nil)
    }

    @Test("Persists menuBarDisplayMode and isMenuBarInserted in UserDefaults")
    @MainActor
    func persistsMenuBarPreferences() {
        let suiteName = "com.maik.taskmanager.tests.menubar.\(UUID().uuidString)"
        let defaults = try! #require(UserDefaults(suiteName: suiteName))
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let vm = TaskManagerViewModel(
            metricsProvider: provider,
            processController: controller,
            userDefaults: defaults
        )

        vm.menuBarDisplayMode = .cpuMemoryAndNetwork
        vm.isMenuBarInserted = false

        let restored = TaskManagerViewModel(
            metricsProvider: provider,
            processController: controller,
            userDefaults: defaults
        )
        #expect(restored.menuBarDisplayMode == .cpuMemoryAndNetwork)
        #expect(restored.isMenuBarInserted == false)
    }

    @Test("Returns top CPU processes sorted descending for quick menu bar popover inspection")
    @MainActor
    func topCPUProcessesExtraction() async {
        let provider = MockMetricsProvider(snapshot: MockMetricsProvider.windows11GermanSampleSnapshot())
        let controller = MockProcessController()
        let vm = TaskManagerViewModel(metricsProvider: provider, processController: controller)
        await vm.refreshOnce()

        let top3 = vm.topCPUProcesses(limit: 3)
        #expect(top3.count == 3)
        #expect(top3[0].name == "Firefox")
        #expect(top3[0].cpuPercent >= top3[1].cpuPercent)
        #expect(top3[1].cpuPercent >= top3[2].cpuPercent)
    }
}
