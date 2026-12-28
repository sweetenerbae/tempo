import ChessCore
import SwiftUI

/// Original 48-unit silhouettes. The contrasting perimeter keeps dark pieces visible on dark squares.
public struct ChessGlyph: View {
  private let piece: Piece
  public init(_ piece: Piece) { self.piece = piece }

  public var body: some View {
    Canvas { context, size in
      let scale = min(size.width, size.height) / 48
      context.translateBy(x: (size.width - 48 * scale) / 2, y: (size.height - 48 * scale) / 2)
      context.scaleBy(x: scale, y: scale)
      let ink = Color(red: 0.075, green: 0.115, blue: 0.11)
      let ivory = Color(red: 1, green: 0.99, blue: 0.93)
      let white = piece.side == .white
      let edge = GraphicsContext.Shading.color(white ? ink : ivory)
      let body = GraphicsContext.Shading.color(white ? ivory : ink)
      func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
      func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { point($0.0, $0.1) })
        return path
      }
      func fill(_ shape: Path) {
        context.fill(shape, with: body)
        context.stroke(
          shape, with: edge,
          style: StrokeStyle(lineWidth: white ? 2.2 : 1.4, lineCap: .round, lineJoin: .round))
      }
      func detail(_ points: [(CGFloat, CGFloat)], width: CGFloat = 2) {
        context.stroke(
          polygon(points), with: edge,
          style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
      }
      func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
      }
      var p = Path()
      switch piece.kind {
      case .pawn:
        p.move(to: point(12, 36))
        p.addQuadCurve(to: point(20, 23), control: point(19, 31))
        p.addArc(
          center: point(24, 16), radius: 8.3, startAngle: .degrees(120), endAngle: .degrees(420),
          clockwise: false)
        p.addQuadCurve(to: point(36, 36), control: point(29, 31))
      case .rook:
        p = polygon([
          (11, 36), (15, 30), (15, 19), (10, 15), (10, 7), (16, 7), (16, 12), (21, 12), (21, 7),
          (27, 7), (27, 12), (32, 12), (32, 7), (38, 7), (38, 15), (33, 19), (33, 30), (37, 36),
        ])
      case .bishop:
        p.move(to: point(11, 36))
        p.addLine(to: point(17, 30))
        p.addCurve(to: point(24, 7), control1: point(6, 23), control2: point(17, 14))
        p.addCurve(to: point(31, 30), control1: point(31, 14), control2: point(42, 23))
        p.addLine(to: point(37, 36))
      case .knight:
        p = polygon([
          (11, 36), (15, 30), (22, 25), (24, 20), (13, 26), (8, 23), (10, 18), (18, 10), (17, 5),
          (23, 8), (30, 5), (29, 10),
        ])
        p.addCurve(to: point(37, 36), control1: point(39, 14), control2: point(40, 26))
      case .queen:
        p = polygon([
          (11, 36), (15, 30), (8, 12), (18, 21), (24, 7), (30, 21), (40, 12), (33, 30), (37, 36),
        ])
      case .king:
        p.move(to: point(11, 36))
        p.addLine(to: point(15, 30))
        p.addCurve(to: point(24, 18), control1: point(-1, 15), control2: point(17, 10))
        p.addCurve(to: point(33, 30), control1: point(31, 10), control2: point(49, 15))
        p.addLine(to: point(37, 36))
        let cross = polygon([(24, 4), (24, 18), (24, 9), (19, 9), (29, 9)])
        for (color, width) in [(edge, 6.0), (body, 3.0)] {
          context.stroke(cross, with: color, style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
      }
      p.closeSubpath()
      fill(p)
      switch piece.kind {
      case .knight:
        context.fill(dot(18.5, 15, 1.8), with: edge)
        detail([(28, 17), (29, 24), (24, 30)])
      case .queen:
        for (x, y) in [(8.0, 11.0), (24, 7), (40, 11)] { fill(dot(x, y, 2.7)) }
      case .bishop:
        detail([(30, 14), (23, 22)], width: 2.8)
        fill(dot(24, 6, 2.5))
      case .king: detail([(24, 18), (24, 25)])
      case .rook: detail([(15, 19), (33, 19)])
      case .pawn: break
      }
      if piece.kind != .knight && piece.kind != .pawn { detail([(16, 30), (32, 30)]) }
      let inset: CGFloat = piece.kind == .pawn ? 10 : 8
      fill(
        Path(
          roundedRect: CGRect(x: inset, y: 35, width: 48 - inset * 2, height: 6.5), cornerRadius: 2)
      )
    }.accessibilityHidden(true)
  }
}
