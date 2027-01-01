import Foundation

func localizedCopy(_ key: String, _ language: String, table: String = "Localizable") -> String {
  let path = Bundle.main.path(forResource: language, ofType: "lproj")
  let bundle = path.flatMap(Bundle.init(path:)) ?? .main
  return bundle.localizedString(forKey: key, value: nil, table: table)
}

struct WidgetSnapshot: Codable, Sendable {
  let streak, today, goal, solved: Int
  let language: String
  private let date: Date
  private static let group = "group.studio.tempo.tactics"

  init(streak: Int, today: Int, goal: Int, solved: Int, language: String, date: Date = .now) {
    self.streak = streak
    self.today = today
    self.goal = goal
    self.solved = solved
    self.language = language
    self.date = date
  }

  private static var url: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("practice.json")
  }

  func write() throws {
    if let file = Self.url { try JSONEncoder().encode(self).write(to: file, options: .atomic) }
  }

  static func read(at date: Date) -> Self {
    decode(url.flatMap { try? Data(contentsOf: $0) }, at: date)
  }

  static func decode(_ data: Data?, at date: Date) -> Self {
    guard let data, let value = try? JSONDecoder().decode(Self.self, from: data),
      value.today >= 0, value.today <= value.solved, value.streak >= 0,
      value.streak <= value.solved, (1...20).contains(value.goal),
      value.language == "en" || value.language == "ru",
      (0...253_402_300_799).contains(value.date.timeIntervalSince1970)
    else {
      return Self(
        streak: 0, today: 0, goal: 3, solved: 0,
        language: Locale.preferredLanguages.first?.hasPrefix("ru") == true ? "ru" : "en")
    }
    return value.projected(at: date)
  }

  func projected(at date: Date, calendar: Calendar = .current) -> Self {
    if calendar.isDate(self.date, inSameDayAs: date) { return self }
    let yesterday = calendar.date(byAdding: .day, value: -1, to: date) ?? date
    let retain = today > 0 && calendar.isDate(self.date, inSameDayAs: yesterday)
    return Self(
      streak: retain ? streak : 0, today: 0, goal: goal, solved: solved,
      language: language, date: date)
  }
}
