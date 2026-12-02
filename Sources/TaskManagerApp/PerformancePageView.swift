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

    var body: some View {
        @Bindable var bindableVM = viewModel
        let snapshot = viewModel.latestSnapshot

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
                            metricSummary: "\(GermanMetricFormatter.percent(snapshot.cpu.totalUsagePercent)) \(GermanMetricFormatter.frequencyGHz(snapshot.cpu.currentFrequencyGHz))",
                            samples: viewModel.cpuHistory.samples,
                            maxValue: 100,
                            isSelected: viewModel.selectedPerformanceResource == .cpu,
                            action: { viewModel.selectedPerformanceResource = .cpu }
                        )

                        ResourceSidebarCard(
                            resource: .memory,
                            title: "Arbeitsspeicher",
                            metricSummary: GermanMetricFormatter.memorySummaryGB(
                                usedBytes: snapshot.memory.usedBytes,
                                totalBytes: snapshot.memory.totalBytes
                            ),
                            samples: viewModel.memoryHistory.samples,
                            maxValue: 100,
                            isSelected: viewModel.selectedPerformanceResource == .memory,
                            action: { viewModel.selectedPerformanceResource = .memory }
                        )

                        ResourceSidebarCard(
                            resource: .disk,
                            title: "Datenträger 0 (\(snapshot.disk.volumeName))",
                            subtitle: snapshot.disk.mediaType,
                            metricSummary: GermanMetricFormatter.percent(snapshot.disk.activePercent),
                            samples: viewModel.diskHistory.samples,
                            maxValue: 100,
                            isSelected: viewModel.selectedPerformanceResource == .disk,
                            action: { viewModel.selectedPerformanceResource = .disk }
                        )

                        ResourceSidebarCard(
                            resource: .network,
                            title: snapshot.network.interfaceName == "en0" ? "WLAN / Ethernet" : "Ethernet",
                            subtitle: snapshot.network.connectionType,
                            metricSummary: GermanMetricFormatter.networkSidebarSummary(
                                sendBitsPerSec: snapshot.network.sendBitsPerSec,
                                receiveBitsPerSec: snapshot.network.receiveBitsPerSec
                            ),
                            samples: viewModel.networkReceiveHistory.samples,
                            secondarySamples: viewModel.networkSendHistory.samples,
                            maxValue: networkChartCeilingKBit,
                            isSelected: viewModel.selectedPerformanceResource == .network,
                            action: { viewModel.selectedPerformanceResource = .network }
                        )

                        ResourceSidebarCard(
                            resource: .gpu,
                            title: "GPU 0",
                            subtitle: snapshot.gpu.deviceName,
                            metricSummary: "\(GermanMetricFormatter.percent(snapshot.gpu.utilizationPercent)) (\(GermanMetricFormatter.memoryGB(snapshot.gpu.allocatedBytes)))",
                            samples: viewModel.gpuHistory.samples,
                            maxValue: 100,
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
                                graphMode: $bindableVM.cpuGraphMode
                            )
                        case .memory:
                            MemoryDetailSectionView(
                                memory: snapshot.memory,
                                samples: viewModel.memoryHistory.samples
                            )
                        case .disk:
                            DiskDetailSectionView(
                                disk: snapshot.disk,
                                samples: viewModel.diskHistory.samples
                            )
                        case .network:
                            NetworkDetailSectionView(
                                network: snapshot.network,
                                receiveSamples: viewModel.networkReceiveHistory.samples,
                                sendSamples: viewModel.networkSendHistory.samples,
                                ceilingKBit: networkChartCeilingKBit
                            )
                        case .gpu:
                            GPUDetailSectionView(
                                gpu: snapshot.gpu,
                                samples: viewModel.gpuHistory.samples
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
        switch viewModel.selectedPerformanceResource {
        case .cpu:
            return "CPU"
        case .memory:
            return "Arbeitsspeicher"
        case .disk:
            return "Datenträger 0 (\(snapshot.disk.volumeName))"
        case .network:
            return snapshot.network.interfaceName == "en0" ? "WLAN / Ethernet" : "Ethernet"
        case .gpu:
            return "GPU 0"
        }
    }

    private func detailHardwareName(snapshot: SystemSnapshot) -> String {
        switch viewModel.selectedPerformanceResource {
        case .cpu:
            return snapshot.cpu.brandString.isEmpty ? "Apple Silicon" : snapshot.cpu.brandString
        case .memory:
            return GermanMetricFormatter.memoryGB(snapshot.memory.totalBytes, fractionDigits: 0)
        case .disk:
            return snapshot.disk.mediaType
        case .network:
            return snapshot.network.connectionType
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

        HStack(spacing: 10) {
            Text("Leistung")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 12)

            Button("Neuen Task ausführen", systemImage: "plus.square.on.square") {
                viewModel.isNewTaskSheetPresented = true
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(0.04))
            )
            .help("Neuen Task ausführen (⌘N)")

            Menu("Weitere Optionen", systemImage: "ellipsis") {
                Button("Jetzt aktualisieren", systemImage: "arrow.clockwise") {
                    Task {
                        await viewModel.refreshOnce()
                    }
                }

                Divider()

                Picker("CPU-Diagrammansicht", selection: $bindableVM.cpuGraphMode) {
                    ForEach(CPUGraphMode.allCases) { mode in
                        Text(mode.titleDE).tag(mode)
                    }
                }

                Picker("Aktualisierungsgeschwindigkeit", selection: $bindableVM.updateSpeed) {
                    ForEach(UpdateSpeed.allCases) { speed in
                        Text(speed.titleDE).tag(speed)
                    }
                }
            }
            .labelStyle(.iconOnly)
            .menuIndicator(.hidden)
            .buttonStyle(.borderless)
            .frame(width: 28, height: 28)
            .help("Weitere Optionen")
            .accessibilityLabel("Weitere Optionen")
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
                Text(graphMode == .overall ? "% Auslastung" : "Auslastung in 60 Sekunden (%)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                Picker("Diagrammansicht", selection: $graphMode) {
                    ForEach(CPUGraphMode.allCases) { mode in
                        Text(mode.titleDE).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(.small)
                .labelsHidden()
                .frame(width: 270)
                .help("Zwischen Gesamtauslastung und Logischen Prozessoren wechseln")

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
                        accessibilityChartLabel: "CPU Gesamtauslastung"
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
                                overlayValue: GermanMetricFormatter.percent(liveCorePct),
                                accessibilityChartLabel: "Logischer Prozessor \(index)"
                            )
                            .frame(height: 92)
                        }
                    }
                }
            }
            .contextMenu {
                Menu("Diagramm ändern in") {
                    Button("Gesamtauslastung") {
                        graphMode = .overall
                    }
                    Button("Logische Prozessoren") {
                        graphMode = .logicalProcessors
                    }
                }
            }

            ChartBottomAxisRow()

            Spacer().frame(height: 10)

            // Bottom Two-Column Telemetry Metadata (Screenshots 2 & 3)
            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "Auslastung",
                            value: GermanMetricFormatter.percent(cpu.totalUsagePercent)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Geschwindigkeit",
                            value: GermanMetricFormatter.frequencyGHz(cpu.currentFrequencyGHz)
                        )
                    }

                    HStack(alignment: .top, spacing: 24) {
                        PrimaryTelemetryStatBlock(
                            label: "Prozesse",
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
                        label: "Betriebszeit",
                        value: GermanMetricFormatter.uptime(cpu.uptimeSeconds)
                    )
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: "Basisgeschwindigkeit:",
                        value: GermanMetricFormatter.frequencyGHz(cpu.baseFrequencyGHz)
                    )
                    SpecMetadataRow(
                        label: "Sockets:",
                        value: "\(cpu.sockets)"
                    )
                    SpecMetadataRow(
                        label: "Kerne:",
                        value: "\(cpu.physicalCores)"
                    )
                    SpecMetadataRow(
                        label: "Logische Prozessoren:",
                        value: "\(cpu.logicalCores)"
                    )
                    SpecMetadataRow(
                        label: "Virtualisierung:",
                        value: cpu.virtualizationEnabled ? "Aktiviert" : "Deaktiviert"
                    )
                    SpecMetadataRow(
                        label: "L1-Cache:",
                        value: GermanMetricFormatter.cacheSize(cpu.l1CacheBytes)
                    )
                    SpecMetadataRow(
                        label: "L2-Cache:",
                        value: GermanMetricFormatter.cacheSize(cpu.l2CacheBytes)
                    )
                    SpecMetadataRow(
                        label: "L3-Cache:",
                        value: GermanMetricFormatter.cacheSize(cpu.l3CacheBytes)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Verwendeter Arbeitsspeicher")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(GermanMetricFormatter.memoryGB(memory.totalBytes))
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
                accessibilityChartLabel: "Arbeitsspeicherauslastung"
            )
            .frame(height: 215)

            ChartBottomAxisRow()

            Spacer().frame(height: 6)

            Text("Speicherzusammensetzung")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)

            MemoryCompositionBar(memory: memory)
                .frame(height: 28)

            HStack(spacing: 14) {
                CompositionLegendDot(color: .indigo.opacity(0.82), title: "Reserviert (Wired)")
                CompositionLegendDot(color: .indigo.opacity(0.50), title: "App-Speicher")
                CompositionLegendDot(color: .purple.opacity(0.55), title: "Komprimiert")
                CompositionLegendDot(color: .teal.opacity(0.35), title: "Im Cache")
            }
            .padding(.top, 2)

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "In Verwendung (Komprimiert)",
                            value: "\(GermanMetricFormatter.memoryGB(memory.usedBytes)) (\(GermanMetricFormatter.memoryGB(memory.compressedBytes)))"
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Verfügbar",
                            value: GermanMetricFormatter.memoryGB(memory.availableBytes)
                        )
                    }

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "App-Speicher",
                            value: GermanMetricFormatter.memoryGB(memory.appMemoryBytes)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Reserviert (Wired)",
                            value: GermanMetricFormatter.memoryGB(memory.wiredBytes)
                        )
                    }

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "Im Cache",
                            value: GermanMetricFormatter.memoryGB(memory.cachedFilesBytes)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Auslagerungsdatei (Swap)",
                            value: GermanMetricFormatter.memoryMB(memory.swapUsedBytes)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: "Gesamtkapazität:",
                        value: GermanMetricFormatter.memoryGB(memory.totalBytes)
                    )
                    SpecMetadataRow(
                        label: "Auslastung:",
                        value: GermanMetricFormatter.percent(memory.usagePercent)
                    )
                    SpecMetadataRow(
                        label: "Komprimiert:",
                        value: GermanMetricFormatter.memoryGB(memory.compressedBytes)
                    )
                    SpecMetadataRow(
                        label: "Formfaktor:",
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
                    .help("Reserviert (Wired): \(GermanMetricFormatter.memoryGB(memory.wiredBytes))")

                Rectangle()
                    .fill(Color.indigo.opacity(0.50))
                    .frame(width: max(0, appW))
                    .help("App-Speicher: \(GermanMetricFormatter.memoryGB(memory.appMemoryBytes))")

                Rectangle()
                    .fill(Color.purple.opacity(0.55))
                    .frame(width: max(0, compW))
                    .help("Komprimiert: \(GermanMetricFormatter.memoryGB(memory.compressedBytes))")

                Rectangle()
                    .fill(Color.teal.opacity(0.32))
                    .frame(width: max(0, min(cacheW, max(0, geo.size.width - wiredW - appW - compW))))
                    .help("Im Cache: \(GermanMetricFormatter.memoryGB(memory.cachedFilesBytes))")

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
        .accessibilityLabel("Speicherzusammensetzung")
        .accessibilityValue(GermanMetricFormatter.memorySummaryGB(usedBytes: memory.usedBytes, totalBytes: memory.totalBytes))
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

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Aktive Zeit")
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
                accessibilityChartLabel: "Datenträger Aktive Zeit"
            )
            .frame(height: 235)

            ChartBottomAxisRow()

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    PrimaryTelemetryStatBlock(
                        label: "Aktive Zeit",
                        value: GermanMetricFormatter.percent(disk.activePercent)
                    )

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "Lesegeschwindigkeit",
                            value: GermanMetricFormatter.diskThroughput(disk.readBytesPerSec)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Schreibgeschwindigkeit",
                            value: GermanMetricFormatter.diskThroughput(disk.writeBytesPerSec)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: "Kapazität:",
                        value: GermanMetricFormatter.memoryGB(disk.capacityBytes)
                    )
                    SpecMetadataRow(
                        label: "Freier Speicher:",
                        value: GermanMetricFormatter.memoryGB(disk.freeBytes)
                    )
                    SpecMetadataRow(
                        label: "Systemdatenträger:",
                        value: "Ja"
                    )
                    SpecMetadataRow(
                        label: "Typ:",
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

    private var formattedCeilingLabel: String {
        if ceilingKBit >= 1_000 {
            let mbit = ceilingKBit / 1_000.0
            return GermanMetricFormatter.networkThroughput(mbit * 1_000_000.0)
        }
        return "\(Int(ceilingKBit)) KBit/s"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Durchsatz")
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
                accessibilityChartLabel: "Netzwerkdurchsatz"
            )
            .frame(height: 235)

            ChartBottomAxisRow()

            HStack(spacing: 18) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(PerformanceResourceTheme.strokeColor(for: .network))
                        .frame(width: 16, height: 2)
                    Text("Empfangen")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    HStack(spacing: 2) {
                        Rectangle().fill(PerformanceResourceTheme.secondaryStrokeColor(for: .network)).frame(width: 5, height: 2)
                        Rectangle().fill(PerformanceResourceTheme.secondaryStrokeColor(for: .network)).frame(width: 5, height: 2)
                        Rectangle().fill(PerformanceResourceTheme.secondaryStrokeColor(for: .network)).frame(width: 5, height: 2)
                    }
                    Text("Senden (gestrichelt)")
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
                            label: "Senden",
                            value: formatRate(bitsPerSec: network.sendBitsPerSec)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Empfangen",
                            value: formatRate(bitsPerSec: network.receiveBitsPerSec)
                        )
                    }

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "Gesamt gesendet",
                            value: GermanMetricFormatter.memoryGB(network.totalSentBytes, fractionDigits: 2)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Gesamt empfangen",
                            value: GermanMetricFormatter.memoryGB(network.totalReceivedBytes, fractionDigits: 2)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: "Adaptertyp:",
                        value: network.connectionType
                    )
                    SpecMetadataRow(
                        label: "IPv4-Adresse:",
                        value: network.ipv4Address
                    )
                    SpecMetadataRow(
                        label: "IPv6-Adresse:",
                        value: network.ipv6Address
                    )
                }

                Spacer(minLength: 0)
            }
        }
    }

    private func formatRate(bitsPerSec: Double) -> String {
        if bitsPerSec >= 1_000_000 {
            return GermanMetricFormatter.networkThroughput(bitsPerSec)
        }
        let kbit = Int((bitsPerSec / 1_000.0).rounded())
        return "\(kbit) KBit/s"
    }
}

// MARK: - GPU Detail Section

@MainActor
private struct GPUDetailSectionView: View {
    let gpu: GPUMetrics
    let samples: [Double]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("% Auslastung (3D / Compute)")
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
                accessibilityChartLabel: "GPU Auslastung"
            )
            .frame(height: 235)

            ChartBottomAxisRow()

            Spacer().frame(height: 10)

            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 14) {
                    PrimaryTelemetryStatBlock(
                        label: "Auslastung",
                        value: GermanMetricFormatter.percent(gpu.utilizationPercent)
                    )

                    HStack(alignment: .top, spacing: 26) {
                        PrimaryTelemetryStatBlock(
                            label: "GPU-Speicher belegt",
                            value: GermanMetricFormatter.memoryGB(gpu.allocatedBytes, fractionDigits: 2)
                        )
                        PrimaryTelemetryStatBlock(
                            label: "Max. Arbeitsspeicher (Unified)",
                            value: GermanMetricFormatter.memoryGB(gpu.recommendedMaxWorkingSetBytes, fractionDigits: 1)
                        )
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
                    SpecMetadataRow(
                        label: "GPU-Modell:",
                        value: gpu.deviceName
                    )
                    SpecMetadataRow(
                        label: "Metal-Treiber:",
                        value: gpu.metalFamilyDescription
                    )
                    SpecMetadataRow(
                        label: "Speicherarchitektur:",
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
    var body: some View {
        HStack {
            Text("60 Sekunden")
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
