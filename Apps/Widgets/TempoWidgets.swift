import SwiftUI
import WidgetKit

struct PracticeEntry: TimelineEntry {
  let date: Date
  let snapshot: WidgetSnapshot

  init(at date: Date, snapshot: WidgetSnapshot? = nil) {
    self.date = date
    self.snapshot = snapshot ?? .read(at: date)
  }
}

struct PracticeProvider: TimelineProvider {
  func placeholder(in context: Context) -> PracticeEntry {
    PracticeEntry(
      at: .now, snapshot: WidgetSnapshot(streak: 0, today: 0, goal: 3, solved: 0, language: "en"))
  }

  func getSnapshot(in context: Context, completion: @escaping (PracticeEntry) -> Void) {
    completion(PracticeEntry(at: .now))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PracticeEntry>) -> Void) {
    // Precompute both daily boundaries. Practice events invalidate this timeline
    // through WidgetCenter, independently of discretionary system refresh times.
    let now = Date()
    let calendar = Calendar.current
    var entries = [PracticeEntry(at: now)]
    for offset in 1...2 {
      if let date = calendar.date(byAdding: .day, value: offset, to: now) {
        entries.append(PracticeEntry(at: calendar.startOfDay(for: date)))
      }
    }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

@main
struct TempoWidgets: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TempoPractice", provider: PracticeProvider()) { entry in
      PracticeSummary(data: entry.snapshot)
        .widgetURL(URL(string: "tempo://today"))
    }
    .configurationDisplayName(Text("name", tableName: "Widgets"))
    .description(Text("description", tableName: "Widgets"))
    #if os(watchOS)
      .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryRectangular])
    #else
      .supportedFamilies([.systemSmall, .systemMedium])
    #endif
  }
}

private struct PracticeSummary: View {
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var scheme
  let data: WidgetSnapshot

  private var accent: Color {
    scheme == .dark
      ? Color(red: 0.58, green: 0.84, blue: 0.65) : Color(red: 0.10, green: 0.36, blue: 0.265)
  }

  private var background: Color {
    scheme == .dark
      ? Color(red: 0.08, green: 0.11, blue: 0.105) : Color(red: 0.96, green: 0.96, blue: 0.93)
  }

  private func label(_ key: String) -> String {
    localizedCopy(key, data.language, table: "Widgets")
  }
  private var fraction: Double { min(1, max(0, Double(data.today) / Double(max(1, data.goal)))) }
  private var progress: String { "\(data.today)/\(data.goal)" }
  private var description: String {
    "\(label("goal")) \(progress), \(label("days")) \(data.streak), \(label("total")) \(data.solved)"
  }

  var body: some View {
    content
      .lineLimit(1)
      .minimumScaleFactor(0.65)
      .monospacedDigit()
      .containerBackground(for: .widget) { background }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(description)
      .accessibilityHint(label("open"))
  }

  #if os(watchOS)
    @ViewBuilder private var content: some View {
      switch family {
      case .accessoryCircular:
        Gauge(value: fraction) {
          Image(systemName: "flame.fill")
        } currentValueLabel: {
          Text(data.streak, format: .number)
        }
        .gaugeStyle(.accessoryCircular)
        .tint(accent)
        .widgetAccentable()
      case .accessoryInline:
        Label("\(data.streak) · \(label("today")) \(progress)", systemImage: "flame.fill")
      default:
        VStack(alignment: .leading, spacing: 2) {
          HStack {
            Text(label("title")).font(.headline)
            Spacer(minLength: 4)
            Label(String(data.streak), systemImage: "flame.fill")
              .font(.subheadline.bold()).widgetAccentable()
          }
          HStack {
            Text(label("goal"))
            Spacer(minLength: 4)
            Text(progress).bold()
          }
          .font(.caption)
          ProgressView(value: fraction).tint(accent).widgetAccentable()
        }
      }
    }
  #else
    @ViewBuilder private var content: some View {
      if family == .systemMedium {
        HStack(spacing: 18) {
          ZStack {
            Circle().stroke(accent.opacity(0.14), lineWidth: 10)
            Circle().trim(from: 0, to: fraction)
              .stroke(accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
              .rotationEffect(.degrees(-90)).widgetAccentable()
            VStack(spacing: 1) {
              Text(progress).font(.title2.bold())
              Text(label("today")).font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
          }
          .aspectRatio(1, contentMode: .fit)
          .padding(6)
          VStack(alignment: .leading, spacing: 8) {
            heading
            Spacer(minLength: 0)
            metric("streak", data.streak, icon: "flame.fill")
            metric("total", data.solved, icon: "checkmark.circle.fill")
          }
          .frame(maxWidth: .infinity)
        }
      } else {
        VStack(alignment: .leading, spacing: 5) {
          heading
          Spacer(minLength: 0)
          Text(progress).font(.largeTitle.bold().width(.condensed))
            .fontDesign(.rounded)
          ProgressView(value: fraction).tint(accent).widgetAccentable()
          Spacer(minLength: 0)
          metric("streak", data.streak, icon: "flame.fill")
        }
      }
    }

    private var heading: some View {
      HStack(spacing: 5) {
        Text(label("goal")).font(.headline)
        Spacer(minLength: 0)
        Image(systemName: "arrow.up.right.circle.fill")
          .font(.title3).foregroundStyle(accent).widgetAccentable()
      }
    }

    private func metric(_ key: String, _ count: Int, icon: String) -> some View {
      HStack(spacing: 5) {
        Image(systemName: icon).foregroundStyle(accent).widgetAccentable()
        Text(label(key)).foregroundStyle(.secondary)
        Spacer(minLength: 0)
        Text(count, format: .number).fontWeight(.semibold)
      }
      .font(.subheadline)
    }
  #endif
}

#if DEBUG
  extension PracticeEntry {
    fileprivate static var empty: Self {
      Self(
        at: .now, snapshot: WidgetSnapshot(streak: 0, today: 0, goal: 3, solved: 0, language: "en"))
    }
    fileprivate static var partial: Self {
      Self(
        at: .now, snapshot: WidgetSnapshot(streak: 5, today: 2, goal: 3, solved: 47, language: "ru")
      )
    }
    fileprivate static var complete: Self {
      Self(
        at: .now, snapshot: WidgetSnapshot(streak: 6, today: 3, goal: 3, solved: 48, language: "en")
      )
    }
  }

  #if os(watchOS)
    #Preview(as: .accessoryRectangular) { TempoWidgets() } timeline: {
      PracticeEntry.empty
      PracticeEntry.partial
      PracticeEntry.complete
    }
    #Preview(as: .accessoryCircular) { TempoWidgets() } timeline: { PracticeEntry.partial }
    #Preview(as: .accessoryInline) { TempoWidgets() } timeline: { PracticeEntry.complete }
  #else
    #Preview(as: .systemSmall) { TempoWidgets() } timeline: {
      PracticeEntry.empty
      PracticeEntry.partial
    }
    #Preview(as: .systemMedium) { TempoWidgets() } timeline: {
      PracticeEntry.partial
      PracticeEntry.complete
    }
  #endif
#endif
