import DesignSystem
import PuzzleKit
import SwiftUI

#if os(watchOS)
  import WatchKit
#endif

@main
struct TempoApp: App {
  @State private var trainer = Trainer()
  @Environment(\.scenePhase) private var phase
  @AppStorage("appearance") private var appearance = "system"
  var body: some Scene {
    WindowGroup {
      Root().environment(trainer)
        .defaultAppStorage(trainer.defaults)
        .environment(\.locale, Locale(identifier: trainer.language))
        .preferredColorScheme(
          appearance == "system" ? nil : (appearance == "dark" ? .dark : .light)
        )
        .onOpenURL { url in
          if url.scheme == "tempo", url.host == "today" { trainer.openDaily() }
        }
        .task { await trainer.start() }
        .onChange(of: phase) { _, value in
          if value == .active {
            trainer.practice?.resume()
            Task { await trainer.refresh() }
          } else {
            trainer.practice?.pause()
          }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
          Task { await trainer.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
          Task { await trainer.refresh() }
        }
        .onChange(of: trainer.attempts) { trainer.updateWidget() }
        .onChange(of: trainer.goal) { trainer.updateWidget() }
        .onChange(of: trainer.language) { trainer.updateWidget() }
        .onChange(of: trainer.phase) { trainer.updateWidget() }
    }
  }
}

struct Root: View {
  @Environment(Trainer.self) private var trainer
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    @Bindable var model = trainer
    Group {
      switch trainer.phase {
      case .loading: ProgressView(trainer.text("loading"))
      case .error:
        VStack {
          Image(systemName: "exclamationmark.triangle")
          Text(trainer.text("failure"))
          Button(trainer.text("retry")) { Task { await trainer.start() } }
        }
      case .ready:
        VStack(spacing: 0) {
          if trainer.error {
            Button(trainer.text("saveError")) { Task { await trainer.refresh() } }.font(.caption)
          }
          #if os(watchOS)
            if let run = model.practice {
              SessionHost(run: run).id(run.id)
            } else {
              WatchHome()
            }
          #else
            PhoneHome()
              .fullScreenCover(item: $model.practice) { run in
                SessionHost(run: run)
              }
          #endif
        }
      }
    }.tint(scheme == .dark ? .sprout : .pine)
  }
}

private struct SessionHost: View {
  let run: Practice
  @Environment(Trainer.self) private var trainer
  @AppStorage("haptics") private var haptics = true
  var body: some View {
    Group {
      #if os(watchOS)
        WatchPractice(run: run)
          .onChange(of: run.status) { _, status in
            guard haptics else { return }
            if status == "solved" { WKInterfaceDevice.current().play(.success) }
            if status == "wrong" { WKInterfaceDevice.current().play(.failure) }
            if status == "reply" { WKInterfaceDevice.current().play(.click) }
          }
      #else
        PhonePractice(run: run)
          .sensoryFeedback(trigger: run.status) { _, status in
            guard haptics else { return nil }
            return status == "solved" ? .success : (status == "wrong" ? .warning : nil)
          }
      #endif
    }
    .onAppear { run.resume() }
    .onDisappear { run.pause() }
    .confirmationDialog(
      trainer.text("promote"),
      isPresented: Binding(
        get: { !run.promotions.isEmpty }, set: { if !$0 { run.promotions = [] } }
      )
    ) {
      ForEach(run.promotions, id: \.self) { move in
        Button(trainer.text(move.promotion?.rawValue ?? "queen")) { run.play(move) }
      }
    }
  }
}
#if DEBUG
  #Preview("Loading") { Root().environment(Trainer(preview: true)) }
  #Preview("Failure") { Root().environment(Trainer.failedPreview) }
  #Preview("Ready") { Root().environment(Trainer.preview) }
#endif
