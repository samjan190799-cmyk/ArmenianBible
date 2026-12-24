import SwiftUI
import UIKit

// MARK: - Связь с автором: WhatsApp, Instagram, Telegram
// Ссылки открываются как универсальные: если приложение мессенджера установлено, iOS открывает его,
// иначе страницу в браузере. Логотипов мессенджеров в приложении нет, поэтому значки — символы SF
// в фирменных цветах.

/// Каналы связи с автором приложения
enum AuthorContact: String, CaseIterable, Identifiable {
    case whatsapp
    case telegram
    case instagram

    var id: String { rawValue }

    var title: String {
        switch self {
        case .whatsapp: return "WhatsApp"
        case .telegram: return "Telegram"
        case .instagram: return "Instagram"
        }
    }

    /// Что видит пользователь под названием
    var handle: String {
        switch self {
        case .whatsapp: return "Samvel"
        case .telegram: return "@Samvel190799"
        case .instagram: return "@samvel_hayrapetyan190799"
        }
    }

    var url: URL? {
        switch self {
        case .whatsapp: return URL(string: "https://wa.me/qr/K3FUMUVNKESBM1")
        case .telegram: return URL(string: "https://t.me/Samvel190799")
        case .instagram: return URL(string: "https://www.instagram.com/samvel_hayrapetyan190799/")
        }
    }

    var symbol: String {
        switch self {
        case .whatsapp: return "phone.fill"
        case .telegram: return "paperplane.fill"
        case .instagram: return "camera.fill"
        }
    }

    var tint: Color {
        switch self {
        case .whatsapp: return Color(red: 0.15, green: 0.83, blue: 0.40)
        case .telegram: return Color(red: 0.13, green: 0.62, blue: 0.85)
        case .instagram: return Color(red: 0.88, green: 0.19, blue: 0.42)
        }
    }
}

/// Три кнопки мессенджеров в ряд: в «Настройках» и в помощи после отменённой покупки (PurchaseHelpView.swift)
struct AuthorContactButtons: View {
    var onOpen: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AuthorContact.allCases) { contact in
                button(contact)
            }
        }
        .padding(.horizontal, 6)
    }

    private func button(_ contact: AuthorContact) -> some View {
        Button {
            Haptics.impact(.light)
            Funnel.track("feature_used", ["feature": "contact_" + contact.rawValue])
            onOpen()
            if let url = contact.url {
                UIApplication.shared.open(url)
            }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: contact.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Paper.onPigment)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(contact.tint))
                Text(contact.title)
                    .font(PaperFont.font(size: 14, weight: .medium))
                    .foregroundColor(Paper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.95))
        .accessibilityLabel(Text("\(contact.title), \(contact.handle)"))
    }
}

extension SettingsView {
    /// Три кнопки в ряд сразу под подпиской: сюда пишут предложения и замечания
    var contactAuthorSection: some View {
        let language = selectedLanguage
        return LuysGroup(
            title: language.pick(hy: "Կապ հեղինակի հետ", ru: "Связаться с автором", en: "Contact the author"),
            text: language.pick(
                hy: "Գրեք առաջարկների, դիտողությունների կամ խնդիրների մասին. ես կարդում եմ ամեն նամակ։",
                ru: "Пишите с предложениями, замечаниями или если что-то не работает — я читаю каждое сообщение.",
                en: "Write with suggestions, complaints or if something doesn't work — I read every message."
            ),
            language: language
        ) {
            AuthorContactButtons()
                .padding(.vertical, 14)
        }
    }
}
