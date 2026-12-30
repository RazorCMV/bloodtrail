import Foundation

enum Tile: String, CaseIterable {
    case overview = "Overview", memory = "Memory", cpu = "CPU", disk = "Disk"
    case tasks = "Top processes", trail = "TCP trail"
    var wide: Bool { self == .overview || self == .tasks || self == .trail }
}

struct Ticks {
    let idle, total: UInt64
    func load(since old: Ticks) -> Double? {
        guard total > old.total, idle >= old.idle, idle - old.idle <= total - old.total else { return nil }
        return 1 - Double(idle - old.idle) / Double(total - old.total)
    }
}

func ticks() -> Ticks? {
    var i: UInt64 = 0, k: UInt64 = 0, u: UInt64 = 0
    return bt_cpu(&i, &k, &u) == 1 ? Ticks(idle: i, total: k + u) : nil
}

func usage(_ used: UInt64, _ total: UInt64) -> Double? {
    total == 0 ? nil : min(1, Double(used) / Double(total))
}

func gb(_ bytes: UInt64) -> String { String(format: "%.1f", Double(bytes) / 1073741824) }

/// Small programs in MB, so that none of them reads 0.0 GB.
func size(_ bytes: UInt64) -> String {
    let mb = Double(bytes) / 1048576
    return mb < 1 ? "<1 MB" : mb.rounded() < 1024 ? "\(Int(mb.rounded())) MB" : "\(gb(bytes)) GB"
}

struct Reading {
    var date = Date()
    var cpu, memory, disk: Double?
    var used: UInt64 = 0, ram: UInt64 = 0, free: UInt64 = 0, capacity: UInt64 = 0
    var tasks: [(String, UInt64)] = []
    var servers: Int?
    var peers: [(String, Int)] = []
}

func sample(since previous: Ticks?, detail: Bool, network: Bool = false) -> Reading {
    var r = Reading()
    if let previous { r.cpu = ticks()?.load(since: previous) }
    if bt_memory(&r.ram, &r.used) == 1 { r.memory = usage(r.used, r.ram) }
    if bt_disk(&r.free, &r.capacity) == 1 {
        r.disk = usage(r.capacity - min(r.capacity, r.free), r.capacity)
    }
    #if !GALLERY
    if detail { processes(&r, network: network) }
    #endif
    return r
}

#if !GALLERY
private func processes(_ r: inout Reading, network: Bool) {
    // mac.m returns nine words per process, twenty bytes per TCP endpoint.
    var rows = [UInt64](repeating: 0, count: 8192 * 9)
    let count = bt_procs(&rows, rows.count)
    guard count > 0, count <= rows.count / 9 else { return }
    var sockets = [UInt8](repeating: 0, count: 4096 * 20)
    var all = Set<Data>(), byName = [String: Set<Data>]()
    var readable = false
    for i in stride(from: 0, to: Int(count) * 9, by: 9) where rows[i+2] == getuid() {
        let name = rows[(i+7)...(i+8)].withUnsafeBytes {
            String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
        if rows[i+6] != 0 { r.tasks.append((name, rows[i+5])) }
        guard network else { continue }
        let n = bt_tcp(UInt32(rows[i]), &sockets, sockets.count)
        guard n >= 0 else { continue }
        readable = true
        for j in stride(from: 0, to: Int(n) * 20, by: 20) {
            // Count addresses once across ports, excluding loopback.
            let ip = Data(sockets[(j+4)..<(j + (sockets[j] == 4 ? 8 : 20))])
            if ip.count == 4 ? ip.first == 127 : (ip.dropLast().allSatisfy { $0 == 0 } && ip.last == 1) { continue }
            all.insert(ip)
            byName[name, default: []].insert(ip)
        }
    }
    r.tasks.sort { $0.1 > $1.1 }
    r.servers = readable ? all.count : nil
    r.peers = byName.map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }
}
#endif
