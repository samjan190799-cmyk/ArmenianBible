import SwiftUI

// MARK: - Экран «Память»
// Что помощник помнит и как с человеком говорит: выключатель, списки с удалением, добавление вручную
// (оно не тратит вопрос к ИИ) и «Забыть всё». Открывается из шапки чата и из «Настроек».

struct AIMemoryView: View {
    @ObservedObject private var memory = AIMemoryStore.shared
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    @ObservedObject private var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var addingKind: AIMemoryKind = .rule
    @State private var newText = ""
    @State private var isShowingAdd = false
    @State private var isShowingForgetAll = false
    @State private var isShowingPaywall = false
    /// Запись не поместилась
    @State private var isFull = false

    private var accentColor: Color {
        manager.accentTheme.color
    }

    private func t(_ key: String) -> String {
        key.localized(for: manager.appLanguage)
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                headerView

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        enabledCard

                        if isFull {
                            noteText(t("ai_memory_full"), color: Paper.cinnabar)
                        }

                        rulesSection
                        factsSection
                        recallSection

                        if !memory.items.isEmpty {
                            forgetAllButton
                        }

                        noteText(t("ai_memory_footer"), color: Paper.inkSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
            }
            .frame(maxWidth: 680)
        }
        .preferredColorScheme(manager.appearanceMode.colorScheme)
        .onAppear {
            Funnel.track("feature_used", ["feature": "ai_memory_open"])
        }
        .alert(t(addingKind == .rule ? "ai_memory_add_rule_title" : "ai_memory_add_fact_title"), isPresented: $isShowingAdd) {
            TextField(t(addingKind == .rule ? "ai_memory_add_rule_hint" : "ai_memory_add_fact_hint"), text: $newText)
            Button(t("alert_cancel_button"), role: .cancel) {}
            Button(t("ai_chat_save")) {
                saveNewItem()
            }
        }
        .confirmationDialog(t("ai_memory_forget_all_confirm"), isPresented: $isShowingForgetAll, titleVisibility: .visible) {
            Button(t("ai_memory_forget_all"), role: .destructive) {
                withAnimation(.easeInOut(duration: 0.25)) {
                    memory.removeAll()
                    isFull = false
                }
            }
            Button(t("alert_cancel_button"), role: .cancel) {}
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: "ai_memory")
        }
    }

    // MARK: - Части экрана

    private var headerView: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkSecondary)
                    .padding(9)
                    .background(Paper.sheet)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Paper.ink.opacity(0.08), lineWidth: 1))
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(Text(t("alert_cancel_button")))
            Text(t("ai_memory_title"))
                .font(PaperFont.font(size: 20, weight: .semibold))
                .foregroundColor(Paper.ink)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private var enabledCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { memory.isEnabled }, set: { memory.setEnabled($0) })) {
                Text(t("ai_memory_enabled"))
                    .font(PaperFont.font(size: 15, weight: .semibold))
                    .foregroundColor(Paper.ink)
            }
            .tint(accentColor)

            noteText(t("ai_memory_enabled_desc"), color: Paper.inkSecondary)
        }
        .padding(14)
        .paperSheet(cornerRadius: 14)
    }

    private var rulesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(t("ai_memory_rules_title"))

            let rules = memory.entries(of: .rule)
            if rules.isEmpty {
                noteText(t("ai_memory_rules_empty"), color: Paper.inkSecondary)
            } else {
                ForEach(rules) { item in
                    itemRow(item)
                }
            }

            addButton(.rule)
        }
    }

    private var factsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(t("ai_memory_facts_title"))

            let facts = memory.entries(of: .fact)
            if subscriptionManager.isPremium {
                if facts.isEmpty {
                    noteText(t("ai_memory_facts_empty"), color: Paper.inkSecondary)
                }
            } else {
                premiumButton(t("ai_memory_premium_title"))
                if !facts.isEmpty {
                    noteText(t("ai_memory_premium_inactive"), color: Paper.inkSecondary)
                }
            }

            // Записи остаются видны и без подписки, чтобы их можно было прочитать и удалить
            ForEach(facts) { item in
                itemRow(item)
                    .opacity(subscriptionManager.isPremium ? 1 : 0.6)
            }

            if subscriptionManager.isPremium {
                addButton(.fact)
            }
        }
    }

    /// Прошлые беседы: переключатель (по подписке). Включение спрашивает согласие
    private var recallSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(t("ai_recall_title"))

            if subscriptionManager.isPremium {
                Toggle(isOn: Binding(get: { memory.recall == true }, set: { setRecall($0) })) {
                    Text(t("ai_recall_toggle"))
                        .font(PaperFont.font(size: 14, weight: .medium))
                        .foregroundColor(Paper.ink)
                }
                .tint(accentColor)
                .disabled(!memory.isEnabled)
                .padding(14)
                .paperSheet(cornerRadius: 14)
            } else {
                premiumButton(t("ai_recall_premium"))
            }

            noteText(t("ai_recall_desc"), color: Paper.inkSecondary)
        }
    }

    private func setRecall(_ enabled: Bool) {
        guard enabled else {
            memory.setRecall(false)
            return
        }
        Task { @MainActor in
            if let agreed = await AIServerConsent.askRecall() {
                memory.setRecall(agreed)
            }
        }
    }

    private func premiumButton(_ title: String) -> some View {
        Button {
            Haptics.impact(.soft)
            isShowingPaywall = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Paper.gold)
                Text(title)
                    .font(PaperFont.font(size: 14, weight: .medium))
                    .foregroundColor(Paper.ink)
                    .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Paper.inkSecondary.opacity(0.6))
            }
            .padding(14)
            .paperField(cornerRadius: 14)
        }
        .buttonStyle(ScaleButtonStyle())
    }

    private var forgetAllButton: some View {
        Button {
            Haptics.impact(.soft)
            isShowingForgetAll = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .semibold))
                Text(t("ai_memory_forget_all"))
                    .font(PaperFont.font(size: 13, weight: .semibold))
            }
            .foregroundColor(Paper.cinnabar)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Paper.cinnabar.opacity(0.1))
            .cornerRadius(10)
        }
        .buttonStyle(ScaleButtonStyle())
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(PaperFont.font(size: 14, weight: .semibold))
            .foregroundColor(Paper.ink)
    }

    private func noteText(_ text: String, color: Color) -> some View {
        Text(text)
            .font(PaperFont.font(size: 12))
            .foregroundColor(color)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func itemRow(_ item: AIMemoryItem) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(item.text)
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button {
                Haptics.impact(.light)
                withAnimation(.easeInOut(duration: 0.2)) {
                    memory.remove(item.id)
                    isFull = false
                }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkSecondary)
                    .padding(8)
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(Text(t("ai_chat_delete")))
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .paperSheet(cornerRadius: 12)
    }

    private func addButton(_ kind: AIMemoryKind) -> some View {
        Button {
            Haptics.impact(.light)
            startAdding(kind)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                Text(t("ai_memory_add"))
                    .font(PaperFont.font(size: 13, weight: .semibold))
            }
            .foregroundColor(accentColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(accentColor.opacity(0.12))
            .cornerRadius(10)
        }
        .buttonStyle(ScaleButtonStyle())
    }

    // MARK: - Действия

    /// Перед первой записью человек соглашается, что она будет уходить ИИ
    private func startAdding(_ kind: AIMemoryKind) {
        Task { @MainActor in
            if !AIServerConsent.isMemoryGiven {
                guard await AIServerConsent.ensureMemory() else { return }
                // Окну согласия нужно успеть закрыться, иначе окно ввода не откроется
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
            addingKind = kind
            newText = ""
            isShowingAdd = true
        }
    }

    private func saveNewItem() {
        let text = AIMemoryProtocol.sanitize(newText)
        guard !text.isEmpty else { return }
        let exists = memory.entries(of: addingKind).contains { $0.text.lowercased() == text.lowercased() }
        isFull = memory.add(text, kind: addingKind) == nil && !exists
    }
}

// MARK: - Пометка под ответом ИИ

/// «Запомнено» с отменой, а также почему запись не сохранена
struct AIMemoryNoteView: View {
    let note: AIMemoryNote
    let messageID: UUID
    let language: AppLanguage
    let accentColor: Color
    let onOpen: () -> Void
    let onPremium: () -> Void
    let onUndo: () -> Void

    // Без private: иначе вызов из AIChatComponents.swift может не увидеть инициализатор
    @ObservedObject var memory = AIMemoryStore.shared
    @ObservedObject var subscriptionManager = SubscriptionManager.shared
    @ObservedObject var chats = AIChatStore.shared

    private func t(_ key: String) -> String {
        key.localized(for: language)
    }

    /// Что из добавленного этим ответом ещё в памяти
    private var saved: [AIMemoryItem] {
        memory.items.filter { note.addedIDs.contains($0.id) }
    }

    private var needsPremium: Bool {
        note.needsPremium && !subscriptionManager.isPremium
    }

    /// Названия прошлых бесед, места из которых были приложены к вопросу (удалённые не показываются)
    private var recalledTitles: [String] {
        note.recalledIDs.compactMap { id in
            chats.summaries.first(where: { $0.id == id })?.title
        }
    }

    private var hasContent: Bool {
        note.isUndone || !saved.isEmpty || note.removedCount > 0 || needsPremium || note.isFull || note.isDeclined || !recalledTitles.isEmpty
    }

    var body: some View {
        if hasContent {
            VStack(alignment: .leading, spacing: 8) {
                if !recalledTitles.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        line("clock.arrow.circlepath", t("ai_recall_used"), color: Paper.inkSecondary)
                        ForEach(recalledTitles.indices, id: \.self) { index in
                            Text("• \(recalledTitles[index])")
                                .font(PaperFont.font(size: 12))
                                .foregroundColor(Paper.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                }

                if note.isUndone {
                    line("arrow.uturn.backward", t("ai_memory_undone"), color: Paper.inkSecondary)
                } else {
                    changes
                }

                if needsPremium {
                    Button(action: onPremium) {
                        line("crown.fill", t("ai_memory_premium_title"), color: Paper.gold)
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
                if note.isFull {
                    Button(action: onOpen) {
                        line("tray.full.fill", t("ai_memory_full"), color: Paper.cinnabar)
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
                if note.isDeclined {
                    line("hand.raised.fill", t("ai_memory_not_saved"), color: Paper.inkSecondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paper.fillSubtle)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var changes: some View {
        if !saved.isEmpty {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 4) {
                    line("checkmark.circle.fill", t("ai_memory_saved"), color: Paper.moss)
                    ForEach(saved) { item in
                        Text("• \(item.text)")
                            .font(PaperFont.font(size: 12))
                            .foregroundColor(Paper.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .buttonStyle(ScaleButtonStyle())
        }
        if note.removedCount > 0 {
            line("minus.circle", String(format: t("ai_memory_forgot"), note.removedCount), color: Paper.inkSecondary)
        }
        if !saved.isEmpty || memory.canRestore(messageID) {
            Button(action: onUndo) {
                Text(t("ai_memory_undo"))
                    .font(PaperFont.font(size: 12, weight: .semibold))
                    .foregroundColor(accentColor)
                    .padding(.vertical, 2)
            }
            .buttonStyle(ScaleButtonStyle())
        }
    }

    private func line(_ icon: String, _ text: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(color)
            Text(text)
                .font(PaperFont.font(size: 12, weight: .semibold))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
