import SwiftUI
import WidgetKit

private let kAppGroupId = "group.com.hikuzawa.hongoyomi"

struct HongoyomiEntry: TimelineEntry {
    let date: Date
    let monthLabel: String
    let monthCompletedCount: Int
    let yearCompletedCount: Int
    let totalBooks: Int
    let readingCount: Int
    let currentTitle: String
    let currentAuthor: String
    let currentReadingDays: Int
    let latestCompletedTitle: String
    let latestCompletedDate: String
}

struct HongoyomiProvider: TimelineProvider {
    func placeholder(in context: Context) -> HongoyomiEntry {
        HongoyomiEntry(
            date: Date(),
            monthLabel: "12月",
            monthCompletedCount: 4,
            yearCompletedCount: 28,
            totalBooks: 42,
            readingCount: 2,
            currentTitle: "海辺のカフカ",
            currentAuthor: "村上 春樹",
            currentReadingDays: 5,
            latestCompletedTitle: "コンビニ人間",
            latestCompletedDate: "12/20"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (HongoyomiEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HongoyomiEntry>) -> Void) {
        let entry = loadEntry()
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 6, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func loadEntry() -> HongoyomiEntry {
        let defaults = UserDefaults(suiteName: kAppGroupId)
        let month = Calendar.current.component(.month, from: Date())
        return HongoyomiEntry(
            date: Date(),
            monthLabel: defaults?.string(forKey: "monthLabel") ?? "\(month)月",
            monthCompletedCount: defaults?.integer(forKey: "monthCompletedCount") ?? 0,
            yearCompletedCount: defaults?.integer(forKey: "yearCompletedCount") ?? 0,
            totalBooks: defaults?.integer(forKey: "totalBooks") ?? 0,
            readingCount: defaults?.integer(forKey: "readingCount") ?? 0,
            currentTitle: defaults?.string(forKey: "currentTitle") ?? "",
            currentAuthor: defaults?.string(forKey: "currentAuthor") ?? "",
            currentReadingDays: defaults?.integer(forKey: "currentReadingDays") ?? 0,
            latestCompletedTitle: defaults?.string(forKey: "latestCompletedTitle") ?? "",
            latestCompletedDate: defaults?.string(forKey: "latestCompletedDate") ?? ""
        )
    }
}

private extension Color {
    static let hongoyomiPaper = Color(red: 0.953, green: 0.941, blue: 0.910)
    static let hongoyomiSurface = Color(red: 0.984, green: 0.980, blue: 0.965)
    static let hongoyomiInk = Color(red: 0.141, green: 0.137, blue: 0.122)
    static let hongoyomiMuted = Color(red: 0.463, green: 0.443, blue: 0.408)
    static let hongoyomiLine = Color(red: 0.851, green: 0.831, blue: 0.784)
    static let hongoyomiForest = Color(red: 0.161, green: 0.294, blue: 0.251)
    static let hongoyomiForestSoft = Color(red: 0.863, green: 0.894, blue: 0.875)
    static let hongoyomiClay = Color(red: 0.718, green: 0.357, blue: 0.239)
}

private struct BookmarkRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.26))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct SmallHongoyomiView: View {
    let entry: HongoyomiEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                BookmarkRibbon()
                    .fill(Color.hongoyomiClay)
                    .frame(width: 9, height: 12)
                Text("本ごよみ")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.hongoyomiInk)
                Spacer()
                Text(entry.monthLabel)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.hongoyomiMuted)
            }

            Spacer(minLength: 2)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(entry.monthCompletedCount)")
                    .font(.system(size: 38, weight: .semibold, design: .serif))
                    .foregroundColor(.hongoyomiClay)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text("回読了")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.hongoyomiMuted)
            }

            Spacer(minLength: 2)

            Text(entry.currentTitle.isEmpty ? "蔵書 \(entry.totalBooks)冊" : entry.currentTitle)
                .font(.system(size: 11.5, weight: .semibold, design: .serif))
                .foregroundColor(.hongoyomiForest)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Color.hongoyomiPaper)
    }
}

struct MediumHongoyomiView: View {
    let entry: HongoyomiEntry

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    BookmarkRibbon()
                        .fill(Color.hongoyomiClay)
                        .frame(width: 9, height: 12)
                    Text("\(entry.monthLabel)の読了")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.hongoyomiMuted)
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(entry.monthCompletedCount)")
                        .font(.system(size: 36, weight: .semibold, design: .serif))
                        .foregroundColor(.hongoyomiClay)
                        .lineLimit(1)
                    Text("回")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.hongoyomiMuted)
                }

                Spacer(minLength: 2)

                Text("年間 \(entry.yearCompletedCount)回 · 蔵書 \(entry.totalBooks)冊")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.hongoyomiForest)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.hongoyomiForestSoft)
                    .clipShape(Capsule())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 5) {
                Text(entry.currentTitle.isEmpty ? "LATEST FINISHED" : "NOW READING")
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(1.2)
                    .foregroundColor(.hongoyomiClay)

                Text(
                    entry.currentTitle.isEmpty
                        ? (entry.latestCompletedTitle.isEmpty ? "読書記録を追加しましょう" : entry.latestCompletedTitle)
                        : entry.currentTitle
                )
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .foregroundColor(.hongoyomiInk)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

                Spacer(minLength: 2)

                Text(
                    entry.currentTitle.isEmpty
                        ? (entry.latestCompletedDate.isEmpty ? "本棚から1冊はじめましょう" : "\(entry.latestCompletedDate) 読了")
                        : (entry.currentAuthor.isEmpty ? "\(entry.currentReadingDays)日目" : "\(entry.currentReadingDays)日目 · \(entry.currentAuthor)")
                )
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.hongoyomiMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            }
            .padding(12)
            .frame(maxWidth: 168, maxHeight: .infinity, alignment: .leading)
            .background(Color.hongoyomiSurface)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.hongoyomiLine, lineWidth: 1)
            )
            .cornerRadius(12)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.hongoyomiPaper)
    }
}

struct HongoyomiWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: HongoyomiEntry

    var body: some View {
        switch family {
        case .systemMedium:
            MediumHongoyomiView(entry: entry)
        default:
            SmallHongoyomiView(entry: entry)
        }
    }
}

@main
struct HongoyomiWidget: Widget {
    let kind: String = "HongoyomiWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HongoyomiProvider()) { entry in
            HongoyomiWidgetEntryView(entry: entry)
                .containerBackground(Color.hongoyomiPaper, for: .widget)
        }
        .configurationDisplayName("本ごよみ")
        .description("今月の読了回数といま読んでいる本を、静かな和紙のデザインでホーム画面に表示します。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
