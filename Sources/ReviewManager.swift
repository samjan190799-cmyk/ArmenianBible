import SwiftUI
import StoreKit
import UIKit

// MARK: - Сервис Управления Оценками и Отзывами (Review & Rating Manager)
/// Управляет нативным системным окном оценки Apple (SKStoreReviewController)
/// и прямым переходом на форму отзыва в App Store (action=write-review).
@MainActor
public final class ReviewManager: ObservableObject {
    public static let shared = ReviewManager()
    
    /// App Store ID приложения Luys: Armenian Bible & AI
    public let appStoreID: String = "6790569890"
    
    /// Прямая ссылка на мгновенное открытие окна написания отзыва в App Store
    public var appStoreReviewURL: URL {
        URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!
    }
    
    private let kActionCounterKey = "review_positive_action_counter"
    private let kLastRequestedDateKey = "review_last_requested_date"
    private let kHasRatedKey = "review_has_rated_app"
    private let kReaderAskedDateKey = "review_reader_asked_date"
    
    @Published public var isShowingReviewSheet: Bool = false
    
    private init() {}
    
    // MARK: - Фиксация полезного действия пользователя
    /// Вызывается после позитивных событий (завершение викторины, сохранение обоев, добавление в закладки)
    public func recordPositiveAction() {
        guard !hasAlreadyRated else { return }
        
        var counter = UserDefaults.standard.integer(forKey: kActionCounterKey)
        counter += 1
        UserDefaults.standard.set(counter, forKey: kActionCounterKey)
        
        // Предлагаем оценить на 3-м и 8-м позитивном действии (мягкий интервал)
        if counter == 3 || counter == 8 || (counter > 8 && counter % 15 == 0) {
            checkAndPresentReviewPrompt()
        }
    }
    
    /// Пользователь уже оценил приложение
    public var hasAlreadyRated: Bool {
        UserDefaults.standard.bool(forKey: kHasRatedKey)
    }
    
    /// Можно ли сейчас показать окно оценки: человек ещё не оценил, и с прошлого показа прошла неделя
    public var canPromptNow: Bool {
        guard !hasAlreadyRated else { return false }
        guard let lastDate = UserDefaults.standard.object(forKey: kLastRequestedDateKey) as? Date else { return true }
        return (Calendar.current.dateComponents([.day], from: lastDate, to: Date()).day ?? 0) >= 7
    }

    /// Окно оценки показано (в том числе вне общего механизма): неделя до следующего раза считается отсюда
    public func markPromptShown() {
        UserDefaults.standard.set(Date(), forKey: kLastRequestedDateKey)
    }

    /// Запуск показа окна оценки при соблюдении кулдауна
    public func checkAndPresentReviewPrompt() {
        guard !hasAlreadyRated else { return }
        
        if let lastDate = UserDefaults.standard.object(forKey: kLastRequestedDateKey) as? Date {
            let days = Calendar.current.dateComponents([.day], from: lastDate, to: Date()).day ?? 0
            // Не чаще одного раза в 7 дней
            if days < 7 { return }
        }
        
        // Открываем красивое диалоговое окно
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.isShowingReviewSheet = true
        }
    }
    
    // MARK: - Вызов системного окна Apple StoreKit
    public func requestSystemReview() {
        UserDefaults.standard.set(Date(), forKey: kLastRequestedDateKey)
        
        if let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
            SKStoreReviewController.requestReview(in: scene)
        }
    }
    
    // MARK: - Просьба к тем, кто читает Библию
    /// Человек читает уже не первый день и только что закрыл книгу. Спрашивает сама Apple, своим окном: звёзды ставятся одним
    /// нажатием, без выхода из приложения. Показать его или нет, решает она: не чаще трёх раз в год, а в TestFlight никогда
    func askReader(days: Int, chapters: Int) {
        guard days >= 3, chapters >= 5, canPromptNow, !isShowingReviewSheet else { return }
        if let asked = UserDefaults.standard.object(forKey: kReaderAskedDateKey) as? Date,
           (Calendar.current.dateComponents([.day], from: asked, to: Date()).day ?? 0) < 120 {
            return
        }
        UserDefaults.standard.set(Date(), forKey: kReaderAskedDateKey)
        Funnel.track("feature_used", ["feature": "review_ask_reader"])
        requestSystemReview()
    }

    // MARK: - Открытие формы отзыва в App Store
    public func openAppStoreReviewDirectly() {
        UserDefaults.standard.set(true, forKey: kHasRatedKey)
        UserDefaults.standard.set(Date(), forKey: kLastRequestedDateKey)

        // Человек сам нажал кнопку, поэтому ведём сразу на страницу отзыва в App Store. Системное окно оценки по нажатию
        // не вызываем: Apple это не рекомендует, оно могло показаться на долю секунды и тут же уйти вместе с приложением
        UIApplication.shared.open(appStoreReviewURL, options: [:], completionHandler: nil)
    }
    
    public func dismissLater() {
        UserDefaults.standard.set(Date(), forKey: kLastRequestedDateKey)
        isShowingReviewSheet = false
    }
}

// MARK: - Премиальное Модальное Окно Оценки (Review Prompt Sheet)
public struct ReviewPromptSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared
    
    @State private var selectedStars: Int = 5
    
    public init() {}
    
    private var language: AppLanguage {
        manager.appLanguage
    }
    
    private var titleText: String {
        switch language {
        case .armenian: return "Ձեզ դո՞ւր է գալիս Luys-ը"
        case .russian: return "Вам нравится Luys?"
        case .english: return "Enjoying Luys?"
        }
    }
    
    private var subtitleText: String {
        switch language {
        case .armenian:
            return "Ձեր գնահատականը և կարծիքը կօգնեն ավելի շատ մարդկանց բացահայտել Աստվածաշունչը և Նարեկացու աղոթքները:"
        case .russian:
            return "Ваша оценка и отзыв помогут большему числу верующих открыть для себя Священное Писание и молитвы Нарекаци."
        case .english:
            return "Your rating and review help more people discover the Holy Scriptures and Narekatsi's prayers."
        }
    }
    
    private var rateButtonText: String {
        switch language {
        case .armenian: return "Գնահատել 5 աստղով App Store-ում"
        case .russian: return "Поставить 5 звёзд в App Store"
        case .english: return "Rate 5 Stars on App Store"
        }
    }
    
    private var laterButtonText: String {
        switch language {
        case .armenian: return "Հիշեցնել ավելի ուշ"
        case .russian: return "Напомнить позже"
        case .english: return "Remind Me Later"
        }
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)

            LuysIconNiche(symbol: "star", pigment: .lapis, width: 76)

            Text(titleText)
                .font(PaperFont.font(size: 26, weight: .semibold))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)

            Text(subtitleText)
                .font(PaperFont.font(size: 15.5))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(AIChatText.spacing(15.5, line: 1.4, language: language))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        Haptics.impact(.light)
                        withAnimation(PaperMotion.animation(PaperMotion.press)) {
                            selectedStars = star
                        }
                    } label: {
                        Image(systemName: star <= selectedStars ? "star.fill" : "star")
                            .font(.system(size: 30, weight: .light))
                            .foregroundColor(star <= selectedStars ? Paper.goldFill : Paper.inkTertiary)
                            .frame(width: 46, height: 46)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("\(star)"))
                    .accessibilityAddTraits(star == selectedStars ? .isSelected : [])
                }
            }
            .padding(.top, 16)

            Spacer(minLength: 16)

            Button(rateButtonText) {
                Haptics.notify(.success)
                ReviewManager.shared.openAppStoreReviewDirectly()
                dismiss()
            }
            .buttonStyle(LuysButtonStyle())

            Button {
                Haptics.impact(.light)
                ReviewManager.shared.dismissLater()
                dismiss()
            } label: {
                Text(laterButtonText)
                    .font(PaperFont.font(size: 16, weight: .medium))
                    .foregroundColor(Paper.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PaperBackground())
        .presentationDetents([.height(480)])
        .presentationDragIndicator(.visible)
    }
}
