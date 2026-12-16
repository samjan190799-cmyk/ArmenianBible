import SwiftUI
import UIKit
import Combine

// MARK: - Замок Face ID поверх всего приложения
/// Листы, окна на весь экран и алерты показываются поверх корневого экрана, то есть поверх любого слоя внутри него.
/// Поэтому, пока приложение закрыто, замок стоит в отдельном окне выше них. Ничего открытого не закрываем:
/// оно остаётся под замком, и после Face ID человек там же, где был.
@MainActor
final class AppLockWindow {
    static let shared = AppLockWindow()

    private var isLocked = false
    private var lockWindow: UIWindow?
    /// Окно приложения, у которого замок забрал ввод: ему ввод и вернётся
    private weak var coveredWindow: UIWindow?
    private var subscriptions = Set<AnyCancellable>()

    private init() {}

    /// Вызывается один раз при запуске приложения
    func start() {
        guard subscriptions.isEmpty else { return }
        let manager = BibleManager.shared
        manager.$isBiometricLockEnabled
            .combineLatest(manager.$isAppUnlocked) { enabled, unlocked in enabled && !unlocked }
            .removeDuplicates()
            .sink { [weak self] locked in
                guard let self else { return }
                self.isLocked = locked
                if locked {
                    self.cover()
                } else {
                    self.uncover()
                }
            }
            .store(in: &subscriptions)

        let center = NotificationCenter.default
        // Закрываем прямо здесь, не дожидаясь SwiftUI: сразу после этого iOS снимает экран для переключателя приложений
        center.publisher(for: UIScene.didEnterBackgroundNotification)
            .sink { [weak self] note in
                guard let scene = note.object as? UIWindowScene, scene.session.role == .windowApplication else { return }
                BibleManager.shared.lockApp()
                self?.cover()
            }
            .store(in: &subscriptions)
        // При холодном запуске замок включён раньше, чем у приложения появляется окно: ставим его, как только окно есть
        center.publisher(for: UIScene.didActivateNotification)
            .sink { [weak self] _ in self?.cover() }
            .store(in: &subscriptions)
        center.publisher(for: UIWindow.didBecomeKeyNotification)
            .sink { [weak self] _ in
                DispatchQueue.main.async { [weak self] in self?.cover() }
            }
            .store(in: &subscriptions)
    }

    /// Окно, поверх которого приложение показывает свои листы и алерты. Обычно это ключевое окно,
    /// но пока стоит замок, ключевой он сам: показать надо под ним.
    static func contentWindow(in scene: UIWindowScene?) -> UIWindow? {
        guard let scene else { return nil }
        let key = scene.windows.first(where: { $0.isKeyWindow })
        guard let lock = shared.lockWindow, key === lock else { return key }
        return shared.appWindow(in: scene)
    }

    private func appWindow(in scene: UIWindowScene) -> UIWindow? {
        if let key = scene.windows.first(where: { $0.isKeyWindow }), key !== lockWindow, key.windowLevel == .normal {
            return key
        }
        if let covered = coveredWindow, covered.windowScene === scene {
            return covered
        }
        return scene.windows.first(where: { $0 !== lockWindow && !$0.isHidden && $0.windowLevel == .normal })
    }

    private func cover() {
        guard isLocked,
              let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.session.role == .windowApplication }),
              // Окна приложения ещё нет: замок не должен стать первым окном сцены, придём по следующему событию
              let app = appWindow(in: scene) else { return }

        let window: UIWindow
        if let existing = lockWindow, existing.windowScene === scene {
            window = existing
        } else {
            lockWindow?.isHidden = true
            window = Self.makeWindow(for: scene)
            lockWindow = window
        }
        // Замок мог в эту секунду растворяться после прошлого Face ID
        window.layer.removeAllAnimations()
        window.alpha = 1
        guard window.isHidden || !window.isKeyWindow else { return }

        // Новое окно само берёт только системную тему
        window.overrideUserInterfaceStyle = Self.interfaceStyle
        coveredWindow = app
        // Клавиатура живёт в своём окне, выше замка: убираем её и забираем ввод себе
        app.endEditing(true)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    private func uncover() {
        guard let window = lockWindow, !window.isHidden else { return }
        if window.isKeyWindow, let scene = window.windowScene {
            appWindow(in: scene)?.makeKey()
        }
        UIView.animate(withDuration: PaperMotion.reduceMotion ? 0 : 0.25, animations: {
            window.alpha = 0
        }, completion: { [weak self] _ in
            guard let self, !self.isLocked, self.lockWindow === window else { return }
            window.isHidden = true
            self.lockWindow = nil
        })
    }

    private static func makeWindow(for scene: UIWindowScene) -> UIWindow {
        let window = UIWindow(windowScene: scene)
        // Выше листов и алертов приложения и выше окна со свечой, летящей в остров (.alert + 1)
        window.windowLevel = .alert + 2
        // Непрозрачно само окно: если SwiftUI не успеет нарисовать замок до снимка, в снимке будет чистый лист
        window.backgroundColor = Paper.uiPage
        let host = UIHostingController(rootView: AppLockRootView())
        host.view.backgroundColor = Paper.uiPage
        host.view.accessibilityViewIsModal = true
        window.rootViewController = host
        return window
    }

    private static var interfaceStyle: UIUserInterfaceStyle {
        switch BibleManager.shared.appearanceMode {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}

private struct AppLockRootView: View {
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var updateManager = AppUpdateManager.shared

    var body: some View {
        ZStack {
            if updateManager.isForceUpdateRequired {
                // Обновиться можно, не открывая замок. Окно обновления полупрозрачное, поэтому под ним бумага
                PaperBackground()
                ForceUpdateOverlayView()
            } else {
                BiometricLockOverlayView(manager: manager)
            }
        }
        .tint(manager.accentTheme.color)
        .paperMotionRoot()
    }
}
