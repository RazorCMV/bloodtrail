import SwiftUI

@main struct Tests {
    @MainActor static func main() throws {
        let start = Ticks(idle: 10, total: 20)
        precondition(Ticks(idle: 40, total: 60).load(since: start) == 0.25)
        precondition(start.load(since: start) == nil)
        precondition(start.load(since: Ticks(idle: 11, total: 12)) == nil)
        precondition(usage(20, 0) == nil)
        precondition(usage(20, 10) == 1)
        precondition(usage(0, 10) == 0)
        precondition(size(31_457_280) == "30 MB" && size(1_610_612_736) == "1.5 GB" && size(1_073_700_000) == "1.0 GB" && size(9) == "<1 MB")
        precondition(Tile.allCases.count == 6)
        precondition(Set(Tile.allCases.map(\.rawValue)).count == 6)
        let before = ticks()
        Thread.sleep(forTimeInterval: 0.2)
        let data = sample(since: before, detail: true, network: true)
        precondition(sample(since: before, detail: true).servers == nil)
        precondition(data.cpu != nil && data.memory != nil && data.disk != nil)
        precondition(!data.tasks.isEmpty && data.servers != nil)
        var fixture = Reading(cpu: 0.364, memory: 0.80, disk: 0.95)
        fixture.used = 27_400_000_000
        fixture.ram = 34_359_738_368
        fixture.free = 24_500_000_000
        fixture.tasks = [("Renderer", 3_900_000_000), ("Browser", 2_500_000_000),
                         ("Studio", 1_800_000_000), ("Music", 430_000_000)]
        fixture.servers = 30
        fixture.peers = [("Browser", 15), ("Music", 7), ("Mail", 3)]
        let sheet = VStack(spacing: 12) {
            HStack(spacing: 12) {
                ForEach([Tile.memory, .cpu, .disk], id: \.self) { tile in
                    Face(tile: tile, r: fixture).frame(width: 168, height: 168).background(ink).cornerRadius(20)
                }
            }
            ForEach([Tile.overview, .tasks, .trail], id: \.self) { tile in
                Face(tile: tile, r: fixture).frame(width: 348, height: 168).background(ink).cornerRadius(20)
            }
        }.padding().background(Color.gray)
        let image = ImageRenderer(content: sheet).cgImage!
        precondition(image.width > 500 && image.height > 680)
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
            .write(to: URL(fileURLWithPath: "../../out/widgets/preview.png"))
        print("PASS: metrics, counters, desktop tiles and live collectors")
    }
}
