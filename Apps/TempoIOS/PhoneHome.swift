import ChessCore
import DesignSystem
import ProgressKit
import PuzzleKit
import SwiftUI

struct PhoneHome: View {
  @Environment(Trainer.self) private var trainer
  var body: some View {
    TabView {
      Tab(trainer.text("today"), systemImage: "sun.max.fill") { TodayScreen() }
      Tab(trainer.text("train"), systemImage: "square.grid.3x3.fill") { TrainScreen() }
      Tab(trainer.text("progress"), systemImage: "chart.bar.fill") { ProgressScreen() }
      Tab(trainer.text("settings"), systemImage: "gearshape.fill") { SettingsScreen() }
    }
    .safeAreaInset(edge: .top) {
      if trainer.demo {
        Button {
          trainer.setDemo(false)
        } label: {
          Label(trainer.text("demo"), systemImage: "xmark.circle.fill")
            .font(.caption.bold()).padding(.horizontal, 12).padding(.vertical, 5)
            .background(.thinMaterial, in: Capsule())
        }.accessibilityIdentifier("demoBanner")
      }
    }
  }
}

struct ActionLabel: View {
  var title: String
  var symbol: String
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    HStack {
      Text(title)
      Spacer()
      Image(systemName: symbol).accessibilityHidden(true)
    }
    .font(.headline)
    .padding(.horizontal, 20).padding(.vertical, 16)
    .foregroundStyle(scheme == .dark ? Color.graphite : .white)
    .background(scheme == .dark ? Color.sprout : .pine, in: RoundedRectangle(cornerRadius: 18))
  }
}

struct TodayScreen: View {
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dynamicTypeSize) private var size
  @Environment(\.locale) private var locale

  var body: some View {
    let summary = trainer.summary
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
              Text(
                Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
                  .capitalized(with: locale)
              )
              .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
              Text(trainer.text("today")).font(.largeTitle.bold())
            }
            Spacer()
            ZStack {
              Circle().stroke(.secondary.opacity(0.16), lineWidth: 6)
              Circle().trim(from: 0, to: min(1, Double(summary.solvedToday) / Double(trainer.goal)))
                .stroke(
                  scheme == .dark ? Color.sprout : Color.pine,
                  style: .init(lineWidth: 6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
              Image(systemName: summary.solvedToday >= trainer.goal ? "checkmark" : "scope")
                .font(.title2.bold()).foregroundStyle(.tint)
            }.frame(width: 54, height: 54).accessibilityHidden(true)
          }
          if trainer.bookmark != nil {
            Button {
              trainer.resume()
            } label: {
              ActionLabel(title: trainer.text("resume"), symbol: "play.fill")
            }.accessibilityIdentifier("resume")
          }
          LazyVGrid(
            columns: Array(
              repeating: GridItem(.flexible(), alignment: .topLeading),
              count: size.isAccessibilitySize ? 1 : 3), spacing: 12
          ) {
            metric("dailyGoal", "target", "\(summary.solvedToday)/\(trainer.goal)")
            metric("streak", "flame.fill", String(summary.streak))
            metric(
              "accuracy", "checkmark.seal.fill",
              summary.accuracy.formatted(.percent.precision(.fractionLength(0)).locale(locale)))
          }
          Divider()
          if let p = trainer.daily, let position = try? Position(fen: p.fen) {
            VStack(alignment: .leading, spacing: 13) {
              ViewThatFits(in: .horizontal) {
                HStack {
                  heading(p)
                  Spacer()
                  side(p)
                }
                VStack(alignment: .leading) {
                  heading(p)
                  side(p)
                }
              }
              Button {
                trainer.openDaily()
              } label: {
                VStack(spacing: 16) {
                  BoardView(position: position, side: p.side).accessibilityHidden(true)
                  ActionLabel(title: trainer.text("start"), symbol: "arrow.right")
                }.contentShape(Rectangle())
              }.buttonStyle(.plain)
                .accessibilityLabel(trainer.text("start")).accessibilityIdentifier("daily")
            }
          }
        }.padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 20)
      }
      .background(scheme == .dark ? Color.graphite : .milk)
      .toolbar(.hidden, for: .navigationBar)
    }
  }

  private func heading(_ p: Puzzle) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(trainer.text("todayPuzzle")).font(.subheadline.weight(.medium)).foregroundStyle(
        .secondary)
      Text(trainer.text("mateIn\(p.mateIn)")).font(.title2.bold())
    }.fixedSize(horizontal: true, vertical: true)
  }
  private func side(_ p: Puzzle) -> some View {
    Label {
      Text(trainer.text(p.side.rawValue + "Turn")).font(.subheadline.weight(.medium))
    } icon: {
      Circle().fill(p.side == .white ? Color.white : .black)
        .overlay(Circle().stroke(.secondary, lineWidth: 1)).frame(width: 13, height: 13)
    }.fixedSize()
  }
  private func metric(_ key: String, _ symbol: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(spacing: 5) {
        Image(systemName: symbol).foregroundStyle(.tint)
        Text(value).monospacedDigit()
      }.font(.system(.title3, design: .rounded, weight: .bold))
      Text(trainer.text(key)).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
    }.accessibilityElement(children: .combine)
  }
}

struct TrainScreen: View {
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorScheme) private var scheme
  @State private var theme: Theme?
  @State private var difficulty: Difficulty?
  private var matches: [Puzzle] {
    trainer.puzzles.filter {
      (theme == nil || theme == $0.theme) && (difficulty == nil || difficulty == $0.difficulty)
    }
  }
  var body: some View {
    NavigationStack {
      let options = matches
      let reviews = trainer.reviews
      List {
        Section {
          Picker(trainer.text("theme"), selection: $theme) {
            Text(trainer.text("all")).tag(Theme?.none)
            ForEach(Theme.allCases, id: \.self) { item in
              Text(trainer.text(item.rawValue)).tag(Optional(item))
            }
          }
          Picker(trainer.text("difficulty"), selection: $difficulty) {
            Text(trainer.text("all")).tag(Difficulty?.none)
            ForEach(Difficulty.allCases, id: \.self) { item in
              Text(trainer.text(item.rawValue)).tag(Optional(item))
            }
          }
          LabeledContent(trainer.text("count"), value: String(options.count))
        }
        Section {
          if let p = trainer.next(in: options) {
            Button {
              trainer.startSet(options, first: p, timed: false)
            } label: {
              Label(trainer.text("free"), systemImage: "play.fill")
            }
            Button {
              trainer.startSet(options, first: p, timed: true)
            } label: {
              Label(trainer.text("timed"), systemImage: "timer")
            }
          } else {
            Text(trainer.text("noMatches")).foregroundStyle(.secondary)
          }
        } header: {
          Text(trainer.text("practice"))
        }
        Section {
          if reviews.isEmpty { Text(trainer.text("noReviews")).foregroundStyle(.secondary) }
          ForEach(reviews) { p in
            Button {
              trainer.startSet(reviews, first: p, timed: false)
            } label: {
              HStack {
                Image(systemName: "arrow.counterclockwise")
                Text(trainer.text(p.theme.rawValue))
                Spacer()
                Text(p.id.suffix(3)).monospacedDigit().foregroundStyle(.secondary)
              }
            }
          }
        } header: {
          Text(trainer.text("review"))
        }
      }.scrollContentBackground(.hidden).background(scheme == .dark ? Color.graphite : .milk)
        .navigationTitle(trainer.text("train"))
    }
  }
}

#Preview("Today") { TodayScreen().environment(Trainer.preview) }
#Preview("Train") { TrainScreen().environment(Trainer.preview) }
