import SwiftUI

let ink = Color(red: 10/255, green: 9/255, blue: 9/255)
private let bone = Color(red: 222/255, green: 214/255, blue: 200/255)
private let blood = Color(red: 211/255, green: 18/255, blue: 42/255)
private let dim = bone.opacity(0.73)

private func percent(_ value: Double?) -> String {
    value.map { "\(Int(($0 * 100).rounded()))%" } ?? "—"
}

private struct Iris: View {
    let value: Double?
    let number, unit: String
    var body: some View {
        ZStack {
            Canvas { context, size in
                let radius = min(size.width, size.height) / 2
                context.translateBy(x: size.width / 2, y: size.height / 2)
                for i in 0...400 {
                    let t = Double(i) / 400
                    let angle = (0.75 + 1.5 * t) * Double.pi
                    let noise = Double((i * 197 + i * i * 31) % 103) / 103
                    func point(_ r: Double) -> CGPoint {
                        CGPoint(x: radius * r * cos(angle), y: radius * r * sin(angle))
                    }
                    var ray = Path()
                    ray.move(to: point(i % 10 == 0 ? 0.53 : 0.61))
                    ray.addLine(to: point(0.76 + 0.24 * noise))
                    let color = t >= (value ?? 0) ? bone.opacity(0.21) : (t < 0.5 ? blood : bone)
                    context.stroke(ray, with: .color(color), lineWidth: 0.85)
                }
            }
            Text(number).font(.custom("Impact", fixedSize: 32))
                .minimumScaleFactor(0.6).frame(maxWidth: 70)
            Text(unit).foregroundStyle(dim).offset(y: 27)
        }.aspectRatio(1, contentMode: .fit)
    }
}

struct Face: View {
    let tile: Tile
    let r: Reading
    var gallery = false

    private func bar(_ label: String, _ amount: String, _ value: Double?) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(label).foregroundStyle(dim).truncationMode(.tail)
                Spacer(minLength: 4)
                Text(amount).fixedSize()
            }
            GeometryReader { frame in
                ZStack(alignment: .leading) {
                    Rectangle().fill(bone.opacity(0.15))
                    Rectangle().fill(blood).frame(width: frame.size.width * (value ?? 0))
                }
            }.frame(height: 3)
        }
    }

    private var memory: some View {
        Iris(value: r.memory, number: r.memory == nil ? "—" : gb(r.used), unit: "GB USED")
    }

    @ViewBuilder private var content: some View {
        switch tile {
        case .memory: memory
        case .cpu: Iris(value: r.cpu, number: percent(r.cpu), unit: "BUSY")
        case .disk: Iris(value: r.disk, number: r.disk == nil ? "—" : gb(r.free), unit: "GB FREE")
        case .overview:
            HStack(spacing: 14) {
                memory.frame(maxWidth: 126)
                VStack(spacing: 12) {
                    bar("MEMORY", percent(r.memory), r.memory)
                    bar("CPU", percent(r.cpu), r.cpu)
                    bar("DISK USED", percent(r.disk), r.disk)
                }
            }
        case .tasks:
            if r.tasks.isEmpty { Text("No readable processes") }
            else {
                VStack(spacing: 6) {
                    ForEach(0..<min(4, r.tasks.count), id: \.self) { i in
                        let task = r.tasks[i]
                        bar(task.0, size(task.1), usage(task.1, r.tasks[0].1))
                    }
                }
            }
        case .trail:
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(r.servers.map(String.init) ?? "—").font(.custom("Impact", fixedSize: 62))
                    Text("SERVERS").font(.custom("Impact", fixedSize: 22))
                }
                if r.peers.isEmpty { Text(r.servers == nil ? "Unavailable" : "No visible peers") }
                else {
                    VStack(spacing: 10) {
                        ForEach(0..<min(3, r.peers.count), id: \.self) { i in
                            let peer = r.peers[i]
                            bar(peer.0, "\(peer.1)", Double(peer.1) / Double(r.servers ?? 1))
                        }
                    }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: "drop.fill").foregroundStyle(blood)
                Text(tile.rawValue.uppercased()).font(.custom("Impact", fixedSize: 16))
                Spacer(minLength: 0)
                if tile.wide { Text("BLOOD TRAIL").foregroundStyle(dim) }
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                if tile == .memory && r.memory != nil { Text("OF \(gb(r.ram)) GB") }
                else if tile == .disk { Text("RING: USED") }
                else if tile == .tasks { Text("YOUR PROCESSES • FOOTPRINT") }
                else if tile == .trail { Text("YOUR TCP • UNIQUE IPs") }
                else { Text(gallery ? "SAMPLE" : "LIVE") }
                Spacer(minLength: 3)
                Text(r.date, style: .time)
            }.foregroundStyle(dim).font(.custom("Menlo", fixedSize: 9))
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .foregroundStyle(bone).font(.custom("Menlo", fixedSize: 11))
        .padding(12)
    }
}
