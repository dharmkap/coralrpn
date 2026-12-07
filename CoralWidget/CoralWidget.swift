import WidgetKit
import SwiftUI

/// Shows the last result Coral calculated. The app writes it to the shared App Group
/// (CoralApp/Services/WidgetBridge.swift); these IDs and keys must match that file.
private enum Shared {
    static let appGroupID = "group.com.coralrpn.calculator"
    static let kind = "CoralLastResult"
}

struct LastResultEntry: TimelineEntry {
    let date: Date
    let result: String?
    let expression: String?
    let calculatedAt: Date?

    static let sample = LastResultEntry(date: .now, result: "(15π + 8)/10", expression: "3*pi/2 + 4/5", calculatedAt: .now)

    static func current() -> LastResultEntry {
        let d = UserDefaults(suiteName: Shared.appGroupID)
        return LastResultEntry(date: .now,
                               result: d?.string(forKey: "lastResult"),
                               expression: d?.string(forKey: "lastExpression"),
                               calculatedAt: d?.object(forKey: "lastUpdated") as? Date)
    }
}

struct LastResultProvider: TimelineProvider {
    func placeholder(in context: Context) -> LastResultEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (LastResultEntry) -> Void) {
        let entry = LastResultEntry.current()
        completion(context.isPreview && entry.result == nil ? .sample : entry)
    }

    // The app reloads this timeline whenever it records a result, so no scheduled refresh is needed.
    func getTimeline(in context: Context, completion: @escaping (Timeline<LastResultEntry>) -> Void) {
        completion(Timeline(entries: [.current()], policy: .never))
    }
}

struct LastResultView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LastResultEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Coral", systemImage: "function")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let result = entry.result {
                if family == .systemMedium, let expression = entry.expression {
                    Text(expression)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(result)
                    .font(.system(family == .systemSmall ? .title2 : .title, design: .monospaced).weight(.semibold))
                    .minimumScaleFactor(0.4)
                    .lineLimit(2)
                if let at = entry.calculatedAt {
                    Text(at, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("Your last result will appear here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct CoralWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Shared.kind, provider: LastResultProvider()) { entry in
            LastResultView(entry: entry)
        }
        .configurationDisplayName("Last Result")
        .description("The most recent result from Coral. Tap to open the calculator.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    CoralWidget()
} timeline: {
    LastResultEntry.sample
}
