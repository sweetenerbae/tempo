import ChessCore
import DesignSystem
import PuzzleKit
import SwiftUI

struct PhonePractice: View {
  let run: Practice
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dismiss) private var dismiss
  @AppStorage("hints") private var hints = true
  @State private var explain = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          HStack {
            VStack(alignment: .leading, spacing: 6) {
              Text(trainer.text(run.puzzle.side.rawValue + "Turn"))
                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
              Text(trainer.text("mateIn\(max(1,run.puzzle.mateIn - run.session.history.count))"))
                .font(.title.bold())
            }
            Spacer()
            if run.bookmark.timed && !run.finished {
              TimelineView(.periodic(from: .now, by: 1)) { context in
                Label(String(run.remaining), systemImage: "timer")
                  .font(.title3.bold().monospacedDigit())
                  .onChange(of: context.date) { run.checkTime() }
              }
            } else {
              ChessGlyph(Piece(side: run.puzzle.side, kind: .knight))
                .frame(width: 46, height: 46)
            }
          }
          BoardView(
            position: run.session.position, side: run.puzzle.side, selection: run.selection,
            moves: run.moves, highlight: run.hinted, tap: boardAction)
          if run.finished { result } else { controls }
        }.padding(.horizontal, 18).padding(.bottom, 30)
      }
      .background(scheme == .dark ? Color.graphite : .milk)
      .navigationTitle(
        trainer.text(run.puzzle.difficulty.rawValue) + " · " + String(run.puzzle.id.suffix(3))
      )
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(trainer.text("close"), systemImage: "xmark") {
            run.pause()
            dismiss()
          }
        }
      }
    }
    .sheet(isPresented: $explain) { WhyMate(run: run) }
  }

  private var boardAction: ((Square) -> Void)? {
    if run.finished { return nil }
    return { square in run.tap(square) }
  }

  private var controls: some View {
    VStack(alignment: .leading, spacing: 18) {
      if run.status == "wrong" || run.status == "illegal" {
        Label(trainer.text(run.status), systemImage: "xmark.circle")
          .font(.headline).accessibilityIdentifier("wrong")
      } else if run.status == "hint", let hint = run.session.hint {
        Label(hint.from.name + " → " + hint.to.name, systemImage: "lightbulb.fill").font(.headline)
        if run.session.history.isEmpty { Text(run.puzzle.hint(russian: trainer.russian)) }
      } else if run.status == "reply" {
        Label(trainer.text("reply") + " · " + run.notation, systemImage: "arrow.uturn.backward")
      } else {
        Text(trainer.text(run.selection == nil ? "yourMove" : "chooseTarget")).foregroundStyle(
          .secondary)
      }
      HStack {
        if hints {
          Button {
            run.hint()
          } label: {
            Label(trainer.text("hint"), systemImage: "lightbulb")
          }
        }
        Spacer()
        Button {
          run.retry()
        } label: {
          Label(trainer.text("retry"), systemImage: "arrow.counterclockwise")
        }
      }.buttonStyle(.bordered).controlSize(.large)
    }
  }

  private var result: some View {
    VStack(spacing: 16) {
      HStack {
        Label(
          trainer.text(run.status), systemImage: run.expired ? "timer" : "checkmark.circle.fill"
        )
        .font(.title3.bold()).foregroundStyle(.tint)
        Spacer()
        Text(run.notation).font(.title3.monospaced().bold())
      }
      if run.session.solved {
        Button {
          explain = true
        } label: {
          ActionLabel(title: trainer.text("whyMate"), symbol: "arrow.up.right")
        }.accessibilityIdentifier("whyMate")
      } else {
        Button {
          trainer.open(run.puzzle, timed: true)
        } label: {
          ActionLabel(title: trainer.text("retry"), symbol: "arrow.counterclockwise")
        }
      }
      Button(trainer.text("next")) { trainer.advance(after: run) }.font(.headline)
    }
  }
}

#if DEBUG
  @MainActor private func sample(_ solved: Bool) -> some View {
    let model = Trainer.preview
    model.openDaily()
    if solved, let run = model.practice, let move = run.session.hint { run.play(move) }
    return Group {
      if let run = model.practice { PhonePractice(run: run) }
    }.environment(model)
  }
  #Preview("Solve") { sample(false) }
  #Preview("Complete") { sample(true) }
#endif
