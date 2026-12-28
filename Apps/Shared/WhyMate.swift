import ChessCore
import DesignSystem
import MateKit
import SwiftUI

struct WhyMate: View {
  let run: Practice
  @Environment(Trainer.self) private var trainer
  @Environment(\.dismiss) private var dismiss
  @AppStorage("beginner") private var beginner = true

  @State private var flight: MateReport.Flight?

  private func pieces(_ squares: [Square]) -> String {
    squares.compactMap { square -> String? in
      guard let piece = run.session.position[square] else { return nil }
      return trainer.pieceName(piece) + " " + square.name
    }.joined(separator: ", ")
  }

  private func detail(_ key: String, _ value: String = "") -> some View {
    Text([trainer.text(key), value].filter { !$0.isEmpty }.joined(separator: " "))
      .font(.subheadline).fixedSize(horizontal: false, vertical: true)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        if let report = run.report {
          VStack(alignment: .leading, spacing: 14) {
            BoardView(
              position: run.session.position, side: run.puzzle.side,
              selection: flight?.square, report: report, guards: flight?.guards ?? [],
              tap: { square in
                flight =
                  flight?.square == square ? nil : report.flights.first { $0.square == square }
              })
            if let flight {
              Text(
                flight.square.name + " · "
                  + (flight.occupiedByDefender
                    ? trainer.text("occupied") + " " + pieces([flight.square])
                    : trainer.text("controlled") + " " + pieces(flight.guards))
              )
              .font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
            } else {
              Text(trainer.text("inspect")).font(.footnote).foregroundStyle(.secondary)
            }
            Toggle(trainer.text("beginner"), isOn: $beginner)
            Text(beginner ? trainer.text("check") : run.notation).font(.title3.bold())
              .accessibilityIdentifier("explanation")
            Text(pieces(report.checks.map(\.source)) + " → " + pieces([report.king])).font(
              .headline)
            ForEach(report.checks, id: \.source) { check in
              if report.checks.count > 1 { Text(pieces([check.source])).font(.headline) }
              if !check.guards.isEmpty { detail("guards", pieces(check.guards)) }
              if check.failedCaptures.isEmpty {
                detail("noCapture")
              } else {
                detail(
                  "unsafeCapture",
                  beginner ? "" : check.failedCaptures.map(\.uci).joined(separator: ", "))
              }
              if check.interpositions.isEmpty {
                detail("adjacent")
              } else {
                detail(
                  check.failedBlocks.isEmpty ? "noBlock" : "unsafeBlock",
                  check.interpositions.map(\.name).joined(separator: ", "))
                if !beginner && !check.failedBlocks.isEmpty {
                  Text(check.failedBlocks.map(\.uci).joined(separator: ", ")).monospaced()
                }
              }
            }
            Divider()
            Text(trainer.text("escape")).font(.headline)
            ForEach(report.flights, id: \.square) { flight in
              HStack(alignment: .firstTextBaseline) {
                Text(flight.square.name).monospaced().bold()
                if flight.occupiedByDefender {
                  detail("occupied", pieces([flight.square]))
                } else {
                  detail("controlled", pieces(flight.guards))
                }
              }
            }
            if run.session.history
              == run.puzzle.solution.enumerated().filter({ $0.offset.isMultiple(of: 2) }).map(
                \.element)
            {
              Divider()
              Text(run.puzzle.explanation(russian: trainer.russian)).font(.callout)
            }
          }.padding()
        }
      }.navigationTitle(trainer.text("whyMate"))
        #if os(iOS)
          .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
          ToolbarItem(placement: .confirmationAction) { Button(trainer.text("done")) { dismiss() } }
        }
    }
  }
}

#if DEBUG
  #Preview("Why mate") {
    let model = Trainer.preview
    let _ = model.openDaily()
    if let run = model.practice, let move = run.session.hint {
      let _ = run.play(move)
      WhyMate(run: run).environment(model)
    }
  }
#endif
