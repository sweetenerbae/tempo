import Charts
import DesignSystem
import ProgressKit
import PuzzleKit
import SwiftUI

struct ProgressScreen: View {
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorScheme) private var scheme
  @Environment(\.locale) private var locale
  @Environment(\.dynamicTypeSize) private var size
  @State private var period = 7
  @State private var monthOffset = 0

  private var accent: Color { scheme == .dark ? .sprout : .pine }
  private var surface: Color { scheme == .dark ? .graphite : .milk }
  private var calendar: Calendar {
    var value = Calendar(identifier: .gregorian)
    value.locale = locale
    return value
  }

  private func copy(_ key: String) -> String { trainer.text(key, table: "Progress") }

  var body: some View {
    NavigationStack {
      Group {
        if trainer.attempts.isEmpty {
          ContentUnavailableView(
            copy("empty"), systemImage: "chart.bar",
            description: Text(copy("emptyDetail")))
        } else {
          let stats = trainer.summary
          ScrollView {
            VStack(alignment: .leading, spacing: 26) {
              totals(stats)
              Divider()
              trend(stats)
              Divider()
              calendarGrid(stats)
              Divider()
              themes(stats)
              Divider()
              history
            }
            .padding(20)
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(surface)
      .navigationTitle(copy("title"))
    }
    .tint(accent)
  }

  private func totals(_ stats: ProgressSummary) -> some View {
    let columns = Array(
      repeating: GridItem(.flexible(), alignment: .topLeading),
      count: size.isAccessibilitySize ? 1 : 2)
    return LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
      metric("solved", "checkmark.circle", stats.solved.formatted(.number.locale(locale)))
      metric("accuracy", "scope", percent(stats.accuracy))
      metric(
        "average", "stopwatch",
        Duration.seconds(min(stats.averageSeconds, 1e8)).formatted(.time(pattern: .minuteSecond)))
      metric("best", "flame", stats.bestStreak.formatted(.number.locale(locale)))
    }
  }

  private func metric(_ key: String, _ symbol: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Label(copy(key), systemImage: symbol).font(.subheadline).foregroundStyle(.secondary)
      Text(value).font(.system(.largeTitle, design: .rounded, weight: .semibold)).foregroundStyle(
        accent)
    }
    .accessibilityElement(children: .combine)
  }

  private struct Day: Identifiable {
    let id: Date
    let solves: Int
  }

  private func trend(_ stats: ProgressSummary) -> some View {
    let today = calendar.startOfDay(for: .now)
    let days = (1 - period...0).compactMap { offset -> Day? in
      guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
      return Day(id: date, solves: stats.byDay[Attempt.dayKey(date)] ?? 0)
    }
    let maxValue = max(1, days.map(\.solves).max() ?? 1)
    return VStack(alignment: .leading, spacing: 16) {
      Text(copy("trend")).font(.title2.bold())
      Picker(copy("period"), selection: $period) {
        ForEach([7, 30, 90], id: \.self) { value in
          Text(copy("days\(value)")).tag(value)
        }
      }
      .pickerStyle(.segmented)
      Chart(days) { day in
        BarMark(
          x: .value(copy("date"), day.id, unit: .day, calendar: calendar),
          y: .value(copy("solved"), day.solves)
        )
        .foregroundStyle(accent)
        .cornerRadius(3)
      }
      .chartYScale(domain: 0...maxValue)
      .chartYAxis {
        AxisMarks(values: Array(stride(from: 0, through: maxValue, by: max(1, maxValue / 4)))) {
          AxisGridLine()
          AxisValueLabel()
        }
      }
      .chartXAxis {
        AxisMarks(values: .stride(by: .day, count: period == 7 ? 1 : period / 5)) {
          AxisValueLabel(
            format: period == 7 ? .dateTime.weekday(.short) : .dateTime.day().month(.abbreviated))
        }
      }
      .frame(height: 170)
      .accessibilityIdentifier("activityChart")
    }
  }

  @ViewBuilder private func calendarGrid(_ stats: ProgressSummary) -> some View {
    if let target = calendar.date(byAdding: .month, value: monthOffset, to: .now),
      let start = calendar.dateInterval(of: .month, for: target)?.start,
      let days = calendar.range(of: .day, in: .month, for: target)
    {
      let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text(start, format: .dateTime.month(.wide).year()).font(.title2.bold())
          Spacer()
          monthButton(-1)
          monthButton(1).disabled(monthOffset == 0)
        }
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 7
        ) {
          ForEach(0..<7, id: \.self) { index in
            Text(
              calendar.veryShortStandaloneWeekdaySymbols[(calendar.firstWeekday - 1 + index) % 7]
            )
            .font(.caption.bold()).foregroundStyle(.secondary).accessibilityHidden(true)
          }
          ForEach(0..<leading, id: \.self) { _ in Color.clear.accessibilityHidden(true) }
          ForEach(Array(days), id: \.self) { day in
            if let date = calendar.date(byAdding: .day, value: day - 1, to: start) {
              let count = stats.byDay[Attempt.dayKey(date)] ?? 0
              Text(day, format: .number)
                .font(.subheadline.weight(count > 0 ? .bold : .regular))
                .lineLimit(1).minimumScaleFactor(0.55)
                .frame(maxWidth: .infinity, minHeight: 34)
                .foregroundStyle(count > 0 ? surface : Color.secondary)
                .background { if count > 0 { Circle().fill(accent) } }
                .accessibilityLabel(
                  date.formatted(.dateTime.locale(locale).day().month(.wide).year())
                )
                .accessibilityValue("\(copy("solved")) \(count)")
            }
          }
        }
      }
    }
  }

  private func monthButton(_ delta: Int) -> some View {
    Button {
      monthOffset += delta
    } label: {
      Image(systemName: delta < 0 ? "chevron.backward" : "chevron.forward")
        .frame(width: 44, height: 44).contentShape(Rectangle())
    }
    .accessibilityLabel(copy(delta < 0 ? "previous" : "next"))
  }

  private func percent(_ value: Double) -> String {
    value.formatted(.percent.precision(.fractionLength(0)).locale(locale))
  }

  private func themes(_ stats: ProgressSummary) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(copy("themes")).font(.title2.bold())
      Text(copy("definition")).font(.footnote).foregroundStyle(.secondary)
      ForEach(stats.themes) { theme in
        VStack(spacing: 5) {
          HStack {
            Text(trainer.text(theme.theme))
            Spacer()
            Text(percent(theme.accuracy)).bold().monospacedDigit()
          }
          ProgressView(value: theme.accuracy).tint(accent).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  private var history: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(copy("history")).font(.title2.bold())
        Spacer()
        NavigationLink(copy("all")) {
          List(trainer.attempts) { event in historyRow(event) }
            .navigationTitle(copy("history"))
        }
      }
      ForEach(trainer.attempts.prefix(5)) { event in historyRow(event) }
    }
  }

  private func historyRow(_ event: Attempt) -> some View {
    let puzzle = trainer.puzzles.first { $0.id == event.puzzleID }
    let outcome = event.isClean ? "clean" : event.solved ? "assisted" : "failed"
    return Button {
      if let puzzle { trainer.open(puzzle) }
    } label: {
      HStack(spacing: 12) {
        Image(
          systemName: event.isClean
            ? "checkmark.circle.fill"
            : event.solved ? "checkmark.circle" : "arrow.counterclockwise.circle"
        )
        .foregroundStyle(accent)
        .accessibilityLabel(copy(outcome))
        VStack(alignment: .leading, spacing: 3) {
          Text(trainer.text(event.theme)).font(.headline)
          Text(
            event.date,
            format: .dateTime.day().month().hour().minute().timeZone(.specificName(.short))
          )
          .environment(\.timeZone, event.timeZone)
          .font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Text(Duration.seconds(min(event.seconds, 1e8)), format: .time(pattern: .minuteSecond))
          .monospacedDigit()
        if puzzle != nil {
          Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.secondary)
        }
      }
      .padding(.vertical, 6)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(puzzle == nil)
    .accessibilityHint(puzzle == nil ? "" : copy("replay"))
  }
}

#Preview {
  ProgressScreen().environment(Trainer.preview)
}

#Preview("No attempts") { ProgressScreen().environment(Trainer(preview: true)) }
