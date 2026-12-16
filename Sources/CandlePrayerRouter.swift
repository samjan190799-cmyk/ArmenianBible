import SwiftUI
import UIKit

// MARK: - Кнопка «Помолиться» на свече в острове и на экране блокировки
/// Ссылка armenianbible://candle?id=… открывает молитву за эту свечу поверх любого открытого окна.
@MainActor
final class CandlePrayerRouter {
    static let shared = CandlePrayerRouter()

    /// Растёт с каждым нажатием: ожидание от прошлого нажатия по нему понимает, что оно устарело
    private var request = 0
    private weak var shownController: UIViewController?
    private var shownCandleId: UUID?

    /// Свеча из ссылки, если она ещё горит. nil у ссылки без свечи (её шлёт виджет) и у догоревшей свечи:
    /// тогда ссылка открывает список свечей
    static func litCandleId(from url: URL) -> UUID? {
        guard url.host == "candle",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let raw = items.first(where: { $0.name == "id" })?.value,
              let id = UUID(uuidString: raw),
              CandleManager.shared.activeCandles.contains(where: { $0.id == id && $0.isLit }) else { return nil }
        return id
    }

    func open(_ id: UUID) {
        // Эта молитва уже на экране
        if shownCandleId == id, let shown = shownController,
           shown.presentingViewController != nil, !shown.isBeingDismissed { return }
        request += 1
        let current = request
        Task { await present(id, request: current) }
    }

    private func present(_ id: UUID, request current: Int) async {
        // До минуты: приложение могло только запускаться, а Face ID — ещё спрашивать лицо
        for _ in 0..<150 {
            guard current == request else { return }
            if let top = readyTop() {
                show(id, over: top)
                return
            }
            try? await Task.sleep(nanoseconds: 400_000_000)
        }
    }

    /// Окно, поверх которого можно показать молитву. Пока приложение закрыто Face ID, его нет:
    /// лист лёг бы поверх замка, а на листе имя и молитва
    private func readyTop() -> UIViewController? {
        let manager = BibleManager.shared
        guard UIApplication.shared.applicationState == .active,
              !manager.isBiometricLockEnabled || manager.isAppUnlocked,
              !AppUpdateManager.shared.isForceUpdateRequired,
              let top = NotificationRouter.topViewController(),
              !top.isBeingDismissed, !top.isBeingPresented, !(top is UIAlertController) else { return nil }
        return top
    }

    private func show(_ id: UUID, over top: UIViewController) {
        guard let candle = CandleManager.shared.activeCandles.first(where: { $0.id == id }) else { return }
        Funnel.track("feature_used", ["feature": "candle_pray"])
        let language = BibleManager.shared.appLanguage
        let controller = UIHostingController(rootView: AnyView(EmptyView()))
        controller.rootView = AnyView(
            CandleDetailPrayerSheetView(candle: candle, language: language, isPrayerMode: true, onClose: { [weak controller] in
                controller?.dismiss(animated: true)
            })
            .environment(\.locale, Locale(identifier: language.localeCode))
            .preferredColorScheme(BibleManager.shared.appearanceMode.colorScheme)
        )
        shownController = controller
        shownCandleId = id
        top.present(controller, animated: true)
    }
}
