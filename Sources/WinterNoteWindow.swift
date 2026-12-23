import SwiftUI
import UIKit
import Combine

// MARK: - Новогодняя записка поверх всего приложения
/// После полуночи на 1 января записка встаёт первой у каждого, на каком бы экране ни открылось приложение: выше листов,
/// окон на весь экран, вопросов и знакомства, ниже только замок Face ID. Поэтому у неё своё окно, как и у замка
/// (AppLockWindow.swift). Ничего открытого она не закрывает: закрыли записку, и человек там же, где был.
@MainActor
final class WinterNoteWindow: ObservableObject {
    static let shared = WinterNoteWindow()

    /// Записка на экране. Снег на Главной под ней замирает
    @Published private(set) var isShown = false
    /// Приложением пользуются прямо сейчас. В отдельном окне scenePhase не работает, поэтому следим сами
    @Published private(set) var isActive = false

    private var window: UIWindow?
    private var midnight: Task<Void, Never>?
    private var subscriptions = Set<AnyCancellable>()

    private init() {}

    /// Вызывается один раз при запуске приложения
    func start() {
        guard subscriptions.isEmpty else { return }
        let center = NotificationCenter.default
        // Приложение ещё только возвращается на экран: то, что было открыто, не успеет мелькнуть
        center.publisher(for: UIScene.willEnterForegroundNotification)
            .sink { [weak self] _ in self?.showIfWaiting() }
            .store(in: &subscriptions)
        center.publisher(for: UIScene.didActivateNotification)
            .sink { [weak self] _ in
                self?.showIfWaiting()
                self?.isActive = true
                self?.waitForMidnight()
            }
            .store(in: &subscriptions)
        center.publisher(for: UIScene.willDeactivateNotification)
            .sink { [weak self] _ in
                self?.isActive = false
                self?.midnight?.cancel()
            }
            .store(in: &subscriptions)
        // При холодном запуске у приложения сначала нет своего окна: приходим, как только оно появится
        center.publisher(for: UIWindow.didBecomeKeyNotification)
            .sink { [weak self] _ in
                DispatchQueue.main.async { [weak self] in self?.showIfWaiting() }
            }
            .store(in: &subscriptions)
        // Начался новый день, перевели часы или сменился часовой пояс
        center.publisher(for: UIApplication.significantTimeChangeNotification)
            .sink { [weak self] _ in
                self?.showIfWaiting()
                self?.waitForMidnight()
            }
            .store(in: &subscriptions)
    }

    /// Полночь застала человека в приложении: записка появится в ту же секунду
    private func waitForMidnight() {
        midnight?.cancel()
        midnight = Task { [weak self] in
            while !Task.isCancelled {
                let rest = WinterNote.midnight(after: Date()).timeIntervalSinceNow
                // Раньше 31 декабря ждать незачем: о начале каждого дня сообщает система
                guard rest < 86_400 else { return }
                try? await Task.sleep(nanoseconds: UInt64(max(0.05, rest) * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.showIfWaiting()
            }
        }
    }

    private func showIfWaiting() {
        // Репетиция начинается, только когда приложение открывают, а не посреди работы в нём
        let isRehearsal = !isActive && WinterNote.isRehearsal
        guard WinterNote.isWaiting() || isRehearsal else { return }
        #if targetEnvironment(simulator)
        // Снимки экрана в CI: весь январь записка закрывала бы на них приложение. Увидеть её: -winter_note_auto YES
        guard UserDefaults.standard.bool(forKey: "winter_note_auto") else { return }
        #endif
        show(isRehearsal: isRehearsal)
    }

    /// Сама после полуночи или по нажатию в шапке Главной
    func show(isRehearsal: Bool = false) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.session.role == .windowApplication }),
              // Окна приложения ещё нет: записка не должна стать первым окном сцены, придём по следующему событию
              let app = Self.appWindow(in: scene) else { return }
        if isRehearsal { WinterNote.isRehearsal = false }
        // Клавиатура живёт в своём окне, выше записки
        app.endEditing(true)

        let note = UIWindow(windowScene: scene)
        // Выше листов, вопросов и окна со свечой (.alert + 1), ниже замка (.alert + 2)
        note.windowLevel = .alert + 1.5
        note.overrideUserInterfaceStyle = .dark
        note.backgroundColor = ManuscriptPalette.uiColor(0x0C142B)
        let content = WinterNoteView(language: BibleManager.shared.appLanguage, isRehearsal: isRehearsal) { [weak self] in
            self?.close()
        }
        let host = UIHostingController(rootView: content.paperMotionRoot())
        host.view.backgroundColor = .clear
        host.view.accessibilityViewIsModal = true
        note.rootViewController = host

        // Приложение только открывается: записка сразу на месте. Уже открыто: проступает поверх экрана
        let fadesIn = isActive && !PaperMotion.reduceMotion
        note.alpha = fadesIn ? 0 : 1
        note.isHidden = false
        if fadesIn {
            UIView.animate(withDuration: 0.35) { note.alpha = 1 }
        }
        window = note
        isShown = true
        UIAccessibility.post(notification: .screenChanged, argument: host.view)
    }

    private func close() {
        guard let note = window else { return }
        window = nil
        isShown = false
        if note.isKeyWindow, let scene = note.windowScene {
            Self.appWindow(in: scene)?.makeKey()
        }
        UIView.animate(withDuration: PaperMotion.reduceMotion ? 0 : 0.35, animations: {
            note.alpha = 0
        }, completion: { _ in
            note.isHidden = true
            note.rootViewController = nil
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        })
    }

    /// Окно самого приложения: у записки, замка и летящей свечи уровень выше обычного
    private static func appWindow(in scene: UIWindowScene) -> UIWindow? {
        scene.windows.first(where: { !$0.isHidden && $0.windowLevel == .normal })
    }
}
