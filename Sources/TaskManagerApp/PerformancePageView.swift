import SwiftUI
import TaskManagerCore

// MARK: - Leistung Main Page (Screenshots 2 & 3)

@MainActor
struct PerformancePageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel

    private var networkChartCeilingKBit: Double {
        let maxRecv = viewModel.networkReceiveHistory.samples.max() ?? 0
        let maxSend = viewModel.networkSendHistory.samples.max() ?? 0
        let peak = max(maxRecv, maxSend)
        if peak <= 100 { return 100 }
        if peak <= 500 { return 500 }
        if peak <= 1_000 { return 1_000 }
        if peak <= 10_000 { return 10_000 }
        if peak <= 100_000 { return 100_000 }
        return ceil(peak / 50_000.0) * 50_000.0
    }

    private func localizedConnectionType(_ raw: String, in language: AppLanguage) -> String {
        guard language == .english else { return raw }
        return raw.replacingOccurrences(of: "WLAN", with: "Wi-Fi")
    }

    var body: some View {
        @Bindable var bindableVM = viewModel
        let snapshot = viewModel.latestSnapshot
        let lang = viewModel.language

        VStack(spacing: 0) {
            PerformanceSubheaderBar()

            Divider()

            HStack(spacing: 0) {
                // Left 245pt Mini-Sparkline Rail
                ScrollView {
                    VStack(spacing: 6) {
                        ResourceSidebarCard(
                            resource: .cpu,
                            title: "CPU",
                            metricSummary: "\(GermanMetricFormatter.percent(snapshot.cpu.totalUsagePercent, language: lang)) \(GermanMetricFormatter.frequencyGHz(snapshot.cpu.currentFrequencyGHz, language: lang))",
                            samples: viewModel.cpuHistory.samples,
                            maxValue: 100,
                            language: lang,
                            isSelected: viewModel.selectedPerformanceResource == .cpu,
                            action: { viewModel.selectedPerformanceResource = .cpu }
                        )

                        ResourceSidebarCard(
                            resource: .memory,
                            title: PerformanceResource.memory.title(in: lang),
                            metricSummary: GermanMetricFormatter.memorySummaryGB(
                                usedBytes: snapshot.memory.usedBytes,
                                totalBytes: snapshot.memory.totalBytes,
                                language: lang
                            ),
                            samples: viewModel.memoryHistory.samples,
                            maxValue: 100,
                            language: lang,
                            isSelected: viewModel.selectedPerformanceResource == .memory,
                            action: { viewModel.selectedPerformanceResource = .memory }
                        )

                        ResourceSidebarCard(
                            resource: .disk,
                            title: "\(PerformanceResource.disk.title(in: lang)) (\(snapshot.disk.volumeName))",
                            subtitle: snapshot.disk.mediaType,
                            metricSummary: GermanMetricFormatter.percent(snapshot.disk.activePercent, language: lang),
                            samples: viewModel.diskHistory.samples,
                            maxValue: 100,
                            language: lang,
                            isSelected: viewModel.selectedPerformanceResource == .disk,
                            action: { viewModel.selectedPerformanceResource = .disk }
                        )

                        ResourceSidebarCard(
                            resource: .network,
                            title: snapshot.network.interfaceName == "en0" ? viewModel.tr("WLAN / Ethernet", "Wi-Fi / Ethernet") : "Ethernet",
                            subtitle: localizedConnectionType(snapshot.network.connectionType, in: lang),
                            metricSummary: GermanMetricFormatter.networkSidebarSummary(
                                sendBitsPerSec: snapshot.network.sendBitsPerSec,
                                receiveBitsPerSec: snapshot.network.receiveBitsPerSec,
                                language: lang
                            ),
                            samples: viewModel.networkReceiveHistory.samples,
                            secondarySamples: viewModel.networkSendHistory.samples,
                            maxValue: networkChartCeilingKBit,
                            language: lang,
                            isSelected: viewModel.selectedPerformanceResource == .network,
                            action: { viewModel.selectedPerformanceResource = .network }
                        )

                        ResourceSidebarCard(
                            resource: .gpu,
                            title: "GPU 0",
                            subtitle: snapshot.gpu.deviceName,
                            metricSummary: "\(GermanMetricFormatter.percent(snapshot.gpu.utilizationPercent, language: lang)) (\(GermanMetricFormatter.memoryGB(snapshot.gpu.allocatedBytes, language: lang)))",
                            samples: viewModel.gpuHistory.samples,
                            maxValue: 100,
                            language: lang,
                            isSelected: viewModel.selectedPerformanceResource == .gpu,
                            action: { viewModel.selectedPerformanceResource = .gpu }
                        )
                    }
                    .padding(10)
                }
                .frame(width: 245)
                .background(Color(nsColor: .windowBackgroundColor))

                Divider()

                // Right Resource Detail Pane
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        resourceDetailHeader(snapshot: snapshot)

                        switch viewModel.selectedPerformanceResource {
                        case .cpu:
                            CPUDetailSectionView(
                                cpu: snapshot.cpu,
                                overallSamples: viewModel.cpuHistory.samples,
                                perCoreBuffers: viewModel.perCoreCPUHistory,
                                language: lang,
                                graphMode: $bindableVM.cpuGraphMode
                            )
                        case .memory:
                            MemoryDetailSectionView(
                                memory: snapshot.memory,
                                samples: viewModel.memoryHistory.samples,
                                language: lang
                            )
                        case .disk:
                            DiskDetailSectionView(
                                disk: snapshot.disk,
                                samples: viewModel.diskHistory.samples,
                                language: lang
                            )
                        case .network:
                            NetworkDetailSectionView(
                                network: snapshot.network,
                                receiveSamples: viewModel.networkReceiveHistory.samples,
                                sendSamples: viewModel.networkSendHistory.samples,
                                ceilingKBit: networkChartCeilingKBit,
                                language: lang
                            )
                        case .gpu:
                            GPUDetailSectionView(
                                gpu: snapshot.gpu,
                                samples: viewModel.gpuHistory.samples,
                                language: lang
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                }
                .background(Color(nsColor: .textBackgroundColor))
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    @ViewBuilder
    private func resourceDetailHeader(snapshot: SystemSnapshot) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(detailTitle(snapshot: snapshot))
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 12)

            Text(detailHardwareName(snapshot: snapshot))
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func detailTitle(snapshot: SystemSnapshot) -> String {
        let lang = viewModel.language
        switch viewModel.selectedPerformanceResource {
        case .cpu:
            return "CPU"
        case .memory:
            return PerformanceResource.memory.title(in: lang)
        case .disk:
            return "\(PerformanceResource.disk.title(in: lang)) (\(snapshot.disk.volumeName))"
        case .network:
            return snapshot.network.interfaceName == "en0" ? viewModel.tr("WLAN / Ethernet", "Wi-Fi / Ethernet") : "Ethernet"
        case .gpu:
            return "GPU 0"
        }
    }

    private func detailHardwareName(snapshot: SystemSnapshot) -> String {
        let lang = viewModel.language
        switch viewModel.selectedPerformanceResource {
        case .cpu:
            return snapshot.cpu.brandString.isEmpty ? "Apple Silicon" : snapshot.cpu.brandString
        case .memory:
            return GermanMetricFormatter.memoryGB(snapshot.memory.totalBytes, fractionDigits: 0, language: lang)
        case .disk:
            return snapshot.disk.mediaType
        case .network:
            return localizedConnectionType(snapshot.network.connectionType, in: lang)
        case .gpu:
            return snapshot.gpu.deviceName
        }
    }
}

// MARK: - Leistung Subheader Toolbar

@MainActor
private struct PerformanceSubheaderBar: View {
    @Environment(TaskManagerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var bindableVM = viewModel
        let lang = viewModel.language
        let moreOptionsTitle = viewModel.tr("Weitere Optionen", "More options")

        HStack(spacing: 10) {
            Text(SidebarSection.performance.title(in: lang))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 12)

            Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                viewModel.isNewTaskSheetPresented = true
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(0.04))
            )
            .help(viewModel.tr("Neuen Task ausführen (⌘N)", "Run new task (⌘N)"))

            Menu(moreOptionsTitle, systemImage: "ellipsis") {
                Button(viewModel.tr("Jetzt aktualisieren", "Refresh now"), systemImage: "arrow.clockwise") {
                    Task {
                        await viewModel.refreshOnce()
                    }
                }

                Divider()

                Picker(viewModel.tr("CPU-Diagrammansicht", "CPU graph view"), selection: $bindableVM.cpuGraphMode) {
                    ForEach(CPUGraphMode.allCases) { mode in
                        Text(mode.title(in: lang)).tag(mode)
                    }
                }

                Picker(viewModel.tr("Aktualisierungsgeschwindigkeit", "Update speed"), selection: $bindableVM.updateSpeed) {
                    ForEach(UpdateSpeed.allCases) { speed in
                        Text(speed.title(in: lang)).tag(speed)
                    }
                }
            }
            .labelStyle(.iconOnly)
            .menuIndicator(.hidden)
            .buttonStyle(.borderless)
            .frame(width: 28, height: 28)
            .help(moreOptionsTitle)
            .accessibilityLabel(moreOptionsTitle)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - CPU Detail Section (Overall & Multi-Core Grid)

@MainActor
private struct CPUDetailSectionView: View {
    let cpu: CPUMetrics
    let overallSamples: [Double]
    let perCoreBuffers: [MetricRingBuffer]
    let language: AppLanguage
    @Binding var graphMode: CPUGraphMode

    private var coreColumnCount: Int {
        let count = max(1, perCoreBuffers.count)
        if count >= 12 { return 4 }
        if count >= 6 { return 4 }
        if count >= 4 { return 2 }
        return 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                Text(
                    graphMode == .overall
                        ? language.text("% Auslastung", "% Utilization")
                        : language.text("Auslastung in 60 Sekunden (%)", "60 seconds utilization (%)")
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                Picker(language.text("Diagrammansicht", "Graph view"), selection: $graphMode) {
                    ForEach(CPUGraphMode.allCases) { mode in
                        Text(mode.title(in: language)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(.small)
                .labelsHidden()
                .frame(width: 270)
                .help(language.text("Zwischen Gesamtauslastung und Logischen Prozessoren wechseln", "Switch between overall utilization and logical processors"))

                Text("100%")
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Group {
                if graphMode == .overall || perCoreBuffers.isEmpty {
                    PerformanceAreaChart(
                        samples: overallSamples,
                        maxValue: 100,
                        fillColor: PerformanceResourceTheme.primaryColor(for: .cpu),
                        strokeColor: PerformanceResourceTheme.strokeColor(for: .cpu),
                        showGrid: true,
                        accessibilityChartLabel: language.text("CPU Gesamtauslastung", "CPU overall utilization"),
                        language: language
                    )
                    .frame(height: 245)
                } else {
                    let columns = Array(
                        repeating: GridItem(.flexible(minimum: 110), spacing: 8),
                        count: coreColumnCount
                    )
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(Array(perCoreBuffers.enumerated()), id: \.offset) { index, buffer in
                            let liveCorePct = index < cpu.perCoreUsagePercent.count
                                ? cpu.perCoreUsagePercent[index]
                                : (buffer.samples.last ?? 0)
                            PerformanceAreaChart(
                                samples: buffer.samples,
                                maxValue: 100,
                                fillColor: PerformanceResourceTheme.primaryColor(for: .cpu),
                                strokeColor: PerformanceResourceTheme.strokeColor(for: .cpu),
                                showGrid: true,
                                gridColumns: 6,
                                gridRows: 5,
                                lineWidth: 1.3,
                                overlayTitle: "CPU \(index)",
                                overlayValue: GermanMetricFormatter.percent(liveCorePct, language: language),
                                accessibilityChartLabel: language.text("Logischer Prozessor \(index)", "Logical processor \(index)"),
                                language: language
                            )
                            .frame(height: 92)
                        }
                    }
                }
            }
            .contextMenu {
                Menu(language.text("Diagramm ändern in", "Change graph to")) {
                    Button(CPUGraphMode.overall.title(in: language)) {
                        graphMode = .overall
                    }
                    Button(CPUGraphMode.logicalProcessors.title(in: language)) {
                        graphMode = .logicalProcessors
                    }
                }
            }

            ChartBottomAxisRow(language: language)

            Spacer().frame(height: 10)

            // Bottom Two-Column Telemetry Metadata (Screenshots 2 & 3)
            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("Auslastung", "Utilization"),
                            value: GermanMetricFormatter.percent(cpu.totalUsagePercent, language: language)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Geschwindigkeit", "Speed"),
                            value: GermanMetricFormatter.frequencyGHz(cpu.currentFrequencyGHz, language: language)
                        )
                    }

                    HStack(alignment: .top, spacing: 24) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("Prozesse", "Processes"),
                            value: "\(cpu.processCount)"
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Threads",
                            value: "\(cpu.threadCount)"
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Handles",
                            value: "\(cpu.handleOrPortCount)"
                        )
                    }

                    PrimaryTelemetryStatBlock(
                        label: language.text("Betriebszeit", "Up time"),
                        value: GermanMetricFormatter.uptime(cpu.uptimeSeconds)
                    )
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: language.text("Basisgeschwindigkeit:", "Base speed:"),
                        value: GermanMetricFormatter.frequencyGHz(cpu.baseFrequencyGHz, language: language)
                    )
                    SpecMetadataRow(
                        label: "Sockets:",
                        value: "\(cpu.sockets)"
                    )
                    SpecMetadataRow(
                        label: language.text("Kerne:", "Cores:"),
                        value: "\(cpu.physicalCores)"
                    )
                    SpecMetadataRow(
                        label: language.text("Logische Prozessoren:", "Logical processors:"),
                        value: "\(cpu.logicalCores)"
                    )
                    SpecMetadataRow(
                        label: language.text("Virtualisierung:", "Virtualization:"),
                        value: cpu.virtualizationEnabled
                            ? language.text("Aktiviert", "Enabled")
                            : language.text("Deaktiviert", "Disabled")
                    )
                    SpecMetadataRow(
                        label: language.text("L1-Cache:", "L1 cache:"),
                        value: GermanMetricFormatter.cacheSize(cpu.l1CacheBytes, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("L2-Cache:", "L2 cache:"),
                        value: GermanMetricFormatter.cacheSize(cpu.l2CacheBytes, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("L3-Cache:", "L3 cache:"),
                        value: GermanMetricFormatter.cacheSize(cpu.l3CacheBytes, language: language)
                    )
                }

                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Memory Detail Section + Windows 11 Composition Bar

@MainActor
private struct MemoryDetailSectionView: View {
    let memory: MemoryMetrics
    let samples: [Double]
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(language.text("Verwendeter Arbeitsspeicher", "Memory usage"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(GermanMetricFormatter.memoryGB(memory.totalBytes, language: language))
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            PerformanceAreaChart(
                samples: samples,
                maxValue: 100,
                fillColor: PerformanceResourceTheme.primaryColor(for: .memory),
                strokeColor: PerformanceResourceTheme.strokeColor(for: .memory),
                showGrid: true,
                accessibilityChartLabel: language.text("Arbeitsspeicherauslastung", "Memory utilization"),
                language: language
            )
            .frame(height: 215)

            ChartBottomAxisRow(language: language)

            Spacer().frame(height: 6)

            Text(language.text("Speicherzusammensetzung", "Memory composition"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)

            MemoryCompositionBar(memory: memory, language: language)
                .frame(height: 28)

            HStack(spacing: 14) {
                CompositionLegendDot(color: .indigo.opacity(0.82), title: language.text("Reserviert (Wired)", "Wired"))
                CompositionLegendDot(color: .indigo.opacity(0.50), title: language.text("App-Speicher", "App memory"))
                CompositionLegendDot(color: .purple.opacity(0.55), title: language.text("Komprimiert", "Compressed"))
                CompositionLegendDot(color: .teal.opacity(0.35), title: language.text("Im Cache", "Cached"))
            }
            .padding(.top, 2)

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("In Verwendung (Komprimiert)", "In use (Compressed)"),
                            value: "\(GermanMetricFormatter.memoryGB(memory.usedBytes, language: language)) (\(GermanMetricFormatter.memoryGB(memory.compressedBytes, language: language)))"
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Verfügbar", "Available"),
                            value: GermanMetricFormatter.memoryGB(memory.availableBytes, language: language)
                        )
                    }

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("App-Speicher", "App memory"),
                            value: GermanMetricFormatter.memoryGB(memory.appMemoryBytes, language: language)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Reserviert (Wired)", "Wired"),
                            value: GermanMetricFormatter.memoryGB(memory.wiredBytes, language: language)
                        )
                    }

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("Im Cache", "Cached"),
                            value: GermanMetricFormatter.memoryGB(memory.cachedFilesBytes, language: language)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Auslagerungsdatei (Swap)", "Swap used"),
                            value: GermanMetricFormatter.memoryMB(memory.swapUsedBytes, language: language)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: language.text("Gesamtkapazität:", "Capacity:"),
                        value: GermanMetricFormatter.memoryGB(memory.totalBytes, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("Auslastung:", "Usage:"),
                        value: GermanMetricFormatter.percent(memory.usagePercent, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("Komprimiert:", "Compressed:"),
                        value: GermanMetricFormatter.memoryGB(memory.compressedBytes, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("Formfaktor:", "Form factor:"),
                        value: "Unified Memory"
                    )
                }

                Spacer(minLength: 0)
            }
        }
    }
}

@MainActor
private struct MemoryCompositionBar: View {
    let memory: MemoryMetrics
    let language: AppLanguage

    var body: some View {
        GeometryReader { geo in
            let total = Double(max(1, memory.totalBytes))
            let wiredW = geo.size.width * CGFloat(min(1.0, Double(memory.wiredBytes) / total))
            let appW = geo.size.width * CGFloat(min(1.0, Double(memory.appMemoryBytes) / total))
            let compW = geo.size.width * CGFloat(min(1.0, Double(memory.compressedBytes) / total))
            let cacheW = geo.size.width * CGFloat(min(1.0, Double(memory.cachedFilesBytes) / total))

            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.indigo.opacity(0.82))
                    .frame(width: max(0, wiredW))
                    .help("\(language.text("Reserviert (Wired)", "Wired")): \(GermanMetricFormatter.memoryGB(memory.wiredBytes, language: language))")

                Rectangle()
                    .fill(Color.indigo.opacity(0.50))
                    .frame(width: max(0, appW))
                    .help("\(language.text("App-Speicher", "App memory")): \(GermanMetricFormatter.memoryGB(memory.appMemoryBytes, language: language))")

                Rectangle()
                    .fill(Color.purple.opacity(0.55))
                    .frame(width: max(0, compW))
                    .help("\(language.text("Komprimiert", "Compressed")): \(GermanMetricFormatter.memoryGB(memory.compressedBytes, language: language))")

                Rectangle()
                    .fill(Color.teal.opacity(0.32))
                    .frame(width: max(0, min(cacheW, max(0, geo.size.width - wiredW - appW - compW))))
                    .help("\(language.text("Im Cache", "Cached")): \(GermanMetricFormatter.memoryGB(memory.cachedFilesBytes, language: language))")

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .textBackgroundColor))
            .overlay(
                Rectangle()
                    .strokeBorder(Color.indigo.opacity(0.75), lineWidth: 1.0)
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text("Speicherzusammensetzung", "Memory composition"))
        .accessibilityValue(GermanMetricFormatter.memorySummaryGB(usedBytes: memory.usedBytes, totalBytes: memory.totalBytes, language: language))
    }
}

@MainActor
private struct CompositionLegendDot: View {
    let color: Color
    let title: String

    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Disk Detail Section

@MainActor
private struct DiskDetailSectionView: View {
    let disk: DiskMetrics
    let samples: [Double]
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(language.text("Aktive Zeit", "Active time"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("100%")
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            PerformanceAreaChart(
                samples: samples,
                maxValue: 100,
                fillColor: PerformanceResourceTheme.primaryColor(for: .disk),
                strokeColor: PerformanceResourceTheme.strokeColor(for: .disk),
                showGrid: true,
                accessibilityChartLabel: language.text("Datenträger Aktive Zeit", "Disk active time"),
                language: language
            )
            .frame(height: 235)

            ChartBottomAxisRow(language: language)

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    PrimaryTelemetryStatBlock(
                        label: language.text("Aktive Zeit", "Active time"),
                        value: GermanMetricFormatter.percent(disk.activePercent, language: language)
                    )

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("Lesegeschwindigkeit", "Read speed"),
                            value: GermanMetricFormatter.diskThroughput(disk.readBytesPerSec, language: language)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Schreibgeschwindigkeit", "Write speed"),
                            value: GermanMetricFormatter.diskThroughput(disk.writeBytesPerSec, language: language)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: language.text("Kapazität:", "Capacity:"),
                        value: GermanMetricFormatter.memoryGB(disk.capacityBytes, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("Freier Speicher:", "Free space:"),
                        value: GermanMetricFormatter.memoryGB(disk.freeBytes, language: language)
                    )
                    SpecMetadataRow(
                        label: language.text("Systemdatenträger:", "System disk:"),
                        value: language.text("Ja", "Yes")
                    )
                    SpecMetadataRow(
                        label: language.text("Typ:", "Type:"),
                        value: disk.mediaType
                    )
                }

                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Network Detail Section (Dual Series: Empfangen Solid + Senden Dashed)

@MainActor
private struct NetworkDetailSectionView: View {
    let network: NetworkMetrics
    let receiveSamples: [Double]
    let sendSamples: [Double]
    let ceilingKBit: Double
    let language: AppLanguage

    private var formattedCeilingLabel: String {
        if ceilingKBit >= 1_000 {
            let mbit = ceilingKBit / 1_000.0
            return GermanMetricFormatter.networkThroughput(mbit * 1_000_000.0, language: language)
        }
        return GermanMetricFormatter.networkKiloRate(Int(ceilingKBit), language: language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(language.text("Durchsatz", "Throughput"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formattedCeilingLabel)
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            PerformanceAreaChart(
                samples: receiveSamples,
                secondarySamples: sendSamples,
                maxValue: ceilingKBit,
                fillColor: PerformanceResourceTheme.primaryColor(for: .network),
                strokeColor: PerformanceResourceTheme.strokeColor(for: .network),
                secondaryStrokeColor: PerformanceResourceTheme.secondaryStrokeColor(for: .network),
                showGrid: true,
                accessibilityChartLabel: language.text("Netzwerkdurchsatz", "Network throughput"),
                language: language
            )
            .frame(height: 235)

            ChartBottomAxisRow(language: language)

            HStack(spacing: 18) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(PerformanceResourceTheme.strokeColor(for: .network))
                        .frame(width: 16, height: 2)
                    Text(language.text("Empfangen", "Receive"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    HStack(spacing: 2) {
                        Rectangle().fill(PerformanceResourceTheme.secondaryStrokeColor(for: .network)).frame(width: 5, height: 2)
                        Rectangle().fill(PerformanceResourceTheme.secondaryStrokeColor(for: .network)).frame(width: 5, height: 2)
                        Rectangle().fill(PerformanceResourceTheme.secondaryStrokeColor(for: .network)).frame(width: 5, height: 2)
                    }
                    Text(language.text("Senden (gestrichelt)", "Send (dashed)"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 2)

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("Senden", "Send"),
                            value: formatRate(bitsPerSec: network.sendBitsPerSec)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Empfangen", "Receive"),
                            value: formatRate(bitsPerSec: network.receiveBitsPerSec)
                        )
                    }

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("Gesamt gesendet", "Total sent"),
                            value: GermanMetricFormatter.memoryGB(network.totalSentBytes, fractionDigits: 2, language: language)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Gesamt empfangen", "Total received"),
                            value: GermanMetricFormatter.memoryGB(network.totalReceivedBytes, fractionDigits: 2, language: language)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: language.text("Adaptertyp:", "Adapter type:"),
                        value: language == .english
                            ? network.connectionType.replacingOccurrences(of: "WLAN", with: "Wi-Fi")
                            : network.connectionType
                    )
                    SpecMetadataRow(
                        label: language.text("IPv4-Adresse:", "IPv4 address:"),
                        value: network.ipv4Address
                    )
                    SpecMetadataRow(
                        label: language.text("IPv6-Adresse:", "IPv6 address:"),
                        value: network.ipv6Address
                    )
                }

                Spacer(minLength: 0)
            }
        }
    }

    private func formatRate(bitsPerSec: Double) -> String {
        if bitsPerSec >= 1_000_000 {
            return GermanMetricFormatter.networkThroughput(bitsPerSec, language: language)
        }
        let kbit = Int((bitsPerSec / 1_000.0).rounded())
        return GermanMetricFormatter.networkKiloRate(kbit, language: language)
    }
}

// MARK: - GPU Detail Section

@MainActor
private struct GPUDetailSectionView: View {
    let gpu: GPUMetrics
    let samples: [Double]
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(language.text("% Auslastung (3D / Compute)", "% Utilization (3D / Compute)"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("100%")
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            PerformanceAreaChart(
                samples: samples,
                maxValue: 100,
                fillColor: PerformanceResourceTheme.primaryColor(for: .gpu),
                strokeColor: PerformanceResourceTheme.strokeColor(for: .gpu),
                showGrid: true,
                accessibilityChartLabel: language.text("GPU Auslastung", "GPU utilization"),
                language: language
            )
            .frame(height: 235)

            ChartBottomAxisRow(language: language)

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    PrimaryTelemetryStatBlock(
                        label: language.text("Auslastung", "Utilization"),
                        value: GermanMetricFormatter.percent(gpu.utilizationPercent, language: language)
                    )

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: language.text("GPU-Speicher belegt", "GPU memory allocated"),
                            value: GermanMetricFormatter.memoryGB(gpu.allocatedBytes, fractionDigits: 2, language: language)
                        )
                        PrimaryTelemetryStatBlock(
                            label: language.text("Max. Arbeitsspeicher (Unified)", "Max working set (Unified)"),
                            value: GermanMetricFormatter.memoryGB(gpu.recommendedMaxWorkingSetBytes, fractionDigits: 1, language: language)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: language.text("GPU-Modell:", "GPU model:"),
                        value: gpu.deviceName
                    )
                    SpecMetadataRow(
                        label: language.text("Metal-Treiber:", "Metal driver:"),
                        value: gpu.metalFamilyDescription
                    )
                    SpecMetadataRow(
                        label: language.text("Speicherarchitektur:", "Memory architecture:"),
                        value: "Unified Memory"
                    )
                }

                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Shared Telemetry Building Blocks

@MainActor
private struct ChartBottomAxisRow: View {
    let language: AppLanguage

    var body: some View {
        HStack {
            Text(language.text("60 Sekunden", "60 seconds"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
            Text("0")
                .font(.system(size: 11.5))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

@MainActor
private struct PrimaryTelemetryStatBlock: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.system(size: 20, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }
}

@MainActor
private struct SpecMetadataRow: View {
    let label: String
    let value: String

    var body: some View {
        GridRow {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

// MARK: - Previews

#Preview("Leistung – CPU Gesamtauslastung") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(
        section: .performance,
        resource: .cpu,
        cpuMode: .overall
    )
    PerformancePageView()
        .environment(vm)
        .frame(width: 1020, height: 680)
}

#Preview("Leistung – Logische Prozessoren") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(
        section: .performance,
        resource: .cpu,
        cpuMode: .logicalProcessors
    )
    PerformancePageView()
        .environment(vm)
        .frame(width: 1020, height: 680)
}
