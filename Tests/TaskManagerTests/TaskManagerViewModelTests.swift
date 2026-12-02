import Foundation
import Testing
@testable import TaskManagerCore

@Suite("TaskManagerViewModel Workspace State & Actions")
@MainActor
struct TaskManagerViewModelTests {
    @Test("refreshOnce populates snapshot, ring buffer histories, app history, and user sessions")
    func refreshOncePopulatesMetricsAndDerivedCollections() async {
        let snapshot = MockMetricsProvider.windows11GermanSampleSnapshot()
        let provider = MockMetricsProvider(snapshot: snapshot)
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.refreshOnce()

        #expect(provider.collectCallCount == 1)
        #expect(viewModel.latestSnapshot == snapshot)

        #expect(viewModel.cpuHistory.samples.count == 60)
        #expect(viewModel.cpuHistory.samples.last == 24.2)

        #expect(viewModel.perCoreCPUHistory.count == 6)
        #expect(viewModel.perCoreCPUHistory.first?.samples.last == 38.0)
        #expect(viewModel.perCoreCPUHistory.last?.samples.last == 20.2)

        #expect(viewModel.memoryHistory.samples.count == 60)
        #expect(abs((viewModel.memoryHistory.samples.last ?? -1) - snapshot.memory.usagePercent) < 0.01)

        #expect(viewModel.diskHistory.samples.count == 60)
        #expect(viewModel.diskHistory.samples.last == 18.5)

        #expect(viewModel.networkSendHistory.samples.count == 60)
        #expect((viewModel.networkSendHistory.samples.last ?? 0) > 0)

        #expect(viewModel.networkReceiveHistory.samples.count == 60)
        #expect((viewModel.networkReceiveHistory.samples.last ?? 0) > 0)

        #expect(viewModel.gpuHistory.samples.count == 60)
        #expect(viewModel.gpuHistory.samples.last == 16.0)

        #expect(!viewModel.appHistory.isEmpty)
        let found1 = viewModel.appHistory.contains(where: { $0.name == "Firefox" })
        #expect(found1)

        #expect(!viewModel.userSessions.isEmpty)
        let maikSession = viewModel.userSessions.first(where: { $0.username == "maik" })
        #expect(maikSession != nil)
        #expect(maikSession?.uid == 501)
    }

    @Test("Splits app and background categories and flattens parent/child rows in Details")
    func splitsCategoriesAndFlattensHierarchy() async {
        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.refreshOnce()

        #expect(viewModel.appProcesses.count == 2)
        let all3 = viewModel.appProcesses.allSatisfy { $0.category == .app }
        #expect(all3)
        #expect(viewModel.appProcesses.map(\.name).sorted() == ["Firefox", "Task-Manager"])

        #expect(!viewModel.backgroundProcesses.isEmpty)
        let all4 = viewModel.backgroundProcesses.allSatisfy { $0.category != .app }
        #expect(all4)
        let found5 = viewModel.backgroundProcesses.contains(where: { $0.name == "Acrobat Update Service" })
        #expect(found5)

        let flat = viewModel.allFlatDetailsProcesses
        let flatNamesByPID: [Int: String] = Dictionary(
            uniqueKeysWithValues: flat.map { (Int($0.pid), $0.name) }
        )
        #expect(flat.count == 8)
        #expect(flatNamesByPID[2100] == "Firefox")
        #expect(flatNamesByPID[2101] == "Firefox Web Content")
        #expect(flatNamesByPID[2102] == "Firefox GPU Helper")
    }

    @Test("Filters processes case-insensitively by name, publisher, PID, or child helper process")
    func filtersProcessesBySearchQuery() async {
        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.refreshOnce()

        viewModel.searchQuery = "fIrEfOx"
        #expect(viewModel.appProcesses.map(\.name) == ["Firefox"])
        #expect(viewModel.backgroundProcesses.isEmpty)

        viewModel.searchQuery = "adobe"
        #expect(viewModel.appProcesses.isEmpty)
        #expect(viewModel.backgroundProcesses.map(\.name) == ["Acrobat Update Service"])

        viewModel.searchQuery = "3100"
        #expect(viewModel.appProcesses.map(\.name) == ["Task-Manager"])

        viewModel.searchQuery = "gpu helper"
        #expect(viewModel.appProcesses.map(\.name) == ["Firefox"])
        let found6 = viewModel.allFlatDetailsProcesses.contains(where: { $0.pid == 2102 })
        #expect(found6)
    }

    @Test("Toggles sort direction and defaults metric columns to descending and name to ascending")
    func togglesSortColumnsAndOrdersProcesses() async {
        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.refreshOnce()

        #expect(viewModel.sortColumn == .name)
        #expect(viewModel.sortAscending == true)
        #expect(viewModel.appProcesses.map(\.name) == ["Firefox", "Task-Manager"])

        viewModel.toggleSort(column: .name)
        #expect(viewModel.sortColumn == .name)
        #expect(viewModel.sortAscending == false)
        #expect(viewModel.appProcesses.map(\.name) == ["Task-Manager", "Firefox"])

        viewModel.toggleSort(column: .cpu)
        #expect(viewModel.sortColumn == .cpu)
        #expect(viewModel.sortAscending == false)
        #expect(viewModel.appProcesses.map(\.name) == ["Firefox", "Task-Manager"])

        viewModel.toggleSort(column: .cpu)
        #expect(viewModel.sortColumn == .cpu)
        #expect(viewModel.sortAscending == true)
        #expect(viewModel.appProcesses.map(\.name) == ["Task-Manager", "Firefox"])

        viewModel.toggleSort(column: .memory)
        #expect(viewModel.sortColumn == .memory)
        #expect(viewModel.sortAscending == false)
        #expect(viewModel.appProcesses.first?.name == "Firefox")

        viewModel.toggleSort(column: .disk)
        #expect(viewModel.sortColumn == .disk)
        #expect(viewModel.sortAscending == false)
        #expect(viewModel.backgroundProcesses.first?.name == "mds_stores")

        viewModel.toggleSort(column: .network)
        #expect(viewModel.sortColumn == .network)
        #expect(viewModel.sortAscending == false)
        #expect(viewModel.appProcesses.first?.name == "Firefox")

        viewModel.toggleSort(column: .name)
        #expect(viewModel.sortColumn == .name)
        #expect(viewModel.sortAscending == true)
        #expect(viewModel.appProcesses.map(\.name) == ["Firefox", "Task-Manager"])
    }

    @Test("endSelectedTask invokes controller and records lastErrorMessage on failure")
    func endSelectedTaskInvokesControllerAndCapturesError() async {
        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.refreshOnce()

        viewModel.selectedPID = 2100
        await viewModel.endSelectedTask(force: false)
        #expect(controller.terminatedCalls == [.init(pid: 2100, force: false)])
        #expect(viewModel.lastErrorMessage == nil)

        controller.setNextError(TaskSecurityError.unauthorizedProcessOwner(pid: 450))
        viewModel.selectedPID = 450
        await viewModel.endSelectedTask(force: true)
        #expect(viewModel.lastErrorMessage != nil)
    }

    @Test("toggleEfficiencyModeForSelectedTask flips efficiency state and records errors")
    func toggleEfficiencyModeInvokesControllerAndCapturesError() async {
        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.refreshOnce()

        viewModel.selectedPID = 2100
        await viewModel.toggleEfficiencyModeForSelectedTask()
        #expect(controller.efficiencyCalls.last == .init(pid: 2100, enabled: true))
        #expect(viewModel.lastErrorMessage == nil)

        viewModel.selectedPID = 4100
        await viewModel.toggleEfficiencyModeForSelectedTask()
        #expect(controller.efficiencyCalls.last == .init(pid: 4100, enabled: false))

        controller.setNextError(TaskSecurityError.protectedSystemProcess(pid: 1))
        await viewModel.toggleEfficiencyModeForSelectedTask()
        #expect(viewModel.lastErrorMessage != nil)
    }

    @Test("runNewTask delegates target launch to controller and records errors")
    func runNewTaskInvokesControllerAndCapturesError() async {
        let provider = MockMetricsProvider()
        let controller = MockProcessController()
        let viewModel = TaskManagerViewModel(metricsProvider: provider, processController: controller)

        await viewModel.runNewTask(input: "/System/Applications/Calculator.app")
        #expect(controller.launchedTargets == ["/System/Applications/Calculator.app"])
        #expect(viewModel.lastErrorMessage == nil)

        controller.setNextError(TaskSecurityError.disallowedShellExecutable)
        await viewModel.runNewTask(input: "/bin/sh")
        #expect(viewModel.lastErrorMessage != nil)
    }
}
