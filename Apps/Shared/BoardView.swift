import ChessCore
import DesignSystem
import MateKit
import SwiftUI

/// Disabled destinations must retain board contrast and the opponent's silhouette.
private struct SquareButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(configuration.isPressed ? 0.83 : 1)
  }
}

struct BoardView: View {
  let position: Position
  let side: Side
  var selection: Square? = nil
  var moves: [Move] = []
  var highlight: Square? = nil
  var cursor: Square? = nil
  var report: MateReport? = nil
  var guards: [Square] = []
  var tap: ((Square) -> Void)? = nil
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityReduceMotion) private var reduced
  @AppStorage("board") private var palette = "sage"
  #if os(watchOS)
    @AppStorage("coordinates") private var coordinates = false
  #else
    @AppStorage("coordinates") private var coordinates = true
  #endif

  nonisolated private func column(_ s: Square) -> Int { side == .white ? s.file : 7 - s.file }
  nonisolated private func row(_ s: Square) -> Int { side == .white ? 7 - s.rank : s.rank }

  var body: some View {
    GeometryReader { geo in
      let unit = min(geo.size.width, geo.size.height) / 8
      ZStack(alignment: .topLeading) {
        ForEach(Square.all, id: \.self) { s in
          tile(s, unit)
            .frame(width: unit, height: unit)
            .offset(x: CGFloat(column(s)) * unit, y: CGFloat(row(s)) * unit)
            .accessibilitySortPriority(Double(64 - row(s) * 8 - column(s)))
        }
        if let report {
          Canvas { context, _ in
            func center(_ s: Square) -> CGPoint {
              CGPoint(x: (CGFloat(column(s)) + 0.5) * unit, y: (CGFloat(row(s)) + 0.5) * unit)
            }
            for check in report.checks {
              var ray = Path()
              ray.move(to: center(check.source))
              ray.addLine(to: center(report.king))
              context.stroke(
                ray, with: .color(.orange.opacity(0.9)),
                style: StrokeStyle(
                  lineWidth: unit * 0.08, lineCap: .round, dash: [unit * 0.09, unit * 0.15]))
            }
          }.allowsHitTesting(false)
        }
      }
      .frame(width: unit * 8, height: unit * 8, alignment: .topLeading)
      .clipShape(RoundedRectangle(cornerRadius: unit * 0.25, style: .continuous))
      .animation(reduced ? nil : .easeOut(duration: 0.12), value: selection)
    }.aspectRatio(1, contentMode: .fit)
  }

  private func tile(_ s: Square, _ u: CGFloat) -> some View {
    let light = (s.file + s.rank) % 2 == 1
    let color = (BoardStyle(rawValue: palette) ?? .sage).tile(
      light: light, contrast: contrast == .increased)
    let piece = position[s]
    let target = moves.contains { $0.to == s }
    let marked = report?.checks.contains { $0.source == s } == true
    let flight = report?.flights.contains { $0.square == s } == true
    let action =
      report != nil
      ? "inspect"
      : target ? "move" : (selection == s || piece?.side != position.turn ? "cancel" : "select")
    let available =
      report == nil ? (target || selection != nil || piece?.side == position.turn) : flight
    let name = piece.map { trainer.pieceName($0) } ?? trainer.text("empty")
    let label = [
      s.name, name, target ? trainer.text("destination") : nil,
      selection == s ? trainer.text("selected") : nil,
      marked ? trainer.text("attacker") : nil, flight ? trainer.text("escape") : nil,
    ].compactMap { $0 }.joined(separator: ", ")
    let face = ZStack {
      color
      if s == selection || s == highlight { Color.yellow.opacity(0.55) }
      if marked || s == report?.king { Color.orange.opacity(0.65) }
      if let piece { ChessGlyph(piece) }
      if target {
        if piece != nil {
          Circle().strokeBorder(.black.opacity(0.55), lineWidth: u * 0.09)
        } else {
          Circle().fill(.black.opacity(0.42)).frame(width: u * 0.29, height: u * 0.29)
        }
      }
      if guards.contains(s) {
        Circle().strokeBorder(.yellow, lineWidth: u * 0.075)
      }
      if flight {
        Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
          .foregroundStyle(.white, Color.pine).font(.system(size: u * 0.38, weight: .bold))
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
      }
      if s == selection || marked || s == report?.king || cursor == s || highlight == s {
        Rectangle().strokeBorder(cursor == s ? Color.white : .graphite, lineWidth: u * 0.075)
          .padding(u * 0.035)
      }
      if coordinates {
        let font = Font.system(size: u * 0.20, weight: .bold, design: .rounded)
        if column(s) == 0 {
          Text(String(s.rank + 1)).font(font).padding(u * 0.035).frame(
            maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        if row(s) == 7 {
          Text(String(s.name.prefix(1))).font(font).padding(u * 0.035).frame(
            maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
      }
    }.foregroundStyle(light ? Color.graphite : .white).contentShape(Rectangle())
    return Group {
      if let tap {
        Button {
          tap(s)
        } label: {
          face
        }
        .buttonStyle(SquareButtonStyle())
        .accessibilityLabel(label)
        .accessibilityHint(available ? trainer.text(action) : "")
        .disabled(!available)
        .accessibilityAction(named: Text(trainer.text(action))) { tap(s) }
        .accessibilityIdentifier("square-" + s.name)
      } else {
        face.accessibilityElement(children: .ignore).accessibilityLabel(label)
      }
    }
  }
}

extension Trainer {
  func pieceName(_ piece: Piece) -> String { text(piece.side.rawValue + "." + piece.kind.rawValue) }
}
