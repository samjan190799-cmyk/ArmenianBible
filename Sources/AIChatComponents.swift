import SwiftUI
import WidgetKit
import LocalAuthentication

// MARK: - Строка сообщения чата (Bubble Row)

struct AIChatBubbleRow: View {
    let message: AIChatMessage
    @ObservedObject var manager: BibleManager
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onShareVerse: (BibleVerse) -> Void
    let onCopy: (String) -> Void
    let onOpenMemory: () -> Void
    let onOpenPaywall: () -> Void
    let onUndoMemory: (AIChatMessage) -> Void

    @State private var isHeartBouncing = false
    
    var body: some View {
        if message.isUser {
            // Сообщение пользователя (справа)
            HStack {
                Spacer(minLength: 44)
                
                Text(message.text)
                    .font(PaperFont.font(size: 15))
                    .foregroundColor(Paper.onAccent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Paper.accentFill)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        } else {
            // Ответ Духовного Помощника (слева)
            HStack {
                VStack(alignment: .leading, spacing: 12) {
                    // Заголовок карточки ответа
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(accentColor)
                        Text("ai_guide_title".localized(for: manager.appLanguage))
                            .font(PaperFont.font(size: 12, weight: .semibold))
                            .foregroundColor(accentColor)
                        
                        Spacer()
                        
                        // Кнопка копирования ответа
                        Button {
                            onCopy(message.text)
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 12))
                                .foregroundColor(Paper.inkSecondary)
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }
                    
                    Text(message.text)
                        .font(PaperFont.font(size: 15))
                        .foregroundColor(primaryTextColor)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    // Если есть цитируемый стих
                    if let verse = message.verse {
                        VStack(spacing: 12) {
                            PaperOrnament(width: 28)
                            
                            Text(verse.text)
                                .font(PaperFont.font(size: 15, weight: .medium))
                                .foregroundColor(primaryTextColor)
                                .multilineTextAlignment(.center)
                                .lineSpacing(5)
                            
                            Text(verse.reference)
                                .font(PaperFont.font(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundColor(secondaryAccentColor)
                            
                            // Кнопки управления стихом
                            HStack(spacing: 18) {
                                // Добавить в Избранное
                                Button {
                                    Haptics.impact(.soft)
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) {
                                        if manager.isFavorite(verse) {
                                            manager.removeFromFavorites(verse)
                                        } else {
                                            manager.addToFavorites(verse)
                                            isHeartBouncing = true
                                        }
                                    }
                                    if isHeartBouncing {
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                                            withAnimation(.easeOut(duration: 0.15)) {
                                                isHeartBouncing = false
                                            }
                                        }
                                    }
                                } label: {
                                    Image(systemName: manager.isFavorite(verse) ? "heart.fill" : "heart")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(manager.isFavorite(verse) ? accentColor : primaryTextColor.opacity(0.5))
                                        .scaleEffect(isHeartBouncing ? 1.3 : 1.0)
                                        .padding(8)
                                        .background(primaryTextColor.opacity(0.04))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(ScaleButtonStyle())
                                
                                // Поделиться открыткой
                                Button {
                                    onShareVerse(verse)
                                } label: {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(primaryTextColor.opacity(0.5))
                                        .padding(8)
                                        .background(primaryTextColor.opacity(0.04))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(ScaleButtonStyle())
                                
                                // Скопировать стих
                                Button {
                                    onCopy("\(verse.text)\n— \(verse.reference)")
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(primaryTextColor.opacity(0.5))
                                        .padding(8)
                                        .background(primaryTextColor.opacity(0.04))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(ScaleButtonStyle())
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(Paper.fillSubtle)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Что этот ответ изменил в памяти
                    if let note = message.memoryNote {
                        AIMemoryNoteView(
                            note: note,
                            messageID: message.id,
                            language: manager.appLanguage,
                            accentColor: accentColor,
                            onOpen: onOpenMemory,
                            onPremium: onOpenPaywall,
                            onUndo: { onUndoMemory(message) }
                        )
                    }
                }
                .padding(16)
                .paperSheet(cornerRadius: 20)
                
                Spacer(minLength: 32)
            }
        }
    }
}

// MARK: - Индикатор размышления ИИ (Thinking Bubble)

struct AIChatThinkingRow: View {
    let language: AppLanguage
    let accentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    
    var body: some View {
        HStack {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(accentColor)
                    .scaleEffect(0.9)
                
                Text("ai_searching_answer".localized(for: language))
                    .font(PaperFont.font(size: 13, weight: .medium))
                    .foregroundColor(Paper.inkSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .paperSheet(cornerRadius: 18)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
            
            Spacer(minLength: 40)
        }
    }
}

// MARK: - ЭКРАН ТОЛКОВАНИЯ (Explanation View)
