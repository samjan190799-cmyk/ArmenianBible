import SwiftUI

// MARK: - Баннерная Карточка Гранатового Древа Веры на Главном Экране
struct PomegranateTreeBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onOpenSanctuary: () -> Void
    
    @ObservedObject private var treeManager = PomegranateTreeManager.shared
    
    private var eyebrowText: String {
        language == .armenian ? "ՀՈԳԵՎՈՐ ԱՃԻ ՆՌՆԵՆԻ" : (language == .russian ? "ДРЕВО ДУХОВНОГО РОСТА" : "TREE OF SPIRITUAL GROWTH")
    }

    private var streakText: String {
        "\(treeManager.daysStreak) " + (language == .armenian ? "օր Խոսքի մեջ" : (language == .russian ? "дн. в Слове" : "days in Word"))
    }

    private var tasksText: String {
        "\(treeManager.completedTasks.count)/\(treeManager.todayTasks.count) " + (language == .armenian ? "առաջադրանք" : (language == .russian ? "заданий" : "tasks"))
    }

    /// Роса сегодня уже была или дерево ещё ждёт её
    private var dewBadge: HomeCardBadge {
        if treeManager.isWateredToday {
            return HomeCardBadge(text: language.pick(hy: "ՑՈՂ", ru: "РОСА", en: "DEW"), symbol: "drop.fill", color: Paper.inkSecondary)
        }
        return HomeCardBadge(text: language.pick(hy: "ՍՊԱՍՈՒՄ Է", ru: "ЖДЕТ РОСЫ", en: "THIRSTY"), symbol: "drop.triangle.fill")
    }

    var body: some View {
        HomeSectionCard(
            art: .tree(treeManager.currentStage, isThirsty: treeManager.isThirstingForDew),
            eyebrow: eyebrowText,
            title: treeManager.currentStage.title(for: language),
            subtitle: streakText + " · " + tasksText,
            status: tasksText,
            badge: dewBadge,
            showsBadgeOnTile: false,
            onOpen: onOpenSanctuary
        )
        .onAppear {
            treeManager.refreshTasksForToday()
            treeManager.refreshDewAndStreakStatus()
        }
    }
}
