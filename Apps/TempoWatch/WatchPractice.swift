import ChessCore
import DesignSystem
import PuzzleKit
import SwiftUI

struct WatchPractice: View {
  let run: Practice
  @Environment(Trainer.self) private var trainer
  @Environment(\.isLuminanceReduced) private var dimmed
  @Environment(\.scenePhase) private var phase
  @AppStorage("haptics") private var haptics = true
  @AppStorage("hints") private var hints = true

  @State private var detent = 0
  @State private var usingCrown = false
  @State private var showOptions = false
  @State private var pendingSquare: Square?
  @State private var explain = false
  @FocusState private var focused: Bool

  private var active: Bool { phase == .active && !dimmed }

  // One stop per origin or destination. Promotion choices are handled by SessionHost.
  private var choices: [Square] {
    let selecting = run.selection == nil
    let squares = selecting ? run.legal.map(\.from) : run.moves.map(\.to)
    let white = run.puzzle.side == .white
    return Set(squares).sorted { lhs, rhs in
      if lhs.rank == rhs.rank { return white ? lhs.file < rhs.file : lhs.file > rhs.file }
      return white ? lhs.rank > rhs.rank : lhs.rank < rhs.rank
    }
  }

  var body: some View {
    Group {
      if run.finished { result } else { exercise }
    }
    .allowsHitTesting(active)
    .disabled(!active)
    .onChange(of: active, initial: true) {
      if active { run.resume() } else { run.pause() }
      focused = active && !showOptions && !run.finished
    }
    .onChange(of: showOptions) { focused = !showOptions && active && !run.finished }
    .onChange(of: run.selection) { resetCrown() }
    .onChange(of: run.session.history) { resetCrown() }
    .sheet(isPresented: $explain) { WhyMate(run: run) }
    .sheet(
      isPresented: $showOptions,
      onDismiss: {
        if let pendingSquare { choose(pendingSquare) }
        pendingSquare = nil
      }, content: { options }
    )
  }

  private var exercise: some View {
    let squares = choices
    let cursor = squares.indices.contains(detent) ? squares[detent] : squares.first
    return GeometryReader { proxy in
      // The status clock sits lower on taller cases. Reserve its row, then
      // give all remaining vertical space except the control strip to the board.
      let header = max(27, (proxy.size.height - 88) / 4)
      let edge = min(proxy.size.width, max(0, proxy.size.height - header - 34))
      VStack(spacing: 0) {
        heading.frame(height: 27).frame(height: header, alignment: .bottom)
        BoardView(
          position: run.session.position, side: run.puzzle.side, selection: run.selection,
          moves: run.moves, highlight: run.hinted,
          cursor: usingCrown ? cursor : nil, tap: choose
        )
        .frame(width: edge, height: edge)
        controls(cursor).frame(height: 34)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .ignoresSafeArea()
    .focusable()
    .focused($focused)
    .digitalCrownRotation(
      detent: $detent, from: 0, through: max(1, squares.count - 1), by: 1,
      sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: haptics,
      onChange: { _ in if active { usingCrown = true } }
    )
  }

  private var heading: some View {
    let white = run.puzzle.side == .white
    let remaining = max(1, run.puzzle.mateIn - run.session.history.count)
    let goal = trainer.text("mateIn\(remaining)")
    let side = trainer.text(white ? "whiteTurn" : "blackTurn")
    return HStack(spacing: 4) {
      if run.status == "wrong" || run.status == "illegal" {
        Label(trainer.text(run.status), systemImage: "xmark.circle")
          .foregroundStyle(.orange)
      } else if run.status == "reply" {
        Text(trainer.text("reply") + " " + run.notation)
          .foregroundStyle(Color.sprout)
      } else {
        Circle()
          .fill(white ? Color.milk : .black)
          .overlay { Circle().strokeBorder(.white, lineWidth: 1.2) }
          .frame(width: 11, height: 11)
        ViewThatFits(in: .horizontal) {
          Text(trainer.watch(white ? "white" : "black") + " · " + goal).fixedSize()
          Text(goal)
        }
      }
    }
    .font(.caption.weight(.semibold))
    .lineLimit(1)
    .minimumScaleFactor(0.65)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.leading, 20)
    .padding(.trailing, 55)
    .accessibilityElement(children: .combine)
    .accessibilityHint(side + ", " + goal)
  }

  private func controls(_ cursor: Square?) -> some View {
    HStack(spacing: 3) {
      if let selected = run.selection {
        icon("xmark", label: trainer.text("cancel")) { choose(selected) }
      } else if run.status == "wrong" || !hints {
        icon("arrow.counterclockwise", label: trainer.text("retry")) { restart() }
      } else {
        icon("lightbulb", label: trainer.text("hint")) { run.hint() }
      }
      if let cursor {
        Button {
          if usingCrown { choose(cursor) } else { usingCrown = true }
        } label: {
          HStack(spacing: 3) {
            Image(systemName: usingCrown ? "checkmark" : "digitalcrown.horizontal.arrow.clockwise")
            Text(cursor.name).monospaced()
          }
          .frame(minWidth: 53, minHeight: 28)
          .background(Color.pine, in: Capsule())
          .contentShape(Capsule())
        }
        .accessibilityLabel(usingCrown ? trainer.watch("confirm") : trainer.watch("crown"))
        .accessibilityValue(cursor.name)
        .accessibilityHint(trainer.watch("instructions"))
        .accessibilityIdentifier("crownConfirm")
      }
      icon("ellipsis", label: trainer.watch("options")) { showOptions = true }
    }
    .font(.caption.bold())
    .foregroundStyle(Color.milk)
    .buttonStyle(.plain)
    .padding(.bottom, 3)
  }

  private func icon(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol)
        .frame(width: 31, height: 31)
        .contentShape(Rectangle())
    }
    .accessibilityLabel(label)
  }

  private var options: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 6) {
          Text(trainer.text(run.puzzle.side == .white ? "whiteTurn" : "blackTurn"))
            .font(.headline)
          if hints {
            if let hint = run.session.hint, run.hinted != nil {
              let clue =
                run.session.history.isEmpty
                ? run.puzzle.hint(russian: trainer.russian) : hint.from.name + " → " + hint.to.name
              Text(clue).font(.footnote)
            } else {
              Button(trainer.text("hint")) { run.hint() }
            }
          }
          if let selected = run.selection {
            Text(trainer.watch("destinations")).font(.footnote).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 54))]) {
              ForEach(choices, id: \.self) { target in
                Button {
                  pendingSquare = target
                  showOptions = false
                } label: {
                  HStack(spacing: 2) {
                    if let captured = run.session.position[target] {
                      ChessGlyph(captured).frame(width: 20, height: 20)
                    }
                    Text(target.name).font(.body.monospaced())
                  }
                }
                .accessibilityLabel(selected.name + " → " + target.name)
              }
            }
          }
          Button(trainer.text("retry")) {
            restart()
            showOptions = false
          }
          Button(trainer.watch("save")) {
            run.pause()
            trainer.practice = nil
          }
          Text(trainer.watch("instructions")).foregroundStyle(.secondary).font(.footnote)
        }
      }
      .navigationTitle(trainer.watch("options"))
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button(trainer.text("done")) { showOptions = false }
        }
      }
    }
    .disabled(!active)
  }

  private var result: some View {
    ScrollView {
      VStack(spacing: 7) {
        Label(
          trainer.text(run.status), systemImage: run.expired ? "timer" : "checkmark.circle.fill"
        )
        .font(.headline)
        .foregroundStyle(Color.sprout)
        if run.session.solved {
          Text(run.notation).font(.title2.monospaced().bold())
          Button(trainer.text("whyMate")) { explain = true }
            .buttonStyle(.borderedProminent)
            .tint(Color.pine)
            .accessibilityIdentifier("whyMate")
        }
        Button(trainer.text("next")) {
          if let puzzle = trainer.next(in: trainer.puzzles, excluding: run.puzzle.id) {
            trainer.open(puzzle)
          }
        }
        Button(trainer.text("done")) { trainer.practice = nil }
      }
    }
  }

  private func resetCrown() {
    detent = 0
    usingCrown = false
  }

  private func choose(_ square: Square) {
    guard active else { return }
    resetCrown()
    run.tap(square)
  }

  private func restart() {
    resetCrown()
    run.retry()
  }
}

#if DEBUG
  @MainActor private func previewPractice(solved: Bool) -> some View {
    let model = Trainer.preview
    model.openDaily()
    if solved, let practice = model.practice, let move = practice.session.hint {
      practice.play(move)
    }
    return Group {
      if let run = model.practice { WatchPractice(run: run) }
    }.environment(model)
  }
  #Preview("Exercise") { previewPractice(solved: false) }
  #Preview("Mate") { previewPractice(solved: true) }
#endif
