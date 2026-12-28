import ChessCore
import DesignSystem
import PuzzleKit
import SwiftUI

extension Trainer {
  func watch(_ key: String) -> String { text(key, table: "Watch") }
}

struct WatchHome: View {
  @Environment(Trainer.self) private var trainer
  @Environment(\.isLuminanceReduced) private var dimmed

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 7) {
          metrics
          if let daily = trainer.daily {
            Button {
              trainer.openDaily()
            } label: {
              HStack(spacing: 4) {
                ChessGlyph(Piece(side: daily.side, kind: .knight))
                  .frame(width: 33, height: 33)
                  .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                  Text(trainer.text("todayPuzzle"))
                    .font(.subheadline.bold())
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                  Text(trainer.text("mateIn\(daily.mateIn)"))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color.sprout)
                }
                Spacer(minLength: 0)
              }
              .multilineTextAlignment(.leading)
              .padding(.horizontal, 7).padding(.vertical, 11)
              .background(Color.pine, in: RoundedRectangle(cornerRadius: 19))
              .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("daily")
          }
          Button {
            trainer.resume()
          } label: {
            Label(trainer.text("continue"), systemImage: "play.fill").font(
              .footnote.weight(.medium)
            ).lineLimit(1).minimumScaleFactor(0.75)
          }
          .accessibilityIdentifier("resume")
          review
          NavigationLink {
            WatchPreferences()
          } label: {
            Label(trainer.watch("settings"), systemImage: "gearshape")
          }
        }
      }
      .overlay(alignment: .topLeading) {
        Text(trainer.watch("title"))
          .font(.system(.headline, design: .rounded, weight: .bold))
          .foregroundStyle(Color.sprout)
          .padding(.leading, 14)
          .offset(y: -24)
          .accessibilityAddTraits(.isHeader)
      }
    }
    .allowsHitTesting(!dimmed)
  }

  private var metrics: some View {
    let summary = trainer.summary
    let ratio = min(1, Double(summary.solvedToday) / Double(max(1, trainer.goal)))
    return HStack(spacing: 4) {
      HStack(spacing: 5) {
        Image(systemName: "flame.fill").foregroundStyle(Color.sprout)
        Text(summary.streak.formatted())
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(trainer.watch("streak"))
      .accessibilityValue(summary.streak.formatted())

      Spacer(minLength: 4)
      HStack(spacing: 6) {
        ZStack {
          Circle().stroke(Color.sprout.opacity(0.25), lineWidth: 3)
          Circle().trim(from: 0, to: ratio)
            .stroke(Color.sprout, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .rotationEffect(.degrees(-90))
          if ratio >= 1 { Image(systemName: "checkmark").font(.caption2.bold()) }
        }
        .frame(width: 20, height: 20)
        Text("\(summary.solvedToday)/\(trainer.goal)")
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(trainer.watch("goal"))
      .accessibilityValue("\(summary.solvedToday)/\(trainer.goal)")
    }
    .lineLimit(1)
    .minimumScaleFactor(0.65)
    .font(.system(.title3, design: .rounded, weight: .semibold))
    .monospacedDigit()
    .padding(.horizontal, 8)
    .padding(.vertical, 3)
  }

  private var review: some View {
    let due = trainer.reviews
    return VStack(spacing: 3) {
      Button {
        if let puzzle = due.first { trainer.open(puzzle) }
      } label: {
        Label(trainer.text("review"), systemImage: "arrow.counterclockwise")
      }
      .disabled(due.isEmpty)
      .accessibilityValue(due.count.formatted())
      if due.isEmpty {
        Text(trainer.watch("noneDue")).font(.caption2).foregroundStyle(.secondary)
      }
    }
  }
}

private struct WatchPreferences: View {
  @Environment(Trainer.self) private var trainer
  @AppStorage("beginner") private var beginner = true
  @AppStorage("haptics") private var haptics = true
  @AppStorage("hints") private var hints = true

  var body: some View {
    @Bindable var model = trainer
    List {
      Toggle(trainer.text("beginner"), isOn: $beginner)
      Toggle(trainer.text("hints"), isOn: $hints)
      Toggle(trainer.text("haptics"), isOn: $haptics)
      Picker(trainer.text("language"), selection: $model.language) {
        Text(trainer.watch("english")).tag("en")
        Text(trainer.watch("russian")).tag("ru")
      }
      .pickerStyle(.navigationLink)
      Text(trainer.watch("instructions"))
        .font(.footnote)
        .foregroundStyle(.secondary)
        .listRowBackground(Color.clear)
    }
    .navigationTitle(trainer.watch("settings"))
  }
}

#Preview("Today") { WatchHome().environment(Trainer.preview) }
#Preview("Preferences") { NavigationStack { WatchPreferences() }.environment(Trainer.preview) }
