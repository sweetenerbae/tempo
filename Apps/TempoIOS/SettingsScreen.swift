import DesignSystem
import SwiftUI
import UserNotifications

struct SettingsScreen: View {
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorScheme) private var scheme
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage("coordinates") private var coordinates = true
  @AppStorage("beginner") private var beginner = true
  @AppStorage("haptics") private var haptics = true
  @AppStorage("hints") private var hints = true
  @AppStorage("board") private var board = "sage"
  @AppStorage("appearance") private var appearance = "system"
  @State private var confirmClear = false
  @State private var clearing = false
  @State private var reminder = DailyReminder()

  private func copy(_ key: String) -> String { trainer.text(key, table: "Settings") }

  var body: some View {
    @Bindable var model = trainer
    NavigationStack {
      Form {
        Section(copy("display")) {
          Picker(copy("appearance"), selection: $appearance) {
            ForEach(["system", "light", "dark"], id: \.self) { value in
              Text(copy(value)).tag(value)
            }
          }
          Picker(copy("board"), selection: $board) {
            ForEach(BoardStyle.allCases, id: \.self) { style in
              Text(copy(style.rawValue)).tag(style.rawValue)
            }
          }
          Toggle(copy("coordinates"), isOn: $coordinates)
            .accessibilityIdentifier("coordinates")
          Picker(copy("language"), selection: $model.language) {
            Text(copy("english")).tag("en")
            Text(copy("russian")).tag("ru")
          }
          .disabled(reminder.busy)
        }
        Section {
          Button {
            trainer.setDemo(!trainer.demo)
          } label: {
            Label(
              copy(trainer.demo ? "exitDemo" : "demo"),
              systemImage: trainer.demo ? "stop.circle" : "play.circle")
          }
          .accessibilityIdentifier("demo")
        } footer: {
          Text(copy("demoDetail"))
        }
        Section(copy("training")) {
          Stepper(value: $model.goal, in: 1...20) {
            LabeledContent(copy("goal"), value: String(trainer.goal))
          }
          Toggle(copy("hints"), isOn: $hints)
          Toggle(copy("beginner"), isOn: $beginner)
          Toggle(copy("haptics"), isOn: $haptics)
        }
        reminders
        Section {
          Button(copy(trainer.demo ? "clearDemo" : "clear"), role: .destructive) {
            confirmClear = true
          }
          .confirmationDialog(
            copy(trainer.demo ? "clearDemo" : "clear"), isPresented: $confirmClear,
            titleVisibility: .visible
          ) {
            Button(copy("erase"), role: .destructive) {
              clearing = true
              Task {
                await trainer.clear()
                clearing = false
              }
            }
            Button(copy("cancel"), role: .cancel) {}
          } message: {
            Text(copy(trainer.demo ? "demoWarning" : "warning"))
          }
        } header: {
          Text(copy("data"))
        }
        .disabled(clearing)
      }
      .scrollContentBackground(.hidden)
      .background(scheme == .dark ? Color.graphite : Color.milk)
      .navigationTitle(copy("title"))
      .task { await reminder.refresh() }
      .onChange(of: scenePhase) { _, value in
        if value == .active { Task { await reminder.refresh() } }
      }
      .onChange(of: trainer.language) { _, _ in
        if reminder.enabled { configure(true, time: reminder.time) }
      }
    }
    .tint(scheme == .dark ? Color.sprout : Color.pine)
  }

  private var reminders: some View {
    Section(copy("notifications")) {
      Toggle(
        copy("daily"),
        isOn: Binding(
          get: { reminder.enabled },
          set: { configure($0, time: reminder.time) }
        ))
      if reminder.enabled {
        DatePicker(
          copy("time"),
          selection: Binding(
            get: { reminder.time },
            set: { configure(true, time: $0) }
          ), displayedComponents: .hourAndMinute)
      }
      if reminder.denied {
        Button(copy("allow")) {
          if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
        }
      }
      if reminder.failed {
        Text(copy("notificationError")).font(.footnote).foregroundStyle(.secondary)
      }
    }
    .disabled(reminder.busy)
  }

  private func configure(_ enabled: Bool, time: Date) {
    let title = copy("notificationTitle")
    let body = copy("notificationBody")
    Task { await reminder.configure(enabled, time: time, title: title, body: body) }
  }
}

/// The pending system request is the source of truth, including after a relaunch.
@MainActor @Observable
private final class DailyReminder {
  private let identifier = "tempo.daily"
  private(set) var busy = false
  private(set) var enabled = false
  private(set) var denied = false
  private(set) var failed = false
  private(set) var time =
    Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: .now) ?? .now

  func refresh() async {
    guard !busy, ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" else {
      return
    }
    busy = true
    defer { busy = false }
    let center = UNUserNotificationCenter.current()
    denied = await center.notificationSettings().authorizationStatus == .denied
    let request = await center.pendingNotificationRequests().first { $0.identifier == identifier }
    enabled = request != nil
    if let trigger = request?.trigger as? UNCalendarNotificationTrigger,
      let next = trigger.nextTriggerDate()
    {
      time = next
    }
  }

  func configure(_ requested: Bool, time proposed: Date, title: String, body: String) async {
    guard !busy else { return }
    busy = true
    failed = false
    defer { busy = false }
    let center = UNUserNotificationCenter.current()
    guard requested else {
      center.removePendingNotificationRequests(withIdentifiers: [identifier])
      enabled = false
      return
    }
    do {
      let authorized = try await center.requestAuthorization(options: [.alert, .sound])
      denied = !authorized
      guard authorized else { return }
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default
      let components = Calendar.current.dateComponents([.hour, .minute], from: proposed)
      let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
      try await center.add(
        UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
      time = proposed
      enabled = true
    } catch { failed = true }
  }
}

#Preview {
  SettingsScreen().environment(Trainer.preview)
}
