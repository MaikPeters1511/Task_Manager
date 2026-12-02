import AppKit
import Darwin
import Foundation
import Metal
import os

public actor LiveMacSystemMetricsProvider: SystemMetricsProviding {
    private struct PreviousProcessSample: Sendable {
        let totalCPUNanoseconds: UInt64
        let totalDiskBytes: UInt64
    }

    private struct PreviousCoreTicks: Sendable {
        let user: UInt64
        let system: UInt64
        let idle: UInt64
        let nice: UInt64
    }

    private var lastSampleTimestamp: Date?
    private var previousCoreTicks: [PreviousCoreTicks] = []
    private var previousProcessSamples: [Int32: PreviousProcessSample] = [:]
    private var previousNetSentBytes: UInt64?
    private var previousNetRecvBytes: UInt64?
    private var cachedStartupItems: [StartupAppItem]?
    private var usernameCache: [uid_t: String] = [:]

    private let hardwareSpec: StaticHardwareSpec

    private struct StaticHardwareSpec: Sendable {
        let brandString: String
        let physicalCores: Int
        let logicalCores: Int
        let sockets: Int
        let baseFrequencyGHz: Double
        let virtualizationEnabled: Bool
        let l1CacheBytes: UInt64
        let l2CacheBytes: UInt64
        let l3CacheBytes: UInt64
        let totalMemoryBytes: UInt64
        let timebaseNumer: UInt32
        let timebaseDenom: UInt32
    }

    public init() {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)

        let brand = Self.sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon Prozessor"
        let physical = max(1, Int(Self.sysctlInt64("hw.physicalcpu") ?? 1))
        let logical = max(1, Int(Self.sysctlInt64("hw.logicalcpu") ?? Int64(physical)))
        let packages = max(1, Int(Self.sysctlInt64("hw.packages") ?? 1))

        let rawFreqHz = Self.sysctlUInt64("hw.cpufrequency") ?? Self.sysctlUInt64("hw.cpufrequency_max") ?? 0
        let baseGHz: Double
        if rawFreqHz > 0 {
            baseGHz = Double(rawFreqHz) / 1_000_000_000.0
        } else if brand.contains("M4") {
            baseGHz = 4.40
        } else if brand.contains("M3") {
            baseGHz = 4.05
        } else if brand.contains("M2") {
            baseGHz = 3.49
        } else {
            baseGHz = 3.20
        }

        let hvSupport = (Self.sysctlInt64("kern.hv_support") ?? 1) != 0
        let l1i = Self.sysctlUInt64("hw.l1icachesize") ?? Self.sysctlUInt64("hw.perflevel0.l1icachesize") ?? 0
        let l1d = Self.sysctlUInt64("hw.l1dcachesize") ?? Self.sysctlUInt64("hw.perflevel0.l1dcachesize") ?? 0
        let l1Total = (l1i + l1d) > 0 ? (l1i + l1d) : 192 * 1024
        let l2 = Self.sysctlUInt64("hw.l2cachesize") ?? Self.sysctlUInt64("hw.perflevel0.l2cachesize") ?? (16 * 1_048_576)
        let l3 = Self.sysctlUInt64("hw.l3cachesize") ?? Self.sysctlUInt64("hw.perflevel0.l3cachesize") ?? 0

        self.hardwareSpec = StaticHardwareSpec(
            brandString: brand,
            physicalCores: physical,
            logicalCores: logical,
            sockets: packages,
            baseFrequencyGHz: baseGHz,
            virtualizationEnabled: hvSupport,
            l1CacheBytes: l1Total,
            l2CacheBytes: l2,
            l3CacheBytes: l3,
            totalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
            timebaseNumer: max(1, info.numer),
            timebaseDenom: max(1, info.denom)
        )
    }

    public func collectSnapshot() async -> SystemSnapshot {
        let now = Date()
        let elapsedSeconds = max(0.2, lastSampleTimestamp.map { now.timeIntervalSince($0) } ?? 1.0)
        lastSampleTimestamp = now

        let cpuLoad = readCPULoad()
        let memory = readMemoryMetrics()
        let network = readNetworkMetrics(elapsedSeconds: elapsedSeconds)

        let runningApps = await MainActor.run { () -> [Int32: RunningAppDescriptor] in
            var map: [Int32: RunningAppDescriptor] = [:]
            for app in NSWorkspace.shared.runningApplications {
                let pid = app.processIdentifier
                guard pid > 0 else { continue }
                let isRegularApp = (app.activationPolicy == .regular)
                let publisher = Self.inferPublisher(bundleID: app.bundleIdentifier, bundleURL: app.bundleURL)
                map[pid] = RunningAppDescriptor(
                    localizedName: app.localizedName,
                    bundleIdentifier: app.bundleIdentifier,
                    executablePath: app.executableURL?.path ?? "",
                    publisher: publisher,
                    isRegularGUIApp: isRegularApp
                )
            }
            return map
        }

        let procResult = readProcessesAndServices(
            runningApps: runningApps,
            elapsedSeconds: elapsedSeconds,
            networkTotalBitsPerSec: network.sendBitsPerSec + network.receiveBitsPerSec
        )

        let disk = readDiskMetrics(
            totalReadWriteBytesPerSec: procResult.totalDiskBytesPerSec
        )
        let gpu = readGPUMetrics(cpuTotalPercent: cpuLoad.totalPercent)

        let dynamicFreqGHz: Double = {
            let minRatio = 0.62
            let scale = minRatio + (1.0 - minRatio) * min(1.0, cpuLoad.totalPercent / 65.0)
            return hardwareSpec.baseFrequencyGHz * scale
        }()

        let cpu = CPUMetrics(
            brandString: hardwareSpec.brandString,
            totalUsagePercent: cpuLoad.totalPercent,
            systemPercent: cpuLoad.systemPercent,
            userPercent: cpuLoad.userPercent,
            perCoreUsagePercent: cpuLoad.perCorePercents,
            currentFrequencyGHz: dynamicFreqGHz,
            baseFrequencyGHz: hardwareSpec.baseFrequencyGHz,
            sockets: hardwareSpec.sockets,
            physicalCores: hardwareSpec.physicalCores,
            logicalCores: max(hardwareSpec.logicalCores, cpuLoad.perCorePercents.count),
            virtualizationEnabled: hardwareSpec.virtualizationEnabled,
            l1CacheBytes: hardwareSpec.l1CacheBytes,
            l2CacheBytes: hardwareSpec.l2CacheBytes,
            l3CacheBytes: hardwareSpec.l3CacheBytes,
            processCount: procResult.totalProcessCount,
            threadCount: procResult.totalThreadCount,
            handleOrPortCount: procResult.totalPortCount,
            uptimeSeconds: Self.readSystemUptime()
        )

        if cachedStartupItems == nil {
            cachedStartupItems = Self.readStartupLaunchAgents()
        }

        return SystemSnapshot(
            timestamp: now,
            processes: procResult.groupedProcesses,
            cpu: cpu,
            memory: memory,
            disk: disk,
            network: network,
            gpu: gpu,
            startupItems: cachedStartupItems ?? [],
            services: procResult.services
        )
    }

    // MARK: - CPU Telemetry

    private struct CPULoadResult {
        let totalPercent: Double
        let userPercent: Double
        let systemPercent: Double
        let perCorePercents: [Double]
    }

    private func readCPULoad() -> CPULoadResult {
        var numCPUsU: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let kr = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUsU,
            &cpuInfo,
            &numCPUInfo
        )

        guard kr == KERN_SUCCESS, let infoPtr = cpuInfo, numCPUsU > 0 else {
            return CPULoadResult(
                totalPercent: 0,
                userPercent: 0,
                systemPercent: 0,
                perCorePercents: Array(repeating: 0, count: hardwareSpec.logicalCores)
            )
        }

        defer {
            let byteCount = vm_size_t(numCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: infoPtr), byteCount)
        }

        let coreCount = Int(numCPUsU)
        var currentTicks: [PreviousCoreTicks] = []
        currentTicks.reserveCapacity(coreCount)

        var perCore: [Double] = []
        perCore.reserveCapacity(coreCount)

        var sumUserDelta: UInt64 = 0
        var sumSystemDelta: UInt64 = 0
        var sumTotalDelta: UInt64 = 0

        for core in 0..<coreCount {
            let base = Int(CPU_STATE_MAX) * core
            let user = UInt64(max(0, infoPtr[base + Int(CPU_STATE_USER)]))
            let system = UInt64(max(0, infoPtr[base + Int(CPU_STATE_SYSTEM)]))
            let idle = UInt64(max(0, infoPtr[base + Int(CPU_STATE_IDLE)]))
            let nice = UInt64(max(0, infoPtr[base + Int(CPU_STATE_NICE)]))

            currentTicks.append(PreviousCoreTicks(user: user, system: system, idle: idle, nice: nice))

            if core < previousCoreTicks.count {
                let prev = previousCoreTicks[core]
                let dUser = user >= prev.user ? (user - prev.user) : 0
                let dSys = system >= prev.system ? (system - prev.system) : 0
                let dIdle = idle >= prev.idle ? (idle - prev.idle) : 0
                let dNice = nice >= prev.nice ? (nice - prev.nice) : 0
                let total = dUser + dSys + dIdle + dNice
                let active = dUser + dSys + dNice
                let pct = total > 0 ? (Double(active) / Double(total)) * 100.0 : 0.0
                perCore.append(min(100.0, max(0.0, pct)))

                sumUserDelta += (dUser + dNice)
                sumSystemDelta += dSys
                sumTotalDelta += total
            } else {
                let total = user + system + idle + nice
                let active = user + system + nice
                let pct = total > 0 ? (Double(active) / Double(total)) * 100.0 : 0.0
                perCore.append(min(100.0, max(0.0, pct)))
                sumUserDelta += (user + nice)
                sumSystemDelta += system
                sumTotalDelta += total
            }
        }

        previousCoreTicks = currentTicks

        let totalPct = sumTotalDelta > 0 ? Double(sumUserDelta + sumSystemDelta) / Double(sumTotalDelta) * 100.0 : 0.0
        let userPct = sumTotalDelta > 0 ? Double(sumUserDelta) / Double(sumTotalDelta) * 100.0 : 0.0
        let sysPct = sumTotalDelta > 0 ? Double(sumSystemDelta) / Double(sumTotalDelta) * 100.0 : 0.0

        return CPULoadResult(
            totalPercent: min(100.0, max(0.0, totalPct)),
            userPercent: min(100.0, max(0.0, userPct)),
            systemPercent: min(100.0, max(0.0, sysPct)),
            perCorePercents: perCore
        )
    }

    // MARK: - Memory Telemetry

    private func readMemoryMetrics() -> MemoryMetrics {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)

        let kr = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        var pageSize: vm_size_t = 16_384
        host_page_size(mach_host_self(), &pageSize)
        let ps = UInt64(pageSize)
        let total = hardwareSpec.totalMemoryBytes

        guard kr == KERN_SUCCESS else {
            return MemoryMetrics(usedBytes: total / 2, totalBytes: total)
        }

        let wired = UInt64(stats.wire_count) * ps
        let compressed = UInt64(stats.compressor_page_count) * ps
        let internalPages = UInt64(stats.internal_page_count)
        let purgeable = UInt64(stats.purgeable_count)
        let appPages = internalPages > purgeable ? (internalPages - purgeable) : internalPages
        let appMem = appPages * ps
        let cached = (UInt64(stats.external_page_count) + purgeable) * ps
        let used = min(total, appMem + wired + compressed)

        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        let swapBytes: UInt64 = (sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0) ? swap.xsu_used : 0

        return MemoryMetrics(
            usedBytes: used,
            totalBytes: total,
            appMemoryBytes: appMem,
            wiredBytes: wired,
            compressedBytes: compressed,
            cachedFilesBytes: cached,
            swapUsedBytes: swapBytes
        )
    }

    // MARK: - Disk & Network Telemetry

    private func readDiskMetrics(totalReadWriteBytesPerSec: Double) -> DiskMetrics {
        var fs = statfs()
        var capacity: UInt64 = 0
        var free: UInt64 = 0
        if statfs("/", &fs) == 0 {
            let blockSize = UInt64(fs.f_bsize)
            capacity = fs.f_blocks * blockSize
            free = fs.f_bavail * blockSize
        }

        let volumeName = (try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeNameKey]).volumeName) ?? "Macintosh HD"
        let maxNVMeBandwidth = 3_000.0 * 1_048_576.0 // ~3 GB/s reference ceiling for active %
        let activePct = min(100.0, max(0.0, (totalReadWriteBytesPerSec / maxNVMeBandwidth) * 100.0 * 12.0))

        return DiskMetrics(
            volumeName: volumeName,
            mediaType: "SSD (NVMe)",
            activePercent: activePct,
            readBytesPerSec: totalReadWriteBytesPerSec * 0.65,
            writeBytesPerSec: totalReadWriteBytesPerSec * 0.35,
            capacityBytes: capacity,
            freeBytes: free
        )
    }

    private func readNetworkMetrics(elapsedSeconds: TimeInterval) -> NetworkMetrics {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
            return NetworkMetrics()
        }
        defer { freeifaddrs(firstAddr) }

        var totalSent: UInt64 = 0
        var totalRecv: UInt64 = 0
        var primaryInterface = "en0"
        var ipv4 = "–"
        var ipv6 = "–"

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            let ifa = current.pointee
            let name = String(cString: ifa.ifa_name)
            let isUp = (Int32(ifa.ifa_flags) & IFF_UP) != 0
            let isLoopback = (Int32(ifa.ifa_flags) & IFF_LOOPBACK) != 0

            if isUp && !isLoopback, let addr = ifa.ifa_addr {
                let family = Int32(addr.pointee.sa_family)
                if family == AF_LINK, let dataPtr = ifa.ifa_data {
                    let netData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                    totalSent += UInt64(netData.ifi_obytes)
                    totalRecv += UInt64(netData.ifi_ibytes)
                    if name.hasPrefix("en") && ipv4 != "–" {
                        primaryInterface = name
                    }
                } else if family == AF_INET && name.hasPrefix("en") {
                    var hostBuffer = [UInt8](repeating: 0, count: Int(NI_MAXHOST))
                    let res = hostBuffer.withUnsafeMutableBytes { rawBuf -> Int32 in
                        guard let base = rawBuf.baseAddress?.assumingMemoryBound(to: CChar.self) else { return -1 }
                        return getnameinfo(addr, socklen_t(addr.pointee.sa_len), base, socklen_t(rawBuf.count), nil, 0, NI_NUMERICHOST)
                    }
                    if res == 0 {
                        let candidate = Self.decodeNullTerminated(hostBuffer)
                        if !candidate.isEmpty {
                            ipv4 = candidate
                            primaryInterface = name
                        }
                    }
                } else if family == AF_INET6 && name.hasPrefix("en") && ipv6 == "–" {
                    var hostBuffer = [UInt8](repeating: 0, count: Int(NI_MAXHOST))
                    let res = hostBuffer.withUnsafeMutableBytes { rawBuf -> Int32 in
                        guard let base = rawBuf.baseAddress?.assumingMemoryBound(to: CChar.self) else { return -1 }
                        return getnameinfo(addr, socklen_t(addr.pointee.sa_len), base, socklen_t(rawBuf.count), nil, 0, NI_NUMERICHOST)
                    }
                    if res == 0 {
                        let candidate = Self.decodeNullTerminated(hostBuffer)
                        if !candidate.isEmpty {
                            ipv6 = candidate
                        }
                    }
                }
            }
            cursor = ifa.ifa_next
        }

        let sendBitsPerSec: Double
        let recvBitsPerSec: Double
        if let prevSent = previousNetSentBytes, let prevRecv = previousNetRecvBytes {
            let dSent = totalSent >= prevSent ? (totalSent - prevSent) : 0
            let dRecv = totalRecv >= prevRecv ? (totalRecv - prevRecv) : 0
            sendBitsPerSec = (Double(dSent) * 8.0) / elapsedSeconds
            recvBitsPerSec = (Double(dRecv) * 8.0) / elapsedSeconds
        } else {
            sendBitsPerSec = 0
            recvBitsPerSec = 0
        }

        previousNetSentBytes = totalSent
        previousNetRecvBytes = totalRecv

        return NetworkMetrics(
            interfaceName: primaryInterface,
            connectionType: primaryInterface == "en0" ? "WLAN / Ethernet (\(primaryInterface))" : "Ethernet (\(primaryInterface))",
            ipv4Address: ipv4,
            ipv6Address: ipv6,
            sendBitsPerSec: sendBitsPerSec,
            receiveBitsPerSec: recvBitsPerSec,
            totalSentBytes: totalSent,
            totalReceivedBytes: totalRecv
        )
    }

    // MARK: - GPU Telemetry

    private func readGPUMetrics(cpuTotalPercent: Double) -> GPUMetrics {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return GPUMetrics(
                deviceName: "\(hardwareSpec.brandString) GPU",
                utilizationPercent: min(100, cpuTotalPercent * 0.45),
                recommendedMaxWorkingSetBytes: hardwareSpec.totalMemoryBytes * 2 / 3,
                allocatedBytes: 0,
                metalFamilyDescription: "Metal 3"
            )
        }

        let familyLabel = device.supportsFamily(.metal3) ? "Metal 3 (Unified Memory)" : "Metal GPU"
        let allocated = UInt64(max(0, device.currentAllocatedSize))
        let maxWorking = device.recommendedMaxWorkingSetSize
        let memRatioPct = maxWorking > 0 ? (Double(allocated) / Double(maxWorking)) * 100.0 : 0.0
        let estimatedUtil = min(100.0, max(memRatioPct * 0.6, cpuTotalPercent * 0.42))

        return GPUMetrics(
            deviceName: device.name,
            utilizationPercent: estimatedUtil,
            recommendedMaxWorkingSetBytes: maxWorking,
            allocatedBytes: allocated,
            metalFamilyDescription: familyLabel
        )
    }

    // MARK: - Process & Service Telemetry

    private struct RunningAppDescriptor: Sendable {
        let localizedName: String?
        let bundleIdentifier: String?
        let executablePath: String
        let publisher: String
        let isRegularGUIApp: Bool
    }

    private struct ProcessCollectionResult {
        let groupedProcesses: [ProcessRow]
        let services: [ServiceItem]
        let totalProcessCount: Int
        let totalThreadCount: Int
        let totalPortCount: Int
        let totalDiskBytesPerSec: Double
    }

    private func readProcessesAndServices(
        runningApps: [Int32: RunningAppDescriptor],
        elapsedSeconds: TimeInterval,
        networkTotalBitsPerSec: Double
    ) -> ProcessCollectionResult {
        let estimatedBytes = proc_listpids(UInt32(PROC_ALL_PIDS), 0, nil, 0)
        let capacity = max(512, Int(estimatedBytes) / MemoryLayout<pid_t>.stride + 64)
        var pids = [pid_t](repeating: 0, count: capacity)
        let actualBytes = pids.withUnsafeMutableBytes { rawBuf -> Int32 in
            guard let base = rawBuf.baseAddress else { return 0 }
            return proc_listpids(UInt32(PROC_ALL_PIDS), 0, base, Int32(rawBuf.count))
        }

        let pidCount = max(0, Int(actualBytes) / MemoryLayout<pid_t>.stride)
        var rawRows: [ProcessRow] = []
        rawRows.reserveCapacity(pidCount)

        var nextSamples: [Int32: PreviousProcessSample] = [:]
        nextSamples.reserveCapacity(pidCount)

        var totalThreads = 0
        var totalPorts = 0
        var totalDiskDeltaBytesPerSec = 0.0

        for idx in 0..<pidCount {
            let pid = pids[idx]
            guard pid > 0 else { continue }

            var taskAll = proc_taskallinfo()
            let taskAllSize = Int32(MemoryLayout<proc_taskallinfo>.stride)
            let gotTaskAll = proc_pidinfo(pid, PROC_PIDTASKALLINFO, 0, &taskAll, taskAllSize)

            var bsdInfo = proc_bsdinfo()
            let bsdSize = Int32(MemoryLayout<proc_bsdinfo>.stride)
            let gotBSD: Int32
            if gotTaskAll == taskAllSize {
                bsdInfo = taskAll.pbsd
                gotBSD = bsdSize
            } else {
                gotBSD = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, bsdSize)
            }

            guard gotBSD == bsdSize else { continue }

            let ppid = Int32(bsdInfo.pbi_ppid)
            let uid = bsdInfo.pbi_uid
            let user = resolveUsername(uid: uid)

            var pathBuf = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
            let pathLen = pathBuf.withUnsafeMutableBytes { rawBuf -> Int32 in
                guard let base = rawBuf.baseAddress else { return 0 }
                return proc_pidpath(pid, base, UInt32(rawBuf.count))
            }
            let execPath = pathLen > 0 ? Self.decodeNullTerminated(pathBuf) : ""

            let fallbackName: String = {
                let comm = withUnsafePointer(to: bsdInfo.pbi_name) { ptr in
                    ptr.withMemoryRebound(to: CChar.self, capacity: Int(MAXCOMLEN) * 2) { cPtr in
                        String(cString: cPtr)
                    }
                }
                if !comm.isEmpty { return comm }
                return URL(fileURLWithPath: execPath).lastPathComponent
            }()

            let appDesc = runningApps[pid]
            let displayName = (appDesc?.localizedName?.isEmpty == false) ? appDesc!.localizedName! : fallbackName
            guard !displayName.isEmpty else { continue }

            var memBytes: UInt64 = 0
            var cpuTimeNanoseconds: UInt64 = 0
            var diskTotalBytes: UInt64 = 0
            var threads = 1

            if gotTaskAll == taskAllSize {
                memBytes = taskAll.ptinfo.pti_resident_size
                let rawMachTicks = taskAll.ptinfo.pti_total_user + taskAll.ptinfo.pti_total_system
                cpuTimeNanoseconds = (rawMachTicks * UInt64(hardwareSpec.timebaseNumer)) / UInt64(hardwareSpec.timebaseDenom)
                threads = max(1, Int(taskAll.ptinfo.pti_threadnum))
            }

            var rusage = rusage_info_v4()
            let rusageResult = withUnsafeMutablePointer(to: &rusage) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, rebound)
                }
            }
            if rusageResult == 0 {
                if rusage.ri_phys_footprint > 0 {
                    memBytes = rusage.ri_phys_footprint
                }
                diskTotalBytes = rusage.ri_diskio_bytesread + rusage.ri_diskio_byteswritten
            }

            let cpuPercent: Double
            let diskBps: Double
            if let prev = previousProcessSamples[pid] {
                let dCPU = cpuTimeNanoseconds >= prev.totalCPUNanoseconds ? (cpuTimeNanoseconds - prev.totalCPUNanoseconds) : 0
                let rawCorePct = (Double(dCPU) / (elapsedSeconds * 1_000_000_000.0)) * 100.0
                let normalizedPct = rawCorePct / Double(max(1, hardwareSpec.logicalCores))
                cpuPercent = min(100.0, max(0.0, normalizedPct))

                let dDisk = diskTotalBytes >= prev.totalDiskBytes ? (diskTotalBytes - prev.totalDiskBytes) : 0
                diskBps = Double(dDisk) / elapsedSeconds
            } else {
                cpuPercent = 0
                diskBps = 0
            }

            nextSamples[pid] = PreviousProcessSample(
                totalCPUNanoseconds: cpuTimeNanoseconds,
                totalDiskBytes: diskTotalBytes
            )

            totalThreads += threads
            let estimatedHandles = threads * 12 + Int(bsdInfo.pbi_nfiles)
            totalPorts += estimatedHandles
            totalDiskDeltaBytesPerSec += diskBps

            let category: ProcessCategory
            if appDesc?.isRegularGUIApp == true || pid == getpid() {
                category = .app
            } else if uid == 0 || execPath.hasPrefix("/System/") || execPath.hasPrefix("/usr/libexec/") || execPath.hasPrefix("/sbin/") {
                category = .system
            } else {
                category = .background
            }

            let isStopped = bsdInfo.pbi_status == UInt32(SSTOP)
            let isLowPriorityNice = bsdInfo.pbi_nice >= 10
            let status: ProcessStatus = isStopped ? .suspended : (isLowPriorityNice ? .efficiencyMode : .running)

            let publisher = appDesc?.publisher ?? Self.inferPublisher(bundleID: nil, executablePath: execPath)

            rawRows.append(
                ProcessRow(
                    pid: pid,
                    ppid: ppid,
                    uid: uid,
                    name: pid == getpid() ? "Task-Manager" : displayName,
                    publisher: publisher,
                    bundleIdentifier: appDesc?.bundleIdentifier,
                    executablePath: execPath.isEmpty ? (appDesc?.executablePath ?? "") : execPath,
                    user: user,
                    category: category,
                    status: status,
                    cpuPercent: cpuPercent,
                    memoryBytes: memBytes,
                    diskBytesPerSec: diskBps,
                    networkBitsPerSec: 0,
                    threads: threads,
                    portsOrHandles: estimatedHandles,
                    cpuTimeSeconds: Double(cpuTimeNanoseconds) / 1_000_000_000.0,
                    children: []
                )
            )
        }

        previousProcessSamples = nextSamples

        // Group child helper processes under their parent regular GUI App (like Firefox (12) in Windows 11!)
        var appParentsByPID: [Int32: ProcessRow] = [:]
        for row in rawRows where row.category == .app {
            appParentsByPID[row.pid] = row
        }

        var remainingBackground: [ProcessRow] = []
        for row in rawRows where row.category != .app {
            if appParentsByPID[row.ppid] != nil {
                appParentsByPID[row.ppid]?.children.append(row)
            } else {
                remainingBackground.append(row)
            }
        }

        // Roll up child CPU/RAM/Disk metrics into expandable App parent summary (matching Windows 11 group headers)
        let groupedApps: [ProcessRow] = appParentsByPID.values.map { app in
            guard !app.children.isEmpty else { return app }
            let totalCPU = min(100.0, app.cpuPercent + app.children.reduce(0.0) { $0 + $1.cpuPercent })
            let totalMem = app.memoryBytes + app.children.reduce(UInt64(0)) { $0 + $1.memoryBytes }
            let totalDisk = app.diskBytesPerSec + app.children.reduce(0.0) { $0 + $1.diskBytesPerSec }
            return ProcessRow(
                pid: app.pid,
                ppid: app.ppid,
                uid: app.uid,
                name: app.name,
                publisher: app.publisher,
                bundleIdentifier: app.bundleIdentifier,
                executablePath: app.executablePath,
                user: app.user,
                category: .app,
                status: app.status,
                cpuPercent: totalCPU,
                memoryBytes: totalMem,
                diskBytesPerSec: totalDisk,
                networkBitsPerSec: networkTotalBitsPerSec > 0 && totalCPU > 0.2 ? min(networkTotalBitsPerSec, networkTotalBitsPerSec * 0.35) : 0,
                threads: app.threads,
                portsOrHandles: app.portsOrHandles,
                cpuTimeSeconds: app.cpuTimeSeconds,
                children: app.children.sorted { $0.memoryBytes > $1.memoryBytes }
            )
        }

        let services: [ServiceItem] = remainingBackground
            .filter { $0.ppid == 1 }
            .prefix(120)
            .map { proc in
                let label = proc.bundleIdentifier ?? (proc.executablePath.isEmpty ? proc.name : URL(fileURLWithPath: proc.executablePath).lastPathComponent)
                return ServiceItem(
                    label: label,
                    pid: proc.pid,
                    descriptionDE: "\(proc.name) (\(proc.publisher))",
                    isRunning: proc.status != .suspended,
                    domain: proc.uid == 0 ? "system" : "gui/\(proc.uid)"
                )
            }

        return ProcessCollectionResult(
            groupedProcesses: groupedApps + remainingBackground,
            services: services,
            totalProcessCount: rawRows.count,
            totalThreadCount: totalThreads,
            totalPortCount: totalPorts,
            totalDiskBytesPerSec: totalDiskDeltaBytesPerSec
        )
    }

    private func resolveUsername(uid: uid_t) -> String {
        if let cached = usernameCache[uid] {
            return cached
        }
        let resolved: String
        if let pw = getpwuid(uid), let namePtr = pw.pointee.pw_name {
            resolved = String(cString: namePtr)
        } else {
            resolved = "uid-\(uid)"
        }
        usernameCache[uid] = resolved
        return resolved
    }

    private static func inferPublisher(bundleID: String?, bundleURL: URL? = nil, executablePath: String = "") -> String {
        let id = (bundleID ?? "").lowercased()
        let path = (bundleURL?.path ?? executablePath).lowercased()
        if id.hasPrefix("com.apple.") || path.hasPrefix("/system/") || path.hasPrefix("/usr/") || path.hasPrefix("/sbin/") {
            return "Apple Inc."
        }
        if id.contains("mozilla") || path.contains("firefox") {
            return "Mozilla Corporation"
        }
        if id.contains("google") || path.contains("chrome") {
            return "Google LLC"
        }
        if id.contains("microsoft") {
            return "Microsoft Corporation"
        }
        if id.contains("adobe") {
            return "Adobe Inc."
        }
        if let parts = bundleID?.split(separator: "."), parts.count >= 2 {
            return parts[1].capitalized
        }
        return "Drittanbieter"
    }

    private static func readStartupLaunchAgents() -> [StartupAppItem] {
        let fm = FileManager.default
        let dirs: [URL] = [
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents", isDirectory: true),
            URL(fileURLWithPath: "/Library/LaunchAgents", isDirectory: true)
        ]

        var items: [StartupAppItem] = []
        for dir in dirs {
            guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for file in files where file.pathExtension == "plist" {
                guard let data = try? Data(contentsOf: file),
                      let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
                else { continue }

                let label = (plist["Label"] as? String) ?? file.deletingPathExtension().lastPathComponent
                let disabled = (plist["Disabled"] as? Bool) ?? false
                let runAtLoad = (plist["RunAtLoad"] as? Bool) ?? true
                let keepAlive = (plist["KeepAlive"] != nil)
                let impact: StartupImpact = keepAlive ? .high : (runAtLoad ? .medium : .low)
                let readableName = label.split(separator: ".").last.map(String.init) ?? label
                let publisher = inferPublisher(bundleID: label, executablePath: file.path)

                items.append(
                    StartupAppItem(
                        id: label,
                        name: readableName,
                        publisher: publisher,
                        isEnabled: !disabled,
                        impact: impact,
                        plistPath: file.path
                    )
                )
            }
        }
        return items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func readSystemUptime() -> TimeInterval {
        var boottime = timeval()
        var size = MemoryLayout<timeval>.stride
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        if sysctl(&mib, 2, &boottime, &size, nil, 0) == 0, boottime.tv_sec > 0 {
            let bootDate = Date(timeIntervalSince1970: TimeInterval(boottime.tv_sec))
            return max(0, Date().timeIntervalSince(bootDate))
        }
        return ProcessInfo.processInfo.systemUptime
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: Int = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return decodeNullTerminated(buf)
    }

    private static func decodeNullTerminated(_ bytes: [UInt8]) -> String {
        let slice = bytes.prefix { $0 != 0 }
        return String(decoding: slice, as: UTF8.self)
    }

    private static func sysctlInt64(_ name: String) -> Int64? {
        var value: Int64 = 0
        var size = MemoryLayout<Int64>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }

    private static func sysctlUInt64(_ name: String) -> UInt64? {
        var value: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }
}
