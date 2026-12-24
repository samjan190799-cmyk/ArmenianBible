import SwiftUI

// MARK: - Настройки: язык и внешний вид
extension SettingsView {
    // MARK: Язык

    var appLanguageSection: some View {
        let language = selectedLanguage
        return VStack(spacing: 28) {
            LuysGroup(text: note("ai_language_description"), language: language) {
                ForEach(AppLanguage.allCases) { option in
                    LuysChoiceRow(title: option.displayName, isSelected: selectedLanguage == option) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            selectedLanguage = option
                            manager.setAppLanguage(option)
                            manager.forceRefreshUI()
                        }
                    }
                    if option != AppLanguage.allCases.last {
                        LuysDivider(inset: 16)
                    }
                }
            }

            if language == .armenian {
                LuysGroup(
                    title: "cards_translation_title".localized(for: language),
                    text: "cards_translation_desc".localized(for: language),
                    language: language,
                    isSheet: false
                ) {
                    Picker("cards_translation_title", selection: $selectedArmenianEdition) {
                        Text("edition_ararat_badge".localized(for: language))
                            .tag(ArmenianBibleEdition.ararat)
                        Text("edition_echmiadzin_badge".localized(for: language))
                            .tag(ArmenianBibleEdition.echmiadzin)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedArmenianEdition) { newEdition in
                        // Страница при открытии сама ставит сохранённое значение: это не выбор человека
                        guard newEdition != manager.armenianEdition else { return }
                        Haptics.impact(.soft)
                        manager.setArmenianEdition(newEdition)
                        manager.forceRefreshUI()
                    }
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: Тема

    var appearanceModeSection: some View {
        LuysGroup(title: "appearance_section_title".localized(for: selectedLanguage), language: selectedLanguage, isSheet: false) {
            Picker("appearance_section_title", selection: $selectedAppearanceMode) {
                ForEach(AppAppearanceMode.allCases) { mode in
                    Text(mode.localizedName(for: selectedLanguage))
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: selectedAppearanceMode) { newMode in
                guard newMode != manager.appearanceMode else { return }
                Haptics.impact(.light)
                manager.setAppearanceMode(newMode)
            }
        }
    }

    // MARK: Новогоднее оформление

    /// Снег во всём приложении, еловые ветви и поздравление в шапке Главной (WinterSeason.swift)
    var winterDecorSection: some View {
        let language = selectedLanguage
        return LuysGroup(language: language) {
            LuysToggleRow(
                symbol: "snowflake",
                pigment: .lapis,
                title: language.pick(hy: "Ամանորյա ձևավորում", ru: "Новогоднее оформление", en: "New Year decorations"),
                caption: language.pick(
                    hy: "Ձյուն ամբողջ հավելվածում և եղևնու ճյուղեր գլխավոր էկրանին մինչև հունվարի 14-ը։ Թափահարեք հեռախոսը, և ձյունը կթափվի",
                    ru: "Снег во всём приложении и еловые ветви на Главной, до 14 января. Встряхните телефон, и снег осыплется",
                    en: "Snow throughout the app and fir branches on the Home screen until January 14. Shake your phone and the snow falls off"
                ),
                isOn: Binding(
                    get: { isWinterDecorOn },
                    set: { newValue in
                        Haptics.impact(.light)
                        isWinterDecorOn = newValue
                        // Снег идёт и над самими Настройками: он появляется и пропадает сразу
                        WinterWeather.shared.refresh()
                    }
                )
            )
        }
    }

    // MARK: Карточка стиха и вид Главной

    /// Вид карточки стиха на Главной: выбранный действует и в светлой, и в тёмной теме
    var verseCardStyleSection: some View {
        let current = VerseCardStyle.resolved(verseCardStyleRaw)
        return LuysGroup(title: "verse_card_style_title".localized(for: selectedLanguage), language: selectedLanguage, isSheet: false) {
            HStack(spacing: 12) {
                ForEach(VerseCardStyle.allCases) { style in
                    sampleCard(title: style.localizedName(for: selectedLanguage), isSelected: current == style) {
                        verseCardStyleRaw = style.rawValue
                    } sample: {
                        VerseCardStyleSample(style: style)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Вид Главной: список (как был) или квадратные плитки по две в ряд
    var homeLayoutSection: some View {
        let current = HomeLayoutStyle.resolved(homeLayoutRaw)
        return LuysGroup(title: "home_layout_title".localized(for: selectedLanguage), language: selectedLanguage, isSheet: false) {
            HStack(spacing: 12) {
                ForEach(HomeLayoutStyle.allCases) { style in
                    sampleCard(title: style.localizedName(for: selectedLanguage), isSelected: current == style) {
                        homeLayoutRaw = style.rawValue
                    } sample: {
                        HomeLayoutSample(style: style)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Набросок и подпись: у выбранного золотой ободок
    private func sampleCard<Sample: View>(
        title: String,
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        @ViewBuilder sample: () -> Sample
    ) -> some View {
        Button {
            Haptics.selection()
            onSelect()
        } label: {
            VStack(spacing: 12) {
                sample()
                Text(title)
                    .font(PaperFont.font(size: 14, weight: .medium))
                    .foregroundColor(isSelected ? Paper.ink : Paper.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 16)
            .padding(.horizontal, 10)
            .paperSheet(cornerRadius: 20, hasSnow: false)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Paper.gold, lineWidth: 1.5)
                    .opacity(isSelected ? 1 : 0)
            )
            .winterDrift(cornerRadius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.97))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Цвет

    var colorThemeSection: some View {
        LuysGroup(title: "theme_section_title".localized(for: selectedLanguage), language: selectedLanguage) {
            HStack(spacing: 0) {
                ForEach(AccentColorTheme.allCases) { theme in
                    let isSelected = selectedTheme == theme
                    // В светлой теме кружок показывает цвет, которым и правда рисуются кнопки на пергаменте
                    let swatch = colorScheme == .light ? theme.fillColor : Color(hex: theme.colorHex)
                    Button {
                        Haptics.impact(.light)
                        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                            selectedTheme = theme
                            manager.setAccentTheme(theme)
                        }
                    } label: {
                        Circle()
                            .fill(swatch)
                            .frame(width: 34, height: 34)
                            .overlay {
                                Circle()
                                    .stroke(Paper.gold, lineWidth: 1.6)
                                    .frame(width: 44, height: 44)
                                    .opacity(isSelected ? 1 : 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.92))
                    .accessibilityLabel(Text(theme.localizedName(for: selectedLanguage)))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
        }
    }

    // MARK: Иконка

    var appIconSection: some View {
        LuysGroup(
            title: "settings_app_icon_title".localized(for: selectedLanguage),
            text: "settings_app_icon_subtitle".localized(for: selectedLanguage),
            language: selectedLanguage,
            isSheet: false
        ) {
            if let errorMsg = appIconManager.errorMessage {
                HStack(spacing: 10) {
                    Text(errorMsg)
                        .font(PaperFont.font(size: 13.5))
                        .foregroundColor(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("OK") {
                        appIconManager.clearError()
                    }
                    .buttonStyle(LuysButtonStyle(kind: .secondary, isWide: false))
                }
                .padding(14)
                .paperSheet(cornerRadius: 20)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(AppIconOption.choices(current: appIconManager.currentOption)) { option in
                        iconOption(option)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
            }
            .padding(.horizontal, -20)
        }
    }

    private func iconOption(_ option: AppIconOption) -> some View {
        let isSelected = appIconManager.currentOption == option
        let isLocked = option.isPremium && !subscriptionManager.isPremium
        return Button {
            Haptics.impact(.soft)
            _ = withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                appIconManager.selectIcon(option) {
                    isShowingPaywall = true
                }
            }
        } label: {
            VStack(spacing: 9) {
                Image(option.assetPreviewName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(SanctuaryPalette.border, lineWidth: 1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .stroke(Paper.gold, lineWidth: 1.8)
                            .padding(-4)
                            .opacity(isSelected ? 1 : 0)
                    )
                    .overlay(alignment: .topTrailing) {
                        if isLocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(Paper.onGold)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(Paper.goldFill))
                                .offset(x: 6, y: -6)
                        }
                    }
                Text(option.title(for: selectedLanguage))
                    .font(PaperFont.font(size: 13, weight: .medium))
                    .foregroundColor(isSelected ? Paper.ink : Paper.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .frame(width: 84)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(Text(isLocked ? "Luys Premium" : ""))
    }
}

// MARK: - Набросок Главной для настроек: строки списком или квадратные плитки
private struct HomeLayoutSample: View {
    let style: HomeLayoutStyle

    private var tileFill: Color { Paper.fillMuted }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Group {
            if style == .list {
                VStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Paper.gold.opacity(0.7))
                                .frame(width: 14, height: 14)
                            VStack(alignment: .leading, spacing: 3) {
                                Capsule().fill(Paper.inkSecondary).frame(width: 40, height: 3)
                                Capsule().fill(Paper.inkTertiary).frame(width: 28, height: 3)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 20)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(tileFill))
                    }
                }
                .padding(8)
            } else {
                VStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 6) {
                            ForEach(0..<2, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 3) {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(Paper.gold.opacity(0.7))
                                        .frame(width: 12, height: 12)
                                    Spacer(minLength: 0)
                                    Capsule().fill(Paper.inkSecondary).frame(width: 30, height: 3)
                                    Capsule().fill(Paper.inkTertiary).frame(width: 22, height: 3)
                                }
                                .padding(6)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(tileFill))
                            }
                        }
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 96, height: 88)
        .background(Paper.sheet)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Paper.hairline, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

// MARK: - Набросок карточки стиха для настроек: где фото, а где стих
/// Рама настоящая, уменьшенная (HomeVerseWindow.swift), вместо фото небо, вместо стиха полоски
private struct VerseCardStyleSample: View {
    let style: VerseCardStyle

    private static let size = CGSize(width: 96, height: 104)
    /// Сколько у вида «фото сверху» занимает само фото
    private static let photoHeight: CGFloat = 60

    private var sky: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.45, green: 0.58, blue: 0.74), Color(red: 0.07, green: 0.10, blue: 0.17)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func textLines(_ color: Color) -> some View {
        VStack(spacing: 5) {
            Capsule().fill(color).frame(width: 52, height: 3.5)
            Capsule().fill(color).frame(width: 60, height: 3.5)
            Capsule().fill(color).frame(width: 40, height: 3.5)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if style == .full {
                sky
                    .padding(2)
                    .overlay(HomeWindowFrame(isClosed: true).equatable())
                    .overlay(alignment: .bottom) {
                        textLines(CinematicPalette.text)
                            .padding(.bottom, 14)
                    }
            } else {
                sky
                    .padding([.top, .horizontal], 2)
                    .overlay(HomeWindowFrame(isClosed: false).equatable())
                    .frame(height: Self.photoHeight)
                textLines(Paper.inkSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(
            HomeWindowCardShape()
                .fill(Paper.sheet)
                .overlay(HomeWindowCardShape().strokeBorder(Paper.hairline, lineWidth: 1))
        )
        .accessibilityHidden(true)
    }
}
