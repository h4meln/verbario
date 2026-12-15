import SwiftUI
import WidgetKit

private let group = "group.it.verbario.verbario"

struct Leaf: TimelineEntry {
    let date: Date
    let word: String
    let definition: String
    static let sample = Leaf(date: Date(), word: "Meriggio", definition: "Le ore attorno a mezzogiorno, quando il sole è alto.")
}

struct Provider: TimelineProvider {
    private struct Schedule: Decodable { let first: [Int]; let pool: [Int] }
    private struct Word: Decodable { let w: String; let d: String }

    func placeholder(in context: Context) -> Leaf { .sample }
    func getSnapshot(in context: Context, completion: @escaping (Leaf) -> Void) {
        completion(entries().first ?? .sample)
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Leaf>) -> Void) {
        let pages = entries()
        completion(Timeline(entries: pages, policy: .after(Calendar.current.date(byAdding: .day, value: 1, to: pages.last?.date ?? Date()) ?? Date().addingTimeInterval(86400))))
    }

    private func entries() -> [Leaf] {
        let now = Date()
        let prompt = Leaf(date: now, word: "Verbario", definition: "Apri l’almanacco per iniziare la tua raccolta.")
        guard let defaults = UserDefaults(suiteName: group), defaults.object(forKey: "seed") != nil else { return [prompt] }
        let decoder = JSONDecoder()
        func resource(_ name: String) throws -> Data {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "lexicon") else { throw CocoaError(.fileNoSuchFile) }
            return try Data(contentsOf: url)
        }
        guard let schedule = try? decoder.decode(Schedule.self, from: resource("calendar")),
              let index = try? decoder.decode([String].self, from: resource("index")) else { return [prompt] }
        let seed = defaults.integer(forKey: "seed"), anchor = defaults.integer(forKey: "anchor")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let total = schedule.first.count + schedule.pool.count
        guard total > 0 else { return [prompt] }
        return (0..<8).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let civil = utc.date(from: calendar.dateComponents([.year, .month, .day], from: date)) else { return nil }
            let day = Int(floor(civil.timeIntervalSince1970 / 86400))
            let elapsed = ((day-anchor) % total + total) % total
            let early = elapsed < schedule.first.count
            let list = early ? schedule.first : schedule.pool
            var id = list[(seed + (early ? elapsed : elapsed - schedule.first.count)) % list.count]
            if day == defaults.integer(forKey: "day"), let saved = defaults.string(forKey: "word"), index[id] != saved,
               let corrected = index.firstIndex(of: saved) { id = corrected }
            guard let page = try? decoder.decode([Word].self, from: resource("part-\(id/256)")), id%256 < page.count else { return nil }
            let word = page[id%256]
            return Leaf(date: offset == 0 ? now : date, word: word.w.prefix(1).uppercased()+word.w.dropFirst(), definition: word.d)
        }
    }
}

struct LeafView: View {
    let entry: Leaf
    let green = Color(red: 0.14, green: 0.30, blue: 0.25)
    var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.date.formatted(Date.FormatStyle().weekday(.abbreviated).day().month(.wide).locale(Locale(identifier: "it_IT"))).uppercased())
                .font(.caption2.weight(.bold)).tracking(1).lineLimit(1)
            Text(entry.word).font(.system(size: 30, weight: .regular, design: .serif)).minimumScaleFactor(0.65).lineLimit(1)
            Text(entry.definition).font(.footnote).lineLimit(3)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).foregroundColor(Color(red: 0.98, green: 0.97, blue: 0.90))
    }
    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) { content.containerBackground(green, for: .widget) }
        else { content.padding().background(green) }
    }
}

@main
struct VerbarioWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VerbarioAlmanacco", provider: Provider()) { entry in LeafView(entry: entry) }
            .configurationDisplayName("Verbario").description("La data e la parola del tuo almanacco.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
