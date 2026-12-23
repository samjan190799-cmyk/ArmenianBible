import SwiftUI
import WidgetKit

extension SettingsView {
    // MARK: - Настройки: виджеты
    /// Сверху видно, как виджет выглядит; ниже то, из чего он собран: стихи, вид, язык
    var widgetSections: [AnyView] {
        var result: [AnyView] = [
            AnyView(widgetPreviewSection),
            AnyView(widgetCategorySection)
        ]
        if previewWidgetSize == .lockScreen {
            result.append(AnyView(widgetFontSection))
        }
        result.append(AnyView(widgetStyleSection))
        result.append(AnyView(widgetLanguageSection))
        if !candleManager.activeCandles.isEmpty {
            result.append(AnyView(candleWidgetSection))
        }
        result.append(AnyView(widgetActionsSection))
        return result
    }

    private var widgetPreviewSection: some View {
        VStack(spacing: 14) {
            LuysChipStrip {
                ForEach(PreviewWidgetSize.allCases) { size in
                    LuysChip(
                        title: size.localizedTitle(for: selectedLanguage),
                        symbol: size == .lockScreen ? "lock" : nil,
                        isSelected: previewWidgetSize == size
                    ) {
                        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                            previewWidgetSize = size
                        }
                        pickVerseForCurrentSize(size)
                    }
                }
            }
            .padding(.horizontal, -20)

            WidgetPreviewCard(
                size: previewWidgetSize,
                verse: previewVerse,
                language: selectedWidgetLanguage.appLanguage ?? selectedLanguage,
                style: selectedWidgetStyle,
                theme: selectedTheme
            )

            Button {
                Haptics.impact(.light)
                pickVerseForCurrentSize(previewWidgetSize)
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "shuffle")
                        .font(.system(size: 13, weight: .medium))
                    Text("button_random_verse".localized(for: selectedLanguage))
                        .font(PaperFont.font(size: 14.5, weight: .medium))
                }
                .foregroundColor(Paper.gold)
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Какие стихи

    @ViewBuilder
    private var widgetCategorySection: some View {
        switch previewWidgetSize {
        case .small:
            lockCategories(title: selectedLanguage.pick(
                hy: "Գլխավոր էկրանի համարների ոճը",
                ru: "Стиль стихов для Рабочего стола",
                en: "Home Screen Verse Category"
            ))
        case .lockScreen:
            lockCategories(title: "lockscreen_category_title".localized(for: selectedLanguage))
        case .medium:
            homeCategories(title: "widget_medium_category_title".localized(for: selectedLanguage), selected: selectedMediumCategory) { category in
                selectedMediumCategory = category
                manager.setMediumWidgetCategory(category)
                pickVerseForCurrentSize(.medium)
            }
        case .large:
            homeCategories(title: "widget_large_category_title".localized(for: selectedLanguage), selected: selectedLargeCategory) { category in
                selectedLargeCategory = category
                manager.setLargeWidgetCategory(category)
                pickVerseForCurrentSize(.large)
            }
        }
    }

    /// Малый виджет и экран блокировки берут короткие стихи из одного набора
    private func lockCategories(title: String) -> some View {
        LuysGroup(title: title, language: selectedLanguage, isSheet: false) {
            FlowLayout(spacing: 8, lineSpacing: 0) {
                ForEach(LockScreenCategory.allCases) { category in
                    let isLocked = category.isPremiumRequired && !subscriptionManager.isPremium
                    LuysChip(
                        title: category.localizedTitle(for: selectedLanguage),
                        symbol: isLocked ? "lock" : nil,
                        isSelected: selectedLockCategory == category
                    ) {
                        guard !isLocked else {
                            isShowingPaywall = true
                            return
                        }
                        selectedLockCategory = category
                        manager.setLockScreenCategory(category)
                        pickVerseForCurrentSize(previewWidgetSize)
                    }
                }
            }
        }
    }

    private func homeCategories(
        title: String,
        selected: HomeWidgetCategory,
        onSelect: @escaping (HomeWidgetCategory) -> Void
    ) -> some View {
        LuysGroup(title: title, language: selectedLanguage, isSheet: false) {
            FlowLayout(spacing: 8, lineSpacing: 0) {
                ForEach(HomeWidgetCategory.allCases) { category in
                    let isLocked = category.isPremiumRequired && !subscriptionManager.isPremium
                    LuysChip(
                        title: category.localizedTitle(for: selectedLanguage),
                        symbol: isLocked ? "lock" : nil,
                        isSelected: selected == category
                    ) {
                        guard !isLocked else {
                            isShowingPaywall = true
                            return
                        }
                        onSelect(category)
                    }
                }
            }
        }
    }

    // MARK: Шрифт, вид, язык

    private var widgetFontSection: some View {
        LuysGroup(
            title: selectedLanguage.pick(hy: "Ֆոնտ", ru: "Шрифт виджета", en: "Widget Font"),
            language: selectedLanguage
        ) {
            ForEach(LockScreenFontDesign.allCases) { design in
                Button {
                    Haptics.selection()
                    selectedLockFontDesign = design
                    manager.setLockScreenFontDesign(design)
                    pickVerseForCurrentSize(.lockScreen)
                } label: {
                    LuysRow(title: design.title(for: selectedLanguage), titleSize: 16) {
                        EmptyView()
                    } trailing: {
                        HStack(spacing: 14) {
                            Text(design.previewText)
                                .font(.system(size: 15, weight: .semibold, design: design.fontDesign))
                                .foregroundColor(Paper.inkSecondary)
                                .accessibilityHidden(true)
                            LuysCheck(isOn: selectedLockFontDesign == design)
                        }
                    }
                }
                .buttonStyle(PaperRowButtonStyle())
                .accessibilityAddTraits(selectedLockFontDesign == design ? .isSelected : [])
                if design != LockScreenFontDesign.allCases.last {
                    LuysDivider(inset: 16)
                }
            }
        }
    }

    /// Два вида, оба бесплатные
    private var widgetStyleSection: some View {
        LuysGroup(
            title: "widget_style_section_title".localized(for: selectedLanguage),
            language: selectedLanguage,
            isSheet: false
        ) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(WidgetVisualStyle.allCases) { style in
                    WidgetStyleCardButton(
                        style: style,
                        isSelected: selectedWidgetStyle == style,
                        selectedLanguage: selectedLanguage
                    ) {
                        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                            selectedWidgetStyle = style
                        }
                        manager.setWidgetVisualStyle(style)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var widgetLanguageSection: some View {
        LuysGroup(title: "widget_language_title".localized(for: selectedLanguage), language: selectedLanguage) {
            ForEach(WidgetLanguage.allCases) { option in
                LuysChoiceRow(title: option.localizedName(for: selectedLanguage), isSelected: selectedWidgetLanguage == option) {
                    selectedWidgetLanguage = option
                    manager.setWidgetLanguage(option)
                }
                if option != WidgetLanguage.allCases.last {
                    LuysDivider(inset: 16)
                }
            }
        }
    }

    // MARK: Кнопки

    private var widgetActionsSection: some View {
        VStack(spacing: 12) {
            // «Обновить все виджеты сейчас»: ответ внизу экрана
            Button {
                Haptics.notify(.success)

                manager.setWidgetVisualStyle(selectedWidgetStyle)
                manager.syncLockScreenWidget()
                // Как и раньше, кнопка меняет цитату на экране блокировки
                QuoteTier.advance([.lockScreen])
                WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
                WidgetCenter.shared.reloadAllTimelines()

                showToast(selectedLanguage.pick(
                    hy: "Բոլոր վիջեթները թարմացված են",
                    ru: "Все виджеты успешно обновлены",
                    en: "All Widgets Updated Successfully"
                ))
            } label: {
                LuysButtonLabel(title: "update_widgets_now_button".localized(for: selectedLanguage), symbol: "arrow.triangle.2.circlepath")
            }
            .buttonStyle(LuysButtonStyle())

            Button {
                Haptics.impact(.light)
                isShowingWidgetInstruction = true
            } label: {
                LuysButtonLabel(title: "widget_instruction_title".localized(for: selectedLanguage), symbol: "questionmark")
            }
            .buttonStyle(LuysButtonStyle(kind: .secondary))
        }
    }
}

// MARK: - Макеты виджетов
/// Как виджет выглядит на экране: тот же фон, те же размеры букв и кнопки, что у настоящего
private struct WidgetPreviewCard: View {
    let size: PreviewWidgetSize
    let verse: BibleVerse
    let language: AppLanguage
    let style: WidgetVisualStyle
    let theme: AccentColorTheme

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            switch size {
            case .lockScreen:
                LockScreenPreviewCardView(
                    verse: verse,
                    language: language,
                    style: style,
                    colorScheme: colorScheme
                )
                
            case .small:
                // Малый 2x2 (StandBy / Small Widget)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "quote.opening")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(style.quoteIconColor(for: colorScheme, accentHex: theme.colorHex))

                        Spacer()

                        Text(verse.reference(for: language))
                            .font(.system(size: 12, weight: .bold, design: style.fontDesign))
                            .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                    }
                    
                    Text(verse.text(for: language))
                        .font(.system(size: 16, weight: .bold, design: style.fontDesign))
                        .lineLimit(4)
                        .minimumScaleFactor(0.8)
                        .lineSpacing(3)
                        .foregroundColor(style.primaryTextColor(for: colorScheme))
                        .padding(.vertical, 2)
                    
                    HStack {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12))
                            Text("widget_pray_done_btn".localized(for: language))
                                .font(.system(size: 11, weight: .semibold, design: style.fontDesign))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                        .cornerRadius(8)
                        
                        Spacer()
                        
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(6)
                            .background(style.buttonBackground(for: colorScheme))
                            .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                            .clipShape(Circle())
                    }
                }
                .padding(14)
                .background(WidgetStyleBackground(style: style, colorScheme: colorScheme))
                .cornerRadius(18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(style.borderStroke(for: colorScheme), lineWidth: 1.4)
                )
                
            case .medium:
                // Средний 4x2 (Medium Widget)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "quote.opening")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(style.quoteIconColor(for: colorScheme, accentHex: theme.colorHex))
                        
                        Spacer()
                        
                        Text(verse.reference(for: language))
                            .font(.system(size: 12.5, weight: .bold, design: style.fontDesign))
                            .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                    }

                    Text(verse.text(for: language))
                        .font(.system(size: 16.5, weight: .bold, design: style.fontDesign))
                        .lineLimit(5)
                        .minimumScaleFactor(0.78)
                        .lineSpacing(3.5)
                        .foregroundColor(style.primaryTextColor(for: colorScheme))
                        .padding(.vertical, 1)

                    Spacer(minLength: 4)

                    HStack(spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .semibold))
                            Text("widget_next_verse_btn".localized(for: language))
                                .font(.system(size: 11, weight: .bold, design: style.fontDesign))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                        .cornerRadius(9)
                        
                        HStack(spacing: 4) {
                            Image(systemName: "heart")
                                .font(.system(size: 10, weight: .semibold))
                            Text("widget_fav_btn".localized(for: language))
                                .font(.system(size: 11, weight: .bold, design: style.fontDesign))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(style.primaryTextColor(for: colorScheme))
                        .cornerRadius(9)
                        
                        HStack(spacing: 4) {
                            Image(systemName: "hands.sparkles.fill")
                                .font(.system(size: 10, weight: .semibold))
                            Text("widget_pray_todo_btn".localized(for: language))
                                .font(.system(size: 11, weight: .bold, design: style.fontDesign))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(theme.color)
                        .cornerRadius(9)
                    }
                }
                .padding(14)
                .background(WidgetStyleBackground(style: style, colorScheme: colorScheme))
                .cornerRadius(18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(style.borderStroke(for: colorScheme), lineWidth: 1.4)
                )
                
            case .large:
                // Большой 4x4 (Large Widget)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "quote.opening")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(style.quoteIconColor(for: colorScheme, accentHex: theme.colorHex))
                        
                        Spacer()

                        Text(verse.reference(for: language))
                            .font(.system(size: 14, weight: .bold, design: style.fontDesign))
                            .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                    }
                    
                    Text(verse.text(for: language))
                        .font(.system(size: 17.5, weight: .bold, design: style.fontDesign))
                        .lineLimit(12)
                        .minimumScaleFactor(0.75)
                        .lineSpacing(4.5)
                        .foregroundColor(style.primaryTextColor(for: colorScheme))
                        .padding(.vertical, 2)
                    
                    Spacer(minLength: 6)
                    
                    HStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                            Text("widget_next_verse_btn".localized(for: language))
                                .font(.system(size: 12, weight: .bold, design: style.fontDesign))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(style.secondaryTextColor(for: colorScheme, accentHex: theme.colorHex))
                        .cornerRadius(10)

                        HStack(spacing: 4) {
                            Image(systemName: "heart")
                                .font(.system(size: 11, weight: .semibold))
                            Text("widget_fav_btn".localized(for: language))
                                .font(.system(size: 12, weight: .bold, design: style.fontDesign))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(style.primaryTextColor(for: colorScheme))
                        .cornerRadius(10)
                        
                        HStack(spacing: 4) {
                            Image(systemName: "hands.sparkles.fill")
                                .font(.system(size: 11, weight: .semibold))
                            Text("widget_pray_todo_btn".localized(for: language))
                                .font(.system(size: 12, weight: .bold, design: style.fontDesign))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(style.buttonBackground(for: colorScheme))
                        .foregroundColor(theme.color)
                        .cornerRadius(10)
                    }
                }
                .padding(16)
                .background(WidgetStyleBackground(style: style, colorScheme: colorScheme))
                .cornerRadius(20)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(style.borderStroke(for: colorScheme), lineWidth: 1.4)
                )
            }
        }
        .shadow(color: Color.black.opacity(0.18), radius: 8, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(verse.text(for: language)), \(verse.reference(for: language))"))
    }
}
