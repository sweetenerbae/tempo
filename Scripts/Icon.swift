import AppKit
import ChessCore
import DesignSystem
import SwiftUI

@main
struct Icon {
  @MainActor static func main() throws {
    let artwork = ZStack {
      Color.pine
      Circle().trim(from: 0.02, to: 0.74)
        .stroke(Color.sprout, style: .init(lineWidth: 49, lineCap: .round))
        .rotationEffect(.degrees(-40)).padding(130)
      ChessGlyph(Piece(side: .white, kind: .knight)).frame(width: 615, height: 615)
    }.frame(width: 1024, height: 1024)
    guard let cg = ImageRenderer(content: artwork).cgImage,
      let rgb = CGContext(
        data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw CocoaError(.fileWriteUnknown) }
    rgb.draw(cg, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    guard let image = rgb.makeImage(),
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    for target in ["TempoIOS", "TempoWatch"] {
      try data.write(
        to: URL(fileURLWithPath: "Apps/\(target)/Assets.xcassets/AppIcon.appiconset/Icon.png"))
    }
  }
}
