import SwiftUI
import UIKit
import Combine
import UserNotifications

// MARK: - Куда ведёт нажатие на уведомление
/// Раньше приложение не слушало нажатия на уведомления, поэтому после нажатия всегда открывалась Главная.
/// Молитвенные уведомления (напоминания «молитв по часам» и «Вечерняя молитва и покой») открывают экран молитв
/// на своём часе поверх любого открытого окна. Остальные уведомления ведут себя как прежде.
@MainActor
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    /// Уже открытый экран молитв переключается на час из уведомления
    let hourRequests = PassthroughSubject<PrayerHour, Never>()
    /// Сколько экранов молитв сейчас показано (ведёт PrayerHoursView)
    var visiblePrayerScreens = 0

    private var pending: PrayerHour?

    /// Какой час молитвы открывает уведомление с таким номером
    nonisolated static func prayerHour(for identifier: String) -> PrayerHour? {
        let reminder = "prayer_hour_"
        if identifier.hasPrefix(reminder) {
            return PrayerHour(rawValue: String(identifier.dropFirst(reminder.count)))
        }
        if identifier.hasPrefix("evening_verse_") { return .evening }
        return nil
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let hour = Self.prayerHour(for: response.notification.request.identifier) {
            Task { @MainActor in NotificationRouter.shared.open(hour) }
        }
        // Напоминание «Личного пути» открывает его окно: флаг подхватит главный экран (PersonalPathSheet)
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           response.notification.request.identifier.hasPrefix(PersonalPathStore.notificationPrefix) {
            Task { @MainActor in PersonalPathLauncher.shared.isRequested = true }
        }
        completionHandler()
    }

    func open(_ requested: PrayerHour) {
        // Старое уведомление могли нажать уже на следующий день, когда тот час снова закрыт: тогда показываем открытый час
        let store = PrayerHoursStore.shared
        let current = PrayerHour.current()
        let hour = store.isOpen(requested) || !store.isOpen(current) ? requested : current
        Funnel.track("feature_used", ["feature": "prayer_notification_open"])

        if visiblePrayerScreens > 0 {
            hourRequests.send(hour)
        } else {
            pending = hour
            presentPending(attempt: 0)
        }
    }

    /// Приложение могло только запускаться: ждём, пока появится окно, поверх которого можно показать экран
    private func presentPending(attempt: Int) {
        guard let hour = pending else { return }
        guard UIApplication.shared.applicationState == .active,
              let top = Self.topViewController(),
              !top.isBeingDismissed, !top.isBeingPresented, !(top is UIAlertController) else {
            guard attempt < 20 else {
                pending = nil
                return
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 400_000_000)
                self.presentPending(attempt: attempt + 1)
            }
            return
        }
        pending = nil
        let controller = UIHostingController(rootView: AnyView(EmptyView()))
        controller.rootView = AnyView(
            PrayerHoursView(initialHour: hour, onClose: { [weak controller] in
                controller?.dismiss(animated: true)
            })
            .preferredColorScheme(BibleManager.shared.appearanceMode.colorScheme)
        )
        top.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        // Не ключевое окно напрямую: пока стоит замок Face ID, ключевое — он, а показать надо под ним
        guard var top = AppLockWindow.contentWindow(in: scene)?.rootViewController else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}
