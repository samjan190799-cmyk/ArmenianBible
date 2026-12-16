import SwiftUI

/// Приложение для Apple Watch: стих дня. Работает без телефона, все стихи лежат в самом приложении
@main
struct LuysWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchVerseView()
        }
    }
}
