import SwiftUI

public enum BoardStyle: String, CaseIterable {
  case sage, sand, slate

  public func tile(light: Bool, contrast: Bool) -> Color {
    if contrast { return light ? .white : Color(white: 0.32) }
    switch self {
    case .sage:
      return light
        ? Color(red: 0.91, green: 0.92, blue: 0.84) : Color(red: 0.47, green: 0.61, blue: 0.52)
    case .sand:
      return light
        ? Color(red: 0.97, green: 0.91, blue: 0.8) : Color(red: 0.72, green: 0.53, blue: 0.38)
    case .slate:
      return light
        ? Color(red: 0.88, green: 0.91, blue: 0.93) : Color(red: 0.42, green: 0.54, blue: 0.62)
    }
  }
}

extension Color {
  public static let pine = Color(red: 0.10, green: 0.36, blue: 0.265)
  public static let sprout = Color(red: 0.58, green: 0.84, blue: 0.65)
  public static let graphite = Color(red: 0.08, green: 0.11, blue: 0.105)
  public static let milk = Color(red: 0.96, green: 0.96, blue: 0.93)
}
