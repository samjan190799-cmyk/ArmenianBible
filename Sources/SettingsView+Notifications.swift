import SwiftUI

// MARK: - Настройки: напоминания
extension SettingsView {
    var spiritualNotificationsSection: some View {
        let language = selectedLanguage
        return LuysGroup(text: note("notification_section_desc"), language: language) {
            // 1. Утренний стих дня
            LuysToggleRow(
                symbol: "sun.max",
                pigment: .amber,
                title: "notification_morning_title".localized(for: language),
                caption: "notification_morning_desc".localized(for: language),
                isOn: reminderSwitch($morningNotificationsEnabled, onChange: handleMorningToggle)
            )
            if morningNotificationsEnabled {
                reminderTime($morningNotificationTime) { manager.setMorningNotificationTime($0) }
            }
            LuysDivider(inset: 67)

            // 2. Вечерняя молитва и покой
            LuysToggleRow(
                symbol: "moon.stars",
                pigment: .lapis,
                title: "notification_evening_title".localized(for: language),
                caption: "notification_evening_desc".localized(for: language),
                isOn: reminderSwitch($eveningNotificationsEnabled, onChange: handleEveningToggle)
            )
            if eveningNotificationsEnabled {
                reminderTime($eveningNotificationTime) { manager.setEveningNotificationTime($0) }
            }
            LuysDivider(inset: 67)

            // 3. Церковные праздники и посты ААЦ
            LuysToggleRow(
                symbol: "cross.fill",
                pigment: .garnet,
                title: "notification_church_calendar_title".localized(for: language),
                caption: "notification_church_calendar_desc".localized(for: language),
                isOn: reminderSwitch($churchFeastsNotificationsEnabled, onChange: handleChurchFeastsToggle)
            )
            LuysDivider(inset: 67)

            // 4. План чтения и стрик
            LuysToggleRow(
                symbol: "book",
                pigment: .moss,
                title: "notification_reading_plan_title".localized(for: language),
                caption: "notification_reading_plan_desc".localized(for: language),
                isOn: reminderSwitch($readingPlanNotificationsEnabled, onChange: handleReadingPlanToggle)
            )
            if readingPlanNotificationsEnabled {
                reminderTime($readingPlanNotificationTime) { manager.setReadingPlanNotificationTime($0) }
            }
        }
        .animation(PaperMotion.animation(PaperMotion.appear), value: morningNotificationsEnabled)
        .animation(PaperMotion.animation(PaperMotion.appear), value: eveningNotificationsEnabled)
        .animation(PaperMotion.animation(PaperMotion.appear), value: readingPlanNotificationsEnabled)
    }

    /// Выключатель зовёт обработчик только от руки человека: значения, поставленные при открытии страницы, ничего не меняют
    private func reminderSwitch(_ state: Binding<Bool>, onChange: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(
            get: { state.wrappedValue },
            set: { newValue in
                Haptics.impact(.light)
                state.wrappedValue = newValue
                onChange(newValue)
            }
        )
    }

    private func reminderTime(_ time: Binding<Date>, onChange: @escaping (Date) -> Void) -> some View {
        DatePicker(
            "notification_time_title".localized(for: selectedLanguage),
            selection: Binding(
                get: { time.wrappedValue },
                set: { newTime in
                    time.wrappedValue = newTime
                    onChange(newTime)
                }
            ),
            displayedComponents: .hourAndMinute
        )
        .font(PaperFont.font(size: 14.5))
        .foregroundColor(Paper.inkSecondary)
        .tint(Paper.gold)
        .padding(.leading, 67)
        .padding(.trailing, 16)
        .padding(.bottom, 12)
        .transition(.opacity)
    }

    /// Текст молитвы: современный армянский или грабар (экран «Молитвы по часам» и вечернее уведомление)
    @ViewBuilder
    var prayerTextSection: some View {
        if selectedLanguage == .armenian {
            PrayerTextRegisterCard(language: selectedLanguage)
        }
    }

    func handleMorningToggle(_ newVal: Bool) {
        manager.setMorningNotificationsEnabled(newVal)
        if newVal {
            manager.requestNotificationPermission { granted in
                if !granted {
                    self.morningNotificationsEnabled = false
                    manager.setMorningNotificationsEnabled(false)
                }
            }
        }
    }
    
    func handleEveningToggle(_ newVal: Bool) {
        manager.setEveningNotificationsEnabled(newVal)
        if newVal {
            manager.requestNotificationPermission { granted in
                if !granted {
                    self.eveningNotificationsEnabled = false
                    manager.setEveningNotificationsEnabled(false)
                }
            }
        }
    }
    
    func handleChurchFeastsToggle(_ newVal: Bool) {
        manager.setChurchFeastsNotificationsEnabled(newVal)
        if newVal {
            manager.requestNotificationPermission { granted in
                if !granted {
                    self.churchFeastsNotificationsEnabled = false
                    manager.setChurchFeastsNotificationsEnabled(false)
                }
            }
        }
    }
    
    func handleReadingPlanToggle(_ newVal: Bool) {
        manager.setReadingPlanNotificationsEnabled(newVal)
        if newVal {
            manager.requestNotificationPermission { granted in
                if !granted {
                    self.readingPlanNotificationsEnabled = false
                    manager.setReadingPlanNotificationsEnabled(false)
                }
            }
        }
    }
}

// MARK: - Настройки: стих дня
extension SettingsView {
    var verseSourceScopeSection: some View {
        LuysGroup(
            title: "verse_source_scope_title".localized(for: selectedLanguage),
            text: note("verse_source_scope_description"),
            language: selectedLanguage
        ) {
            ForEach(VerseSourceScope.allCases) { scope in
                LuysChoiceRow(
                    title: scope.title(for: selectedLanguage),
                    symbol: scope.nicheSymbol,
                    pigment: scope.pigment,
                    isSelected: selectedScope == scope
                ) {
                    selectedScope = scope
                    manager.updateVerseSourceScope(scope)
                }
                if scope != VerseSourceScope.allCases.last {
                    LuysDivider(inset: 67)
                }
            }
        }
    }

    var contentTypeSection: some View {
        LuysGroup(
            title: "content_type_title".localized(for: selectedLanguage),
            text: note("content_type_description"),
            language: selectedLanguage
        ) {
            ForEach(TextCategory.allCases) { category in
                LuysChoiceRow(title: category.localizedTitle(for: selectedLanguage), isSelected: selectedCategory == category) {
                    selectedCategory = category
                    manager.setSelectedCategory(category)
                }
                if category != TextCategory.allCases.last {
                    LuysDivider(inset: 16)
                }
            }
        }
    }

    var updateIntervalSection: some View {
        LuysGroup(
            title: "update_interval_title".localized(for: selectedLanguage),
            text: note("update_interval_description"),
            language: selectedLanguage
        ) {
            ForEach(UpdateInterval.allCases) { interval in
                LuysChoiceRow(title: interval.localizedTitle(for: selectedLanguage), isSelected: selectedInterval == interval) {
                    selectedInterval = interval
                    manager.setUpdateInterval(interval)
                }
                if interval != UpdateInterval.allCases.last {
                    LuysDivider(inset: 16)
                }
            }
        }
    }
}

private extension VerseSourceScope {
    var nicheSymbol: String {
        switch self {
        case .allBible: return "book"
        case .gospels: return "cross.fill"
        case .newTestament: return "text.book.closed"
        case .psalmsProverbs: return "scroll"
        case .goldenVerses: return "sparkles"
        }
    }

    var pigment: LuysPigment {
        switch self {
        case .allBible: return .moss
        case .gospels: return .lapis
        case .newTestament: return .lapis
        case .psalmsProverbs: return .garnet
        case .goldenVerses: return .amber
        }
    }
}
