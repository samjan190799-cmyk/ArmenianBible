import SwiftUI
import UIKit
import Combine

// MARK: - Экран обязательного обновления поверх всего приложения
/// Листы, окна на весь экран и вопросы ложатся поверх корневого экрана, поэтому у обновления своё окно: выше их всех, но ниже
/// новогодней записки и замка Face ID (замок показывает обновление на себе, AppLockWindow.swift). Ничего открытого оно
/// не закрывает: если обновляться стало не обязательно, человек там же, где был.
@MainActor
final class AppUpdateWindow {
    static let shared = AppUpdateWindow()

    private var isNeeded = false
    private var window: UIWindow?
    private var subscriptions = Set<AnyCancellable>()

    private init() {}

    /// Вызывается один раз при запуске приложения
    func start() {
        guard subscriptions.isEmpty else { return }
        AppUpdateManager.shared.$isForceUpdateRequired
            .removeDuplicates()
            .sink { [weak self] isRequired in
                self?.isNeeded = isRequired
                if isRequired {
                    self?.show()
                } else {
                    self?.hide()
                }
            }
            .store(in: &subscriptions)
        // Пока приложение было свёрнуто, система могла заменить сцену: прежнее окно осталось в старой
        NotificationCenter.default.publisher(for: UIScene.didActivateNotification)
            .sink { [weak self] _ in self?.show() }
            .store(in: &subscriptions)
    }

    private func show() {
        guard isNeeded,
              let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.session.role == .windowApplication }),
              // Окна приложения ещё нет: придём, когда сцена станет активной
              let app = AppLockWindow.contentWindow(in: scene) else { return }
        if let window, window.windowScene === scene { return }
        window?.isHidden = true
        // Клавиатура живёт в своём окне, выше этого
        app.endEditing(true)

        let fresh = UIWindow(windowScene: scene)
        // Выше листов, вопросов и окна со свечой (.alert + 1), ниже записки (.alert + 1.5) и замка (.alert + 2)
        fresh.windowLevel = .alert + 1.2
        // Новое окно само берёт только системную тему
        fresh.overrideUserInterfaceStyle = AppLockWindow.interfaceStyle
        fresh.backgroundColor = .clear
        let host = UIHostingController(rootView: AppUpdateRootView())
        host.view.backgroundColor = .clear
        host.view.accessibilityViewIsModal = true
        fresh.rootViewController = host
        fresh.alpha = 0
        fresh.isHidden = false
        UIView.animate(withDuration: PaperMotion.reduceMotion ? 0 : 0.35) { fresh.alpha = 1 }
        window = fresh
        UIAccessibility.post(notification: .screenChanged, argument: host.view)
    }

    private func hide() {
        guard let old = window else { return }
        window = nil
        if old.isKeyWindow, let scene = old.windowScene {
            AppLockWindow.contentWindow(in: scene)?.makeKey()
        }
        UIView.animate(withDuration: PaperMotion.reduceMotion ? 0 : 0.35, animations: {
            old.alpha = 0
        }, completion: { _ in
            old.isHidden = true
            old.rootViewController = nil
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        })
    }
}

private struct AppUpdateRootView: View {
    @ObservedObject private var manager = BibleManager.shared

    var body: some View {
        ForceUpdateOverlayView()
            .tint(manager.accentTheme.color)
            .paperMotionRoot()
    }
}
