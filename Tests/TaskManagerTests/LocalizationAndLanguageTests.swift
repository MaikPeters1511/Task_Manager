import Foundation
import Testing
@testable import TaskManagerCore

@Suite("AppLanguage, Bilingual Metric Formatting & ViewModel Language State")
struct LocalizationAndLanguageTests {
    @Test("AppLanguage exposes expected raw codes, display names, and locales")
    func appLanguageProperties() {
        #expect(AppLanguage.allCases == [.german, .english])
        #expect(AppLanguage.german.rawValue == "de")
        #expect(AppLanguage.english.rawValue == "en")
        #expect(AppLanguage.german.displayName == "Deutsch")
        #expect(AppLanguage.english.displayName == "English")
        #expect(AppLanguage.german.locale.identifier == "de_DE")
        #expect(AppLanguage.english.locale.identifier == "en_US")
    }

    @Test("Domain enums return localized titles for German and English")
    func domainEnumLocalization() {
        #expect(SidebarSection.processes.title(in: .german) == "Prozesse")
        #expect(SidebarSection.processes.title(in: .english) == "Processes")
        #expect(SidebarSection.performance.title(in: .english) == "Performance")
        #expect(SidebarSection.appHistory.title(in: .english) == "App history")
        #expect(SidebarSection.startupApps.title(in: .english) == "Startup apps")
        #expect(SidebarSection.users.title(in: .english) == "Users")
        #expect(SidebarSection.details.title(in: .english) == "Details")
        #expect(SidebarSection.services.title(in: .english) == "Services")
        #expect(SidebarSection.settings.title(in: .german) == "Einstellungen")
        #expect(SidebarSection.settings.title(in: .english) == "Settings")

        #expect(UpdateSpeed.high.title(in: .german) == "Hoch (0,5 s)")
        #expect(UpdateSpeed.high.title(in: .english) == "High (0.5 s)")
        #expect(UpdateSpeed.paused.title(in: .english) == "Paused")

        #expect(CPUGraphMode.overall.title(in: .german) == "Gesamtauslastung")
        #expect(CPUGraphMode.overall.title(in: .english) == "Overall utilization")
        #expect(CPUGraphMode.logicalProcessors.title(in: .english) == "Logical processors")

        #expect(AppAppearancePreference.system.title(in: .german) == "Systemeinstellung verwenden")
        #expect(AppAppearancePreference.system.title(in: .english) == "Use system setting")
        #expect(AppAppearancePreference.light.title(in: .english) == "Light")
        #expect(AppAppearancePreference.dark.title(in: .english) == "Dark")

        #expect(ProcessCategory.background.sectionTitle(in: .german) == "Hintergrundprozesse")
        #expect(ProcessCategory.background.sectionTitle(in: .english) == "Background processes")

        #expect(ProcessStatus.efficiencyMode.label(in: .german) == "Effizienzmodus")
        #expect(ProcessStatus.efficiencyMode.label(in: .english) == "Efficiency mode")
        #expect(ProcessStatus.suspended.label(in: .english) == "Suspended")

        #expect(PerformanceResource.memory.title(in: .german) == "Arbeitsspeicher")
        #expect(PerformanceResource.memory.title(in: .english) == "Memory")
        #expect(PerformanceResource.disk.title(in: .english) == "Disk 0")

        #expect(StartupImpact.high.title(in: .german) == "Hoch")
        #expect(StartupImpact.high.title(in: .english) == "High")
        #expect(StartupImpact.none.title(in: .english) == "None")
    }

    @Test("Formats numbers, memory, network throughput, and cache sizes in English (en_US) and German (de_DE)")
    func bilingualMetricFormatting() {
        #expect(GermanMetricFormatter.percent(0.5, fractionDigits: 1, language: .german) == "0,5%")
        #expect(GermanMetricFormatter.percent(0.5, fractionDigits: 1, language: .english) == "0.5%")

        #expect(GermanMetricFormatter.memoryMB(1_082_548_224, language: .german) == "1.032,4 MB")
        #expect(GermanMetricFormatter.memoryMB(1_082_548_224, language: .english) == "1,032.4 MB")

        let used = UInt64(6.6 * 1_073_741_824.0)
        let total = UInt64(15.8 * 1_073_741_824.0)
        #expect(GermanMetricFormatter.memorySummaryGB(usedBytes: used, totalBytes: total, language: .english) == "6.6/15.8 GB (42%)")

        #expect(GermanMetricFormatter.diskThroughput(12.5 * 1_048_576.0, language: .english) == "12.5 MB/s")

        #expect(GermanMetricFormatter.networkThroughput(0, language: .english) == "0 Mbps")
        #expect(GermanMetricFormatter.networkThroughput(100_000, language: .english) == "0.1 Mbps")

        #expect(GermanMetricFormatter.networkSidebarSummary(sendBitsPerSec: 0, receiveBitsPerSec: 0, language: .german) == "Ges.: 0 Empf.: 0 KBit/s")
        #expect(GermanMetricFormatter.networkSidebarSummary(sendBitsPerSec: 0, receiveBitsPerSec: 0, language: .english) == "S: 0 R: 0 Kbps")
        #expect(GermanMetricFormatter.networkSidebarSummary(sendBitsPerSec: 1_500_000, receiveBitsPerSec: 2_400_000, language: .english) == "S: 1.5 R: 2.4 Mbps")

        #expect(GermanMetricFormatter.frequencyGHz(4.14, language: .english) == "4.14 GHz")

        #expect(GermanMetricFormatter.cacheSize(0, language: .german) == "Nicht zutreffend")
        #expect(GermanMetricFormatter.cacheSize(0, language: .english) == "N/A")
        #expect(GermanMetricFormatter.cacheSize(UInt64(1.5 * 1_048_576.0), language: .english) == "1.5 MB")
    }

    @Test("Security errors localize cleanly in both German and English")
    func securityErrorLocalization() {
        let err = TaskSecurityError.protectedSystemProcess(pid: 1)
        let deContainsProtected = err.localizedMessage(in: .german).contains("geschützt")
        let enContainsProtected = err.localizedMessage(in: .english).contains("protected")
        #expect(deContainsProtected)
        #expect(enContainsProtected)

        let emptyErr = TaskSecurityError.emptyTarget
        let deContainsApp = emptyErr.localizedMessage(in: .german).contains("App")
        let enContainsApp = emptyErr.localizedMessage(in: .english).contains("app")
        #expect(deContainsApp)
        #expect(enContainsApp)
    }

    @Test("ViewModel switches language, localizes errors, and persists language in UserDefaults")
    @MainActor
    func viewModelPersistsAndAppliesLanguage() async {
        let suiteName = "com.maik.taskmanager.tests.lang.\(UUID().uuidString)"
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

        #expect(vm.language == .german)

        vm.language = .english
        #expect(defaults.string(forKey: TaskManagerViewModel.languageDefaultsKey) == "en")

        // Verify error messages respect selected language
        controller.setNextError(TaskSecurityError.protectedSystemProcess(pid: 1))
        vm.selectedPID = 2100
        await vm.endSelectedTask(force: false)
        let hasEnglishProtectedMsg = (vm.lastErrorMessage?.contains("protected") == true)
        #expect(hasEnglishProtectedMsg)

        // New ViewModel instance restores persisted English selection
        let restoredVM = TaskManagerViewModel(
            metricsProvider: provider,
            processController: controller,
            userDefaults: defaults
        )
        #expect(restoredVM.language == .english)
    }
}
