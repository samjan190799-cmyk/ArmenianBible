import SwiftUI

// MARK: - Полноэкранный Экран «Гранатовый Сад Веры» (Pomegranate Sanctuary View)
struct PomegranateSanctuarySheetView: View {
    @ObservedObject var treeManager = PomegranateTreeManager.shared
    @ObservedObject var bibleManager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var showingFruitDetail: SpiritualFruit? = nil
    @State private var showingStageDetail: PomegranateStage? = nil
    @State private var isShowingGrowthGuide: Bool = false
    @State private var dewAnimationPulse: Bool = false
    @State private var isSparkBurstActive: Bool = false
    @State private var shareItem: ShareItem? = nil
    // Заход на экран древа пишется в статистику один раз за показ
    @State private var openTracked: Bool = false
    
    private var language: AppLanguage {
        bibleManager.appLanguage
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 26) {
                            stageHeader

                            tree(scrollToTasks: {
                                withAnimation(.easeInOut(duration: 0.45)) {
                                    proxy.scrollTo("tasks", anchor: .top)
                                }
                            })
                            
                            today
                            
                            dailyTasks
                                .id("tasks")
                            
                            growth

                            spiritualFruits

                            promiseVerse
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 2)
                        .padding(.bottom, 32)
                        .frame(maxWidth: 640)
                        .frame(maxWidth: .infinity)
                    }
                    .onAppear {
                        // Для CI: -pomegranate_scroll tasks прокручивает экран к заданиям дня
                        if UserDefaults.standard.string(forKey: "pomegranate_scroll") == "tasks" {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo("tasks", anchor: .top) }
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                treeManager.refreshDewAndStreakStatus()
                treeManager.refreshTasksForToday()
                // Задания засчитываются и без захода сюда, поэтому сам заход пишем отдельно: раз за показ экрана
                if !openTracked {
                    openTracked = true
                    Funnel.track("feature_used", ["feature": "tree_opened"])
                }
            }
            .toolbar {
                LuysCloseItem(language: language) {
                    bibleManager.triggerHapticImpact(.light)
                    dismiss()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        bibleManager.triggerHapticImpact(.medium)
                        shareGardenAsCard()
                    } label: {
                        LuysBarIcon(symbol: "square.and.arrow.up")
                    }
                    .accessibilityLabel(Text(language.pick(hy: "Կիսվել", ru: "Поделиться", en: "Share")))
                }
            }
            .sheet(item: $showingFruitDetail) { fruit in
                SpiritualFruitDetailSheetView(fruit: fruit, language: language)
                    .presentationDetents([.fraction(0.72), .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $isShowingGrowthGuide) {
                PomegranateGrowthGuideSheetView(language: language)
                    .presentationDetents([.fraction(0.88), .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $showingStageDetail) { stage in
                PomegranateStageDetailSheetView(stage: stage, currentStage: treeManager.currentStage, currentStreak: treeManager.daysStreak, language: language)
                    .presentationDetents([.fraction(0.68), .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $shareItem) { item in
                ActivityView(activityItems: [item.image])
            }
        }
    }
    
    // MARK: - 1. Название ступени
    private var stageHeader: some View {
        VStack(spacing: 4) {
            LuysScreenTitle(
                title: treeManager.currentStage.title(for: language),
                subtitle: treeManager.currentStage.description(for: language),
                language: language
            )
            Button {
                bibleManager.triggerHapticImpact(.light)
                isShowingGrowthGuide = true
            } label: {
                AIChatLink(title: language.pick(hy: "Ինչպե՞ս է աճում ծառը", ru: "Как растёт дерево?", en: "How does the tree grow?"), size: 15, color: Paper.gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 2. Древо
    private func tree(scrollToTasks: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            ZStack {
                // Древо дорастает от того, каким его видели в прошлый раз, до нынешнего
                PomegranateGrowingTreeView(
                    height: 290,
                    onFruitTapped: { fruitIndex in
                        handleFruitTap(index: fruitIndex)
                    },
                    onDailyFruitTapped: {
                        // Плод дня вырос за задание: показываем, какие задания ещё остались
                        bibleManager.triggerHapticImpact(.light)
                        scrollToTasks()
                    }
                )
                
                // Искры при нажатии на плод
                RubySparkleBurstView(isTriggered: isSparkBurstActive)
                    .offset(y: -60)

                // Рябь омовения росой
                DewRippleView(isTriggered: dewAnimationPulse, color: Paper.lapis)
                    .offset(y: -50)
            }
            .frame(height: 300)
            .padding(.horizontal, -20)
            
            if treeManager.currentStage >= .bloomingTree {
                Text(language.pick(
                    hy: "Հպվեք նռանը՝ պտուղը բացելու համար",
                    ru: "Коснитесь плода, чтобы открыть благословение",
                    en: "Tap any pomegranate to reveal blessing"
                ))
                .font(PaperFont.font(size: 13.5))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: - 3. Роса дня и ступень сада
    private var today: some View {
        VStack(spacing: 0) {
            dewRow
            LuysDivider(inset: 67)
            gardenLevel
        }
        .paperSheet(cornerRadius: 20)
    }

    private var dewRow: some View {
        let isWatered = treeManager.isWateredToday
        return LuysRow(
            title: isWatered
                ? language.pick(hy: "Օրհնված է երկնային ցողով", ru: "Омыто небесной росой", en: "Blessed with Heavenly Dew")
                : language.pick(hy: "Սպասում է առավոտյան ցողի", ru: "Жаждет утренней росы", en: "Awaiting Morning Dew"),
            caption: isWatered
                ? language.pick(hy: "Ձեր աղոթքն ու Խոսքի ընթերցումը սնում են ծառը:", ru: "Слово Божье и молитва питают корни древа.", en: "God's Word and prayer nourish your tree today.")
                : language.pick(hy: "Կարդացեք օրվա համարը կամ վառեք մոմ:", ru: "Прочтите стих дня или зажгите свечу в храме.", en: "Read today's verse or light a prayer candle.")
        ) {
            LuysIconNiche(symbol: isWatered ? "drop.fill" : "drop", pigment: isWatered ? .lapis : .amber)
        } trailing: {
            if isWatered {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Paper.moss)
                    .accessibilityHidden(true)
            } else {
                Button(language.pick(hy: "Ցողել", ru: "Омыть", en: "Water")) {
                    dewAnimationPulse = false
                    withAnimation {
                        dewAnimationPulse = true
                    }
                    treeManager.nourishWithDew(amount: 1)
                }
                .buttonStyle(LuysButtonStyle(isWide: false))
                .fixedSize()
            }
        }
    }
    
    private var gardenLevel: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(language.pick(
                    hy: "Այգու աստիճան \(treeManager.gardenLevel)",
                    ru: "Ступень сада \(treeManager.gardenLevel)",
                    en: "Garden level \(treeManager.gardenLevel)"
                ))
                .font(PaperFont.font(size: 16.5, weight: .medium))
                .foregroundColor(Paper.ink)
                Spacer()
                Text("\(treeManager.seedsIntoLevel) / \(treeManager.seedsForLevel)")
                    .font(PaperFont.font(size: 14, weight: .medium).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
            }

            LuysProgressBar(fraction: Double(treeManager.levelProgress), height: 5)

            Text(language.pick(
                hy: "Յուրաքանչյուր կարդացած գլուխ, մոմ և կատարված առաջադրանք ցող է տալիս: Ընդամենը՝ \(treeManager.totalSeeds)",
                ru: "Каждая прочитанная глава, свеча и выполненное задание дают росинки. Всего собрано: \(treeManager.totalSeeds)",
                en: "Every chapter you read, candle you light and task you finish gives dew. Collected so far: \(treeManager.totalSeeds)"
            ))
            .font(PaperFont.font(size: 13))
            .foregroundColor(Paper.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
    }

    // MARK: - 4. Задания дня
    private var dailyTasks: some View {
        let tasks = treeManager.todayTasks
        let doneCount = tasks.filter { treeManager.completedTasks.contains($0) }.count
        let allDone = !tasks.isEmpty && doneCount == tasks.count
        return VStack(spacing: 12) {
            LuysSectionTitle(
                text: language.pick(hy: "Օրվա առաջադրանքները", ru: "Задания дня", en: "Today's tasks"),
                language: language,
                note: "\(doneCount) / \(tasks.count)"
            )
            .padding(.horizontal, 6)

            VStack(spacing: 0) {
                ForEach(tasks) { task in
                    taskRow(task)
                    LuysDivider(inset: 67)
                }

                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(allDone
                         ? language.pick(
                            hy: "Բոլոր առաջադրանքները կատարված են՝ բոնուսը ստացված է",
                            ru: "Все задания выполнены, награда получена",
                            en: "All tasks are done, the bonus is yours"
                         )
                         : language.pick(
                            hy: "Բոլոր առաջադրանքների համար՝ +\(PomegranateTreeManager.perfectDayBonus) բոնուս ցող",
                            ru: "За все задания дня: ещё +\(PomegranateTreeManager.perfectDayBonus) росинки",
                            en: "For all of today's tasks: another +\(PomegranateTreeManager.perfectDayBonus) dew"
                         ))
                        .foregroundColor(allDone ? Paper.moss : Paper.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if treeManager.perfectDays > 0 {
                        Text(language.pick(
                            hy: "\(treeManager.perfectDays) կատարյալ օր",
                            ru: "\(treeManager.perfectDays) идеальных дн.",
                            en: "\(treeManager.perfectDays) perfect days"
                        ))
                        .foregroundColor(Paper.gold)
                        .fixedSize()
                    }
                }
                .font(PaperFont.font(size: 13.5, weight: .medium))
                .padding(16)
            }
            .paperSheet(cornerRadius: 20)
        }
    }

    private func confirmManualTask(_ task: PomegranateTask) {
        // Та же рябь росы, что у кнопки «Омыть»
        dewAnimationPulse = false
        withAnimation {
            dewAnimationPulse = true
        }
        treeManager.confirmManual(task)
    }

    private func taskRow(_ task: PomegranateTask) -> some View {
        let done = treeManager.completedTasks.contains(task)
        let progress = treeManager.taskProgress[task] ?? 0
        return VStack(alignment: .leading, spacing: 0) {
            LuysRow(
                title: task.title(for: language),
                caption: task.target > 1 ? "\(progress) / \(task.target) · " + task.hint(for: language) : task.hint(for: language),
                titleSize: 16
            ) {
                LuysIconNiche(symbol: done ? "checkmark" : task.icon, pigment: done ? .moss : .amber)
            } trailing: {
                HStack(spacing: 3) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 11))
                    Text("+\(task.dew)")
                        .font(PaperFont.font(size: 14, weight: .semibold))
                }
                .foregroundColor(done ? Paper.moss : Paper.gold)
                .fixedSize()
            }
            // Такие задания приложение проверить не может: подтверждение здесь и есть заход в раздел древа
            if task.isManual && !done {
                Button(language.pick(hy: "Կատարված է", ru: "Выполнено", en: "Done")) {
                    bibleManager.triggerHapticImpact(.medium)
                    confirmManualTask(task)
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary, isWide: false))
                .padding(.leading, 67)
                .padding(.bottom, 12)
            }
        }
    }

    // MARK: - 5. Дни в Слове и шесть стадий
    private var growth: some View {
        let nextTarget = treeManager.currentStage.nextStageTargetDays
        let daysLeft = max(0, nextTarget - treeManager.daysStreak)
        return VStack(spacing: 12) {
            LuysSectionTitle(text: language.pick(hy: "Աճի 6 փուլերը", ru: "6 стадий роста", en: "6 growth stages"), language: language)
                .padding(.horizontal, 6)

            VStack(spacing: 16) {
                VStack(spacing: 9) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(treeManager.daysStreak) " + language.pick(hy: "օր Խոսքի մեջ", ru: "дн. в Слове", en: "days in Word"))
                            .font(PaperFont.font(size: 16.5, weight: .medium))
                            .foregroundColor(Paper.ink)
                        Spacer(minLength: 0)
                        Text(daysLeft > 0
                             ? language.pick(hy: "Եվս \(daysLeft) օր մինչև հաջորդ փուլը", ru: "Еще \(daysLeft) дн. до след. ступени", en: "\(daysLeft) days to next stage")
                             : language.pick(hy: "Բարձրագույն աստիճան", ru: "Высшая ступень благодати", en: "Highest state of grace"))
                            .font(PaperFont.font(size: 13))
                            .foregroundColor(Paper.inkSecondary)
                            .multilineTextAlignment(.trailing)
                    }
                    LuysProgressBar(fraction: Double(treeManager.progressToNextStage), height: 5)
                }
                .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(PomegranateStage.allCases, id: \.rawValue) { stage in
                            stageArch(stage)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            .padding(.vertical, 16)
            .paperSheet(cornerRadius: 20)
        }
    }

    private func stageArch(_ stage: PomegranateStage) -> some View {
        let isCurrent = stage == treeManager.currentStage
        let isAhead = stage > treeManager.currentStage
        return Button {
            bibleManager.triggerHapticImpact(.light)
            showingStageDetail = stage
        } label: {
            VStack(spacing: 6) {
                HomeNiche(art: .tree(stage, isThirsty: false), width: 66)
                    .saturation(isAhead ? 0 : 1)
                    .opacity(isAhead ? 0.45 : 1)
                VStack(spacing: 1) {
                    Text(stage.title(for: language))
                        .font(PaperFont.font(size: 13, weight: isCurrent ? .semibold : .medium))
                        .foregroundColor(isCurrent ? Paper.ink : Paper.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text("\(stage.requiredDays)+ " + language.pick(hy: "օր", ru: "дн", en: "d"))
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(isCurrent ? Paper.gold : Paper.inkTertiary)
                }
                .multilineTextAlignment(.center)
                Capsule()
                    .fill(isCurrent ? Paper.goldFill : Color.clear)
                    .frame(width: 26, height: 2.5)
            }
            .frame(width: 84)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.94))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    // MARK: - 6. Девять плодов Духа (Галатам 5:22-23)
    private var spiritualFruits: some View {
        VStack(spacing: 12) {
            VStack(spacing: 3) {
                LuysSectionTitle(
                    text: language.pick(hy: "Սուրբ Հոգու 9 պտուղները", ru: "9 плодов Святого Духа", en: "9 fruits of the Holy Spirit"),
                    language: language,
                    note: "\(treeManager.visibleFruitsCount) / 9"
                )
                Text(language.pick(hy: "Գաղատացիս 5:22-23", ru: "Послание к Галатам 5:22-23", en: "Galatians 5:22-23"))
                    .font(PaperFont.font(size: 13.5))
                    .foregroundColor(Paper.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 6)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 18) {
                ForEach(Array(treeManager.spiritualFruits.enumerated()), id: \.element.id) { index, fruit in
                    let isUnlocked = index < treeManager.visibleFruitsCount
                    Button {
                        if isUnlocked {
                            handleFruitTap(index: index + 1)
                        } else {
                            bibleManager.triggerHapticImpact(.light)
                        }
                    } label: {
                        VStack(spacing: 8) {
                            PomegranateFruitGlyph(size: 50, isLocked: !isUnlocked)
                            Text(fruit.name(for: language))
                                .font(PaperFont.font(size: 14, weight: .medium))
                                .foregroundColor(isUnlocked ? Paper.ink : Paper.inkTertiary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.92))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 20)
            .paperSheet(cornerRadius: 20)
        }
    }
    
    // MARK: - 7. Библейское слово обетования
    private var promiseVerse: some View {
        VStack(spacing: 8) {
            Text(language == .armenian ?
                 "«Ես եմ որթատունկը, և դուք՝ ճյուղերը: Ով մնում է իմ մեջ, և ես՝ նրա մեջ, նա շատ պտուղ է բերում...»" :
                 (language == .russian ?
                  "«Я есмь Лоза, а вы ветви; кто пребывает во Мне, и Я в нем, тот приносит много плода; ибо без Меня не можете делать ничего.»" :
                  "«I am the vine; you are the branches. If you remain in me and I in you, you will bear much fruit...»"))
                .font(PaperFont.font(size: 16.5))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(16.5, line: 1.5, language: language))
                .fixedSize(horizontal: false, vertical: true)
            
            Text(language.pick(hy: "Յովհաննու 15:5", ru: "От Иоанна 15:5", en: "John 15:5"))
                .font(PaperFont.font(size: 14, weight: .semibold))
                .foregroundColor(Paper.gold)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Обработка тапа на плод
    private func handleFruitTap(index: Int) {
        bibleManager.triggerHapticImpact(.heavy)
        isSparkBurstActive = false
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            isSparkBurstActive = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            if index - 1 < treeManager.spiritualFruits.count {
                showingFruitDetail = treeManager.spiritualFruits[index - 1]
            }
        }
    }
    
    // MARK: - Экспорт открытки Сада Веры для соцсетей
    @MainActor
    private func shareGardenAsCard() {
        let card = PomegranateGardenExportView(
            treeManager: treeManager,
            language: language,
            colorScheme: colorScheme
        )
        
        let hosting = UIHostingController(rootView: card)
        hosting.view.frame = CGRect(x: 0, y: 0, width: 1080, height: 1350)
        hosting.view.backgroundColor = UIColor.clear
        hosting.view.setNeedsLayout()
        hosting.view.layoutIfNeeded()
        
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1080, height: 1350))
        let img = renderer.image { _ in
            hosting.view.drawHierarchy(in: hosting.view.bounds, afterScreenUpdates: true)
        }
        
        self.shareItem = ShareItem(image: img)
    }
}

// MARK: - Модальное Окно Одного Плода Святого Духа (Fruit Detail View)
struct SpiritualFruitDetailSheetView: View {
    let fruit: SpiritualFruit
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ZStack {
            PaperBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // Раскрытый плод граната
                    PomegranateFruitGlyph(size: 112, isOpen: true)
                        .padding(.top, 26)

                    VStack(spacing: 6) {
                        Text(fruit.name(for: language))
                            .font(PaperFont.font(size: 26, weight: .semibold))
                            .foregroundColor(Paper.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(fruit.scriptureRef)
                            .font(PaperFont.font(size: 14, weight: .semibold))
                            .foregroundColor(Paper.gold)
                    }

                    Text(fruit.scripture(for: language))
                        .font(PaperFont.font(size: 18))
                        .foregroundColor(Paper.ink)
                        .lineSpacing(AIChatText.spacing(18, line: 1.5, language: language))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(20)
                        .frame(maxWidth: .infinity)
                        .paperSheet(cornerRadius: 20)

                    Text(fruit.blessing(for: language))
                        .font(PaperFont.font(size: 15.5))
                        .foregroundColor(Paper.inkSecondary)
                        .lineSpacing(AIChatText.spacing(15.5, line: 1.45, language: language))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 8)

                    Button(language.pick(hy: "Փակել", ru: "Принять благословение", en: "Accept Blessing")) {
                        dismiss()
                    }
                    .buttonStyle(LuysButtonStyle())
                    .padding(.top, 4)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Экспортная Карточка для Соцсетей (Pomegranate Garden Export View)
struct PomegranateGardenExportView: View {
    let treeManager: PomegranateTreeManager
    let language: AppLanguage
    let colorScheme: ColorScheme
    
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Paper.page, Paper.sheet, Paper.page],
                startPoint: .top,
                endPoint: .bottom
            )
            
            VStack(spacing: 36) {
                // Заголовок
                VStack(spacing: 8) {
                    Text("LUYS • ARMENIAN BIBLE")
                        .font(PaperFont.font(size: 18, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .tracking(3.0)
                    
                    Text(treeManager.currentStage.title(for: language))
                        .font(PaperFont.font(size: 42, weight: .semibold))
                        .foregroundColor(Paper.ink)
                    
                    Text("\(treeManager.daysStreak) " + (language == .armenian ? "օր Խոսքի մեջ" : (language == .russian ? "дней в Слове" : "days in Word")))
                        .font(PaperFont.font(size: 20, weight: .semibold))
                        .foregroundColor(Paper.cinnabar)
                }
                .padding(.top, 60)
                
                // Дерево
                PomegranateTreeView(
                    stage: treeManager.currentStage,
                    style: .majestic(height: 380),
                    isThirsting: false
                )
                
                // Библейский стих
                VStack(spacing: 12) {
                    Text(language == .armenian ?
                         "«Ես եմ որթատունկը, և դուք՝ ճյուղերը: Ով մնում է իմ մեջ, նա շատ պտուղ է բերում:»" :
                         (language == .russian ?
                          "«Я есмь Лоза, а вы ветви; кто пребывает во Мне, тот приносит много плода.»" :
                          "«I am the vine; you are the branches. If you remain in me you will bear much fruit.»"))
                        .font(PaperFont.font(size: 24, weight: .medium))
                        .foregroundColor(Paper.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 48)
                    
                    Text("Յովհաննու 15:5")
                        .font(PaperFont.font(size: 18, weight: .semibold))
                        .foregroundColor(Paper.gold)
                }
                
                Spacer()
            }
        }
        .frame(width: 1080, height: 1350)
    }
}

// MARK: - Модальное Окно: Руководство по росту Древа (Growth Guide Sheet)
struct PomegranateGrowthGuideSheetView: View {
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        LuysScreenHeader(
                            art: .tree(.treeOfLife, isThirsty: false),
                            title: language.pick(hy: "Ինչպե՞ս է աճում ծառը", ru: "Как растёт Древо веры?", en: "How does the Tree grow?"),
                            subtitle: language.pick(
                                hy: "Հոգևոր աճի նռնենին արտացոլում է ձեր ամենօրյա հոգևոր կյանքը և Աստծո Խոսքի մեջ հաստատուն մնալը:",
                                ru: "Гранатовое Древо духовного роста отражает ваше ежедневное пребывание в Слове Божьем и молитве.",
                                en: "The Spiritual Pomegranate Tree reflects your daily walk with the Word of God and prayer."
                            ),
                            language: language
                        )

                        // Правила роста
                        VStack(alignment: .leading, spacing: 22) {
                            guideRuleCard(
                                icon: "book.fill",
                                pigment: .lapis,
                                title: language == .armenian ? "Ամենօրյա ընթերցում" : (language == .russian ? "Ежедневное чтение Слова" : "Daily Word Reading"),
                                text: language == .armenian ?
                                "Կարդացեք Աստվածաշնչի գլուխները. գլուխը հաշվվում է, երբ նրա վրա մնում եք առնվազն 20 վայրկյան: Օրվա առաջին գործողությունը ծառը ցողում է, և օրերի թիվը մեծանում է 1-ով:" :
                                (language == .russian ?
                                 "Читайте главы Писания: глава засчитывается, когда вы остаётесь на ней хотя бы 20 секунд. Первое за день действие омывает древо и добавляет +1 день." :
                                 "Read chapters of Scripture: a chapter counts once you stay on it for at least 20 seconds. The first action of the day waters the tree and adds +1 day.")
                            )
                        
                            guideRuleCard(
                                icon: "checklist",
                                pigment: .garnet,
                                title: language == .armenian ? "Օրվա առաջադրանքներ" : (language == .russian ? "Задания дня" : "Daily tasks"),
                                text: language == .armenian ?
                                "Ամեն օր չորս առաջադրանք է՝ գլուխ կարդալ, մոմ վառել և ևս երկուսը: Յուրաքանչյուրը ցող է տալիս, իսկ բոլորը միասին՝ բոնուս: Ցողը բարձրացնում է այգու աստիճանը: 7-րդ օրվանից յուրաքանչյուր կատարված առաջադրանքից հետո ծառի վրա նոր նուռ է աճում:" :
                                (language == .russian ?
                                 "Каждый день четыре задания: прочитать главу, зажечь свечу и ещё два. За каждое древо получает росинки, а за все вместе ещё бонус. Росинки поднимают ступень сада. С 7-го дня после каждого выполненного задания на древе вырастает новый гранат." :
                                 "Every day brings four tasks: read a chapter, light a candle and two more. Each one gives dew, and all together give a bonus. Dew raises the garden level. From day 7, a new pomegranate grows on the tree after every finished task.")
                            )
                        
                            guideRuleCard(
                                icon: "drop.fill",
                                pigment: .lapis,
                                title: language == .armenian ? "Երկնային առավոտյան ցող" : (language == .russian ? "Небесная утренняя роса" : "Morning Heavenly Dew"),
                                text: language == .armenian ?
                                "Յուրաքանչյուր նոր օր ծառը ստանում է երկնային ցող: Սեղմեք «Ցողել», կարդացեք գլուխ կամ վառեք մոմ՝ ծառը սնելու համար:" :
                                (language == .russian ?
                                 "Каждое утро дерево ожидает росы. Нажмите «Омыть», прочтите главу или зажгите свечу, чтобы напитать корни благодатью." :
                                 "Every morning the tree receives dew. Tap 'Water', read a chapter or light a candle to nourish its holy roots.")
                            )
                        
                            guideRuleCard(
                                icon: "leaf.arrow.triangle.circlepath",
                                pigment: .moss,
                                title: language == .armenian ? "6 Սրբազան Փուլեր" : (language == .russian ? "6 Ступеней роста" : "6 Growth Stages"),
                                text: language == .armenian ?
                                "Սերմ (1-2 օր), ծիլ (3-6 օր), տնկի (7-13 օր), ծաղկած (14-29 օր), պտղաբեր (30-59 օր), Կենաց Ծառ (60+ օր):" :
                                (language == .russian ?
                                 "Семя (1-2 дн.), росток (3-6 дн.), деревце (7-13 дн.), цветы (14-29 дн.), плоды (30-59 дн.), Древо Жизни (60+ дн.)." :
                                 "Seed (1-2 d), sprout (3-6 d), young tree (7-13 d), blooming (14-29 d), fruitful (30-59 d), Tree of Life (60+ d).")
                            )
                        
                            guideRuleCard(
                                icon: "heart.fill",
                                pigment: .garnet,
                                title: language == .armenian ? "Հոգու 9 Պտուղները (Գաղ. 5:22-23)" : (language == .russian ? "9 Плодов Духа (Гал. 5:22-23)" : "9 Fruits of the Spirit"),
                                text: language == .armenian ?
                                "14-րդ օրվանից ծառի ճյուղերին հասունանում են նռան պտուղները: Սեղմեք նռանը՝ բացելու համար Սիրո, Խնդության, Խաղաղության օրհնությունները:" :
                                (language == .russian ?
                                 "С 14 дня на ветвях созревают настоящие плоды граната. Коснитесь плода, чтобы открыть благословение Любви, Радости, Мира, Веры и других плодов Духа." :
                                 "From day 14, ripe pomegranates appear on the tree. Tap any fruit to reveal holy blessings of Love, Joy, Peace, and Faith.")
                            )
                        
                            guideRuleCard(
                                icon: "shield.lefthalf.filled",
                                pigment: .amber,
                                title: language == .armenian ? "Ողորմության Օրենք (Անմահ Ծառ)" : (language == .russian ? "Закон Милосердия (Дерево не умирает)" : "Law of Grace (Tree Never Dies)"),
                                text: language == .armenian ?
                                "Եթե բաց եք թողել մի օր, ծառը չի մահանում: Այն պարզապես սպասում է ձեր վերադարձին և արթնանում է հենց որ կարդաք Աստծո Խոսքը:" :
                                (language == .russian ?
                                 "Если вы пропустили день, дерево не погибает! Оно лишь ждет росы и сразу оживает, как только вы возвращаетесь к чтению Писания." :
                                 "If you miss a day, the tree does not perish! It only waits for morning dew and revives the moment you return to God's Word.")
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 4)
                    .padding(.bottom, 30)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { dismiss() }
            }
        }
    }
    
    private func guideRuleCard(icon: String, pigment: LuysPigment, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            LuysIconNiche(symbol: icon, pigment: pigment, width: 40)
            
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(Paper.ink)
                Text(text)
                    .font(PaperFont.font(size: 15))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(15, line: 1.45, language: language))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Модальное Окно: Детали выбранной стадии (Stage Detail View)
struct PomegranateStageDetailSheetView: View {
    let stage: PomegranateStage
    let currentStage: PomegranateStage
    let currentStreak: Int
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    
    private var isCompleted: Bool { stage < currentStage }
    private var isCurrent: Bool { stage == currentStage }
    private var isLocked: Bool { stage > currentStage }
    
    var body: some View {
        ZStack {
            PaperBackground()
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    HomeNiche(art: .tree(stage, isThirsty: false), width: 112)
                        .saturation(isLocked ? 0 : 1)
                        .opacity(isLocked ? 0.55 : 1)
                        .padding(.top, 26)

                    VStack(spacing: 6) {
                        LuysScreenTitle(title: stage.title(for: language), subtitle: stage.description(for: language), language: language)
                        status
                            .font(PaperFont.font(size: 15, weight: .semibold))
                            .padding(.top, 4)
                    }
                    
                    VStack(spacing: 0) {
                        fact(
                            title: language.pick(hy: "Պահանջվող ընթերցում", ru: "Требуется дней в Слове", en: "Required days in Word"),
                            value: "\(stage.requiredDays) " + language.pick(hy: "օր անընդմեջ", ru: "дней подряд", en: "consecutive days")
                        )
                        LuysDivider(inset: 16)
                        fact(
                            title: language.pick(hy: "Հասանելի պտուղներ", ru: "Доступно плодов", en: "Available fruits"),
                            value: "\(fruitsUnlocked(for: stage)) / 9"
                        )
                    }
                    .paperSheet(cornerRadius: 20)
                    
                    Button(language.pick(hy: "Լավ", ru: "Понятно", en: "Close")) {
                        dismiss()
                    }
                    .buttonStyle(LuysButtonStyle())
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
    }
    
    /// Пройдена, сейчас здесь или ещё впереди
    @ViewBuilder
    private var status: some View {
        if isCompleted {
            Text(language.pick(hy: "Անցած փուլ", ru: "Пройденный этап", en: "Completed Stage"))
                .foregroundColor(Paper.moss)
        } else if isCurrent {
            Text(language.pick(hy: "Ընթացիկ փուլ", ru: "Текущий этап", en: "Current Stage"))
                .foregroundColor(Paper.gold)
        } else {
            let daysNeeded = max(0, stage.requiredDays - currentStreak)
            Text(language.pick(hy: "Կբացվի \(daysNeeded) օրից", ru: "Откроется через \(daysNeeded) дн.", en: "Unlocks in \(daysNeeded) d"))
                .foregroundColor(Paper.inkSecondary)
        }
    }

    private func fact(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(PaperFont.font(size: 15.5))
                .foregroundColor(Paper.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(value)
                .font(PaperFont.font(size: 15.5, weight: .semibold))
                .foregroundColor(Paper.ink)
                .fixedSize()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
    
    private func fruitsUnlocked(for stage: PomegranateStage) -> Int {
        switch stage {
        case .seed, .sprout: return 0
        case .youngTree: return 1
        case .bloomingTree: return 3
        case .fruitfulTree: return 6
        case .treeOfLife: return 9
        }
    }
}
