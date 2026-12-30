import SwiftUI
import WidgetKit

extension Reading: TimelineEntry {}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Reading { Reading() }

    func getSnapshot(in context: Context, completion: @escaping (Reading) -> Void) {
        let start = ticks()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.35) {
            completion(sample(since: start, detail: false))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Reading>) -> Void) {
        getSnapshot(in: context) { reading in
            completion(Timeline(entries: [reading], policy: .after(reading.date.addingTimeInterval(900))))
        }
    }
}

protocol TrailGauge: Widget { var tile: Tile { get } }

extension TrailGauge {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "io.github.bloodtrail.widgets.\(tile.rawValue)", provider: Provider()) { data in
            Face(tile: tile, r: data, gallery: true).containerBackground(for: .widget) { ink }
        }
        .configurationDisplayName("Blood Trail · \(tile.rawValue)")
        .description("A timestamped system snapshot. Open Blood Trail Widgets for live readings.")
        .supportedFamilies(tile.wide ? [.systemMedium] : [.systemSmall])
        .contentMarginsDisabled()
    }
}

struct OverviewGauge: TrailGauge { let tile = Tile.overview }
struct CPUGauge: TrailGauge { let tile = Tile.cpu }
struct RAMGauge: TrailGauge { let tile = Tile.memory }
struct DiskGauge: TrailGauge { let tile = Tile.disk }

@main struct Gallery: WidgetBundle {
    var body: some Widget {
        OverviewGauge()
        CPUGauge()
        RAMGauge()
        DiskGauge()
    }
}
