import SwiftUI

// MARK: - Настройки: свечи
extension SettingsView {
    /// Зажечь свечу прямо отсюда или войти в притвор
    var sanctuaryCandlesSection: some View {
        let language = selectedLanguage
        let isDailyUsed = candleManager.hasUsedDailyFreeCandle
        return LuysGroup(
            title: language.pick(hy: "Տաճարային Մոմավառություն", ru: "Храмовая молитва и свечи", en: "Sanctuary & Prayer Candles"),
            language: language
        ) {
            candleRow(
                tier: .freeDaily,
                title: language.pick(hy: "Օրական Մոմ", ru: "Ежедневная свеча", en: "Daily Candle"),
                caption: language.pick(hy: "12 ժամ • Ամեն օր հասանելի է անվճար", ru: "12 часов • Доступна каждый день бесплатно", en: "12 hrs • Available free every day"),
                status: isDailyUsed ? language.pick(hy: "Վառված է", ru: "Уже зажжена", en: "Lit Today") : nil,
                pigment: .amber
            )
            LuysDivider(inset: 67)
            candleRow(
                tier: .rewarded,
                title: language.pick(hy: "Աղոթքի Մոմ", ru: "Молитвенная свеча", en: "Prayer Candle"),
                caption: language.pick(hy: "24 ժամ • Premium-ով, անսահմանափակ քանակ", ru: "24 часа • С Premium, без ограничений", en: "24 hrs • With Premium, unlimited"),
                status: nil,
                pigment: .garnet
            )
            LuysDivider(inset: 67)
            Button {
                Haptics.impact(.soft)
                isShowingSanctuarySheet = true
            } label: {
                LuysRow(title: language.pick(
                    hy: "Մտնել Տաճար • Տեսնել բոլոր մոմերը",
                    ru: "Войти в притвор • Все горящие свечи",
                    en: "Enter Sanctuary • View All Candles"
                )) {
                    LuysIconNiche(symbol: "building.columns", pigment: .lapis)
                }
            }
            .buttonStyle(PaperRowButtonStyle())
        }
    }

    private func candleRow(tier: CandleTier, title: String, caption: String, status: String?, pigment: LuysPigment) -> some View {
        Button {
            Haptics.impact(.light)
            selectedCandleTierForDirectLight = tier
        } label: {
            LuysRow(title: title, caption: caption) {
                LuysIconNiche(symbol: "flame", pigment: pigment)
            } trailing: {
                if let status {
                    Text(status)
                        .font(PaperFont.font(size: 13, weight: .medium))
                        .foregroundColor(Paper.gold)
                        .fixedSize()
                } else {
                    LuysChevron()
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    /// Какая из горящих свечей стоит в виджете. Тот же выбор есть на странице «Виджеты»
    @ViewBuilder
    var candleWidgetSection: some View {
        if !candleManager.activeCandles.isEmpty {
            let language = selectedLanguage
            let selectedId = candleManager.selectedWidgetCandleId
            LuysGroup(title: language.pick(hy: "Վիջեթի մոմը", ru: "Свеча на виджете", en: "Candle on Widget"), language: language, isSheet: false) {
                FlowLayout(spacing: 8, lineSpacing: 0) {
                    LuysChip(
                        title: language.pick(hy: "Վերջին մոմը (Ավտո)", ru: "Последняя (Авто)", en: "Latest (Auto)"),
                        isSelected: selectedId == nil || selectedId == "latest"
                    ) {
                        candleManager.setSelectedWidgetCandle(id: nil)
                    }
                    ForEach(candleManager.activeCandles) { candle in
                        LuysChip(
                            title: "\(candle.personName.isEmpty ? candle.intention.title(for: language) : candle.personName) · \(candle.remainingTimeText(for: language))",
                            symbol: "flame",
                            isSelected: selectedId == candle.id.uuidString
                        ) {
                            candleManager.setSelectedWidgetCandle(id: candle.id.uuidString)
                        }
                    }
                }
            }
        }
    }

    /// Молитва на пергаменте и экран блокировки: относятся к свечам, а не к системным настройкам
    var candlePrayerSection: some View {
        let language = selectedLanguage
        return LuysGroup(language: language) {
            ManuscriptSpeedSettingsRow(language: language)
            LuysDivider(inset: 16)
            CandleLockPrayerRow(language: language)
        }
    }
}
