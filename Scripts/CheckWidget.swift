import Foundation

/// Runs against the same snapshot source as both extensions, without a provisioning profile.
@main
struct CheckWidget {
  static func main() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let day = Date(timeIntervalSince1970: 1_767_225_600)
    let input = WidgetSnapshot(streak: 8, today: 3, goal: 5, solved: 25, language: "ru", date: day)
    let saved = try JSONEncoder().encode(input)
    let snapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: saved)
    let same = snapshot.projected(at: day.addingTimeInterval(86399), calendar: calendar)
    precondition(same.today == 3 && same.streak == 8)
    let next = snapshot.projected(at: day.addingTimeInterval(86400), calendar: calendar)
    precondition(next.today == 0 && next.streak == 8 && next.goal == 5 && next.solved == 25)
    let stale = snapshot.projected(at: day.addingTimeInterval(172800), calendar: calendar)
    precondition(stale.today == 0 && stale.streak == 0 && stale.language == "ru")
    let expired = next.projected(at: day.addingTimeInterval(172800), calendar: calendar)
    precondition(expired.streak == 0)
    let invalid = [
      WidgetSnapshot(streak: 1, today: 2, goal: 3, solved: 1, language: "en", date: day),
      WidgetSnapshot(streak: 2, today: 1, goal: 0, solved: 3, language: "en", date: day),
      WidgetSnapshot(streak: -1, today: 1, goal: 2, solved: 3, language: "ru", date: day),
      WidgetSnapshot(streak: 1, today: 1, goal: 2, solved: 3, language: "xx", date: day),
    ]
    let payloads: [Data?] = try invalid.map { try JSONEncoder().encode($0) } + [nil, Data([0xff])]
    for payload in payloads {
      let safe = WidgetSnapshot.decode(payload, at: day)
      precondition(safe.streak == 0 && safe.today == 0 && safe.goal == 3 && safe.solved == 0)
    }
    precondition(WidgetSnapshot.decode(saved, at: day).today == 3)
    print("Widget snapshot validation, round trip and daily boundaries passed")
  }
}
