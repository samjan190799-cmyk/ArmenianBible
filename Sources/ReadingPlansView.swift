import SwiftUI

// MARK: - Вид плана
extension ReadingPlan {
    /// Краска ниши: Евангелия синие, как арки Нового Завета в чтении
    var pigment: LuysPigment {
        switch category {
        case .gospels: return .lapis
        case .psalms: return .garnet
        case .wisdom: return .amber
        case .epistles: return .plum
        }
    }

    var symbol: String {
        switch category {
        case .gospels: return "cross"
        case .psalms: return "music.note"
        case .wisdom: return "lightbulb"
        case .epistles: return "envelope"
        }
    }

    /// «30 дней»
    func length(for language: AppLanguage) -> String {
        "\(daysCount) " + "days_suffix".localized(for: language)
    }
}

// MARK: - Главный экран Планов Чтения Библии
struct ReadingPlansCatalogView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var planManager = ReadingPlanManager.shared
    @ObservedObject private var bibleManager = BibleManager.shared

    @State private var selectedPlanForDetail: ReadingPlan? = nil
    @State private var isShowingPomegranateSanctuary: Bool = false

    private var language: AppLanguage {
        bibleManager.appLanguage
    }

    /// Планы, кроме того, который человек читает сейчас: он стоит выше отдельно
    private var otherPlans: [ReadingPlan] {
        ReadingPlan.allPlans.filter { $0.id != planManager.activePlan?.id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 26) {
                        LuysScreenHeader(
                            art: .readingPlan,
                            title: "reading_plans_title".localized(for: language),
                            language: language
                        )

                        if let activePlan = planManager.activePlan {
                            activePlanCard(activePlan)
                        }

                        LuysGroup(language: language) {
                            streakRow
                        }

                        LuysGroup(
                            title: planManager.activePlan == nil ? nil : language.pick(hy: "Այլ ծրագրեր", ru: "Другие планы", en: "Other plans"),
                            language: language
                        ) {
                            ForEach(otherPlans) { plan in
                                planRow(plan)
                                if plan.id != otherPlans.last?.id {
                                    LuysDivider(inset: 67)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
            .onAppear { Funnel.track("feature_used", ["feature": "plans_opened"]) }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) {
                    Haptics.impact(.light)
                    dismiss()
                }
            }
            .sheet(item: $selectedPlanForDetail) { plan in
                ReadingPlanDetailView(plan: plan, onOpenReading: { target in
                    dismiss()
                    planManager.openReadingInBible(target: target)
                })
            }
            .sheet(isPresented: $isShowingPomegranateSanctuary) {
                PomegranateSanctuarySheetView()
            }
        }
    }

    // MARK: - Дни подряд: ведут к Гранатовому древу, которое от них растёт
    private var streakRow: some View {
        let isActive = planManager.currentStreak > 0
        return Button {
            bibleManager.triggerHapticImpact(.medium)
            isShowingPomegranateSanctuary = true
        } label: {
            LuysRow(
                title: "\(planManager.currentStreak) " + "streak_days_suffix".localized(for: language),
                caption: isActive
                    ? "streak_active_message".localized(for: language)
                    : "streak_start_message".localized(for: language)
            ) {
                LuysIconNiche(symbol: "flame", pigment: .garnet)
            } trailing: {
                HStack(spacing: 10) {
                    if planManager.bestStreak > 0 {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("\(planManager.bestStreak)")
                                .font(PaperFont.font(size: 16, weight: .semibold).monospacedDigit())
                                .foregroundColor(Paper.ink)
                            Text("streak_record_label".localized(for: language))
                                .font(PaperFont.font(size: 12.5))
                                .foregroundColor(Paper.inkSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    LuysChevron()
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    // MARK: - Карточка активного плана
    private func activePlanCard(_ plan: ReadingPlan) -> some View {
        let nextDay = planManager.nextIncompleteDay(for: plan.id)
        let isFinished = planManager.completedDaysCount(for: plan.id) >= plan.daysCount
        return VStack(spacing: 16) {
            HStack(spacing: 14) {
                LuysIconNiche(symbol: plan.symbol, pigment: plan.pigment, width: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("active_plan_header".localized(for: language))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.gold)
                    Text(plan.title(for: language))
                        .font(PaperFont.font(size: 18, weight: .semibold))
                        .foregroundColor(Paper.ink)
                    if let day = nextDay, !isFinished {
                        Text("\("day_label".localized(for: language)) \(day.dayNumber): \(day.title(for: language))")
                            .font(PaperFont.font(size: 14.5))
                            .foregroundColor(Paper.inkSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            PlanProgress(plan: plan)

            VStack(spacing: 4) {
                if let day = nextDay, !isFinished {
                    Button("read_today_button".localized(for: language)) {
                        dismiss()
                        planManager.openReadingInBible(target: day.target)
                    }
                    .buttonStyle(LuysButtonStyle())
                }

                Button {
                    Haptics.impact(.light)
                    selectedPlanForDetail = plan
                } label: {
                    Text("view_plan_button".localized(for: language))
                        .font(PaperFont.font(size: 15.5, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .paperSheet(cornerRadius: 22)
    }

    // MARK: - Строка плана
    private func planRow(_ plan: ReadingPlan) -> some View {
        let completed = planManager.completedDaysCount(for: plan.id)
        return Button {
            Haptics.impact(.light)
            selectedPlanForDetail = plan
        } label: {
            LuysRow(title: plan.title(for: language), caption: plan.desc(for: language)) {
                LuysIconNiche(symbol: plan.symbol, pigment: plan.pigment)
            } trailing: {
                HStack(spacing: 8) {
                    Text(completed > 0 ? "\(completed) / \(plan.daysCount)" : "\(plan.daysCount)")
                        .font(PaperFont.font(size: 14, weight: .medium).monospacedDigit())
                        .foregroundColor(completed > 0 ? Paper.gold : Paper.inkSecondary)
                        .accessibilityLabel(Text(plan.length(for: language)))
                    LuysChevron()
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }
}

// MARK: - Сколько дней прочитано
private struct PlanProgress: View {
    let plan: ReadingPlan

    @ObservedObject private var planManager = ReadingPlanManager.shared

    var body: some View {
        HStack(spacing: 12) {
            LuysProgressBar(fraction: planManager.progress(for: plan.id), height: 5)
                .animation(PaperMotion.animation(PaperMotion.appear), value: planManager.progress(for: plan.id))
            Text("\(planManager.completedDaysCount(for: plan.id)) / \(plan.daysCount)")
                .font(PaperFont.font(size: 14, weight: .medium).monospacedDigit())
                .foregroundColor(Paper.inkSecondary)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Детальный экран плана чтения
struct ReadingPlanDetailView: View {
    let plan: ReadingPlan
    let onOpenReading: (PlanReadingTarget) -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var planManager = ReadingPlanManager.shared
    @ObservedObject private var bibleManager = BibleManager.shared

    private var language: AppLanguage {
        bibleManager.appLanguage
    }

    private var isCurrentPlan: Bool {
        planManager.activePlanId == plan.id
    }

    private var isAllCompleted: Bool {
        planManager.completedDaysCount(for: plan.id) >= plan.daysCount
    }

    /// Первый непрочитанный день; когда прочитаны все, выделять нечего
    private var nextDay: ReadingPlanDay? {
        isAllCompleted ? nil : planManager.nextIncompleteDay(for: plan.id)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        VStack(spacing: 14) {
                            LuysIconNiche(symbol: plan.symbol, pigment: plan.pigment, width: 92)
                            LuysScreenTitle(
                                title: plan.title(for: language),
                                subtitle: plan.desc(for: language),
                                language: language
                            )
                        }

                        PlanProgress(plan: plan)
                            .padding(.horizontal, 6)

                        days

                        if isCurrentPlan {
                            stopButton
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    bottomBar
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) {
                    dismiss()
                }
            }
        }
    }

    // MARK: - Главная кнопка: начать план или читать дальше
    @ViewBuilder
    private var bottomBar: some View {
        if !isCurrentPlan {
            LuysBottomBar {
                Button("start_plan_button".localized(for: language)) {
                    Haptics.impact(.soft)
                    withAnimation(PaperMotion.animation(PaperMotion.appear)) {
                        planManager.startPlan(id: plan.id)
                    }
                }
                .buttonStyle(LuysButtonStyle())
            }
        } else if let day = nextDay {
            LuysBottomBar {
                Button("\("read_button".localized(for: language)): \(day.title(for: language))") {
                    open(day)
                }
                .buttonStyle(LuysButtonStyle())
            }
        }
    }

    private var stopButton: some View {
        Button {
            Haptics.impact(.soft)
            withAnimation(PaperMotion.animation(PaperMotion.appear)) {
                planManager.stopActivePlan()
            }
        } label: {
            Text("abandon_plan_button".localized(for: language))
                .font(PaperFont.font(size: 15.5, weight: .medium))
                .foregroundColor(Paper.cinnabar)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func open(_ day: ReadingPlanDay) {
        dismiss()
        onOpenReading(day.target)
    }

    // MARK: - Дни
    private var days: some View {
        LuysGroup(
            title: "reading_schedule_header".localized(for: language),
            note: plan.length(for: language),
            language: language
        ) {
            LazyVStack(spacing: 0) {
                ForEach(plan.days) { day in
                    dayRow(day)
                    if day.dayNumber != plan.days.last?.dayNumber {
                        LuysDivider(inset: 73)
                    }
                }
            }
        }
    }

    /// Арка слева отмечает день прочитанным, строка справа открывает главу
    private func dayRow(_ day: ReadingPlanDay) -> some View {
        let isDone = planManager.isDayCompleted(planId: plan.id, dayNumber: day.dayNumber)
        let isNext = isCurrentPlan && day.dayNumber == nextDay?.dayNumber
        return HStack(spacing: 0) {
            Button {
                Haptics.impact(.soft)
                withAnimation(PaperMotion.animation(PaperMotion.press)) {
                    planManager.toggleDayCompletion(planId: plan.id, dayNumber: day.dayNumber)
                }
            } label: {
                LuysNumberArch(
                    text: "\(day.dayNumber)",
                    look: isDone ? .done(plan.pigment) : (isNext ? .current : .empty),
                    width: 42
                )
                .winterCap()
                .padding(.leading, 16)
                .padding(.trailing, 14)
                .frame(minHeight: 66)
                .contentShape(Rectangle())
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.92))
            .accessibilityLabel(Text("\("day_label".localized(for: language)) \(day.dayNumber)"))
            .accessibilityAddTraits(isDone ? .isSelected : [])

            Button {
                open(day)
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(day.title(for: language))
                            .font(PaperFont.font(size: 16, weight: .medium))
                            .foregroundColor(isDone ? Paper.inkSecondary : Paper.ink)
                        Text(day.desc(for: language))
                            .font(PaperFont.font(size: 13.5))
                            .foregroundColor(Paper.inkSecondary)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if isDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Paper.gold)
                    } else {
                        LuysChevron()
                    }
                }
                .padding(.trailing, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 66)
                .contentShape(Rectangle())
            }
            .buttonStyle(PaperRowButtonStyle())
        }
    }
}
