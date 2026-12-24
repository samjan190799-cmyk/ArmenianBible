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

    private var language: AppLanguage { manager.appLanguage }

    private func t(_ key: String) -> String {
        key.localized(for: manager.appLanguage)
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                LuysSheetBar(title: "", language: language) {
                    dismiss()
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 26) {
                        VStack(spacing: 14) {
                            LuysIconNiche(symbol: "brain.head.profile", pigment: .plum, width: 92)
                            LuysScreenTitle(
                                title: t("ai_memory_title"),
                                subtitle: t("ai_memory_settings_desc"),
                                language: language
                            )
                        }

                        LuysGroup(language: language) {
                            LuysToggleRow(
                                symbol: "tray.and.arrow.down",
                                pigment: .lapis,
                                title: t("ai_memory_enabled"),
                                caption: t("ai_memory_enabled_desc"),
                                isOn: Binding(get: { memory.isEnabled }, set: { memory.setEnabled($0) })
                            )
                        }

                        if isFull {
                            note(t("ai_memory_full"), color: Paper.cinnabar)
                        }

                        rulesSection
                        factsSection
                        recallSection

                        VStack(spacing: 6) {
                            if !memory.items.isEmpty {
                                forgetAllButton
                            }
                            note(t("ai_memory_footer"), color: Paper.inkSecondary)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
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

    private var rulesSection: some View {
        LuysGroup(title: t("ai_memory_rules_title"), language: language) {
            entries(of: .rule, emptyText: t("ai_memory_rules_empty"))
            addButton(.rule)
        }
    }

    private var factsSection: some View {
        LuysGroup(title: t("ai_memory_facts_title"), language: language) {
            if subscriptionManager.isPremium {
                entries(of: .fact, emptyText: t("ai_memory_facts_empty"))
                addButton(.fact)
            } else {
                premiumRow(
                    t("ai_memory_premium_title"),
                    caption: memory.entries(of: .fact).isEmpty ? nil : t("ai_memory_premium_inactive")
                )
                // Записи остаются видны и без подписки, чтобы их можно было прочитать и удалить
                ForEach(memory.entries(of: .fact)) { item in
                    LuysDivider(inset: 16)
                    itemRow(item)
                        .opacity(0.6)
                }
            }
        }
    }

    /// Прошлые беседы: переключатель (по подписке). Включение спрашивает согласие
    private var recallSection: some View {
        LuysGroup(title: t("ai_recall_title"), text: t("ai_recall_desc"), language: language) {
            if subscriptionManager.isPremium {
                LuysToggleRow(
                    symbol: "clock.arrow.circlepath",
                    pigment: .moss,
                    title: t("ai_recall_toggle"),
                    isOn: Binding(get: { memory.recall == true }, set: { setRecall($0) })
                )
                .disabled(!memory.isEnabled)
                .opacity(memory.isEnabled ? 1 : 0.55)
            } else {
                premiumRow(t("ai_recall_premium"))
            }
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

    /// Записи с линией под каждой, а пока их нет, подсказка, откуда они берутся
    @ViewBuilder
    private func entries(of kind: AIMemoryKind, emptyText: String) -> some View {
        let items = memory.entries(of: kind)
        if items.isEmpty {
            Text(emptyText)
                .font(PaperFont.font(size: 15))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(AIChatText.spacing(15, line: 1.4, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            LuysDivider(inset: 16)
        }
        ForEach(items) { item in
            itemRow(item)
            LuysDivider(inset: 16)
        }
    }

    private func premiumRow(_ title: String, caption: String? = nil) -> some View {
        Button {
            Haptics.impact(.soft)
            isShowingPaywall = true
        } label: {
            LuysRow(title: title, caption: caption) {
                LuysIconNiche(symbol: "crown", pigment: .garnet)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    private var forgetAllButton: some View {
        Button {
            Haptics.impact(.soft)
            isShowingForgetAll = true
        } label: {
            Text(t("ai_memory_forget_all"))
                .font(PaperFont.font(size: 16, weight: .medium))
                .foregroundColor(Paper.cinnabar)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func note(_ text: String, color: Color) -> some View {
        Text(text)
            .font(PaperFont.font(size: 13))
            .foregroundColor(color)
            .lineSpacing(AIChatText.spacing(13, line: 1.42, language: language))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
    }

    private func itemRow(_ item: AIMemoryItem) -> some View {
        HStack(spacing: 8) {
            Text(item.text)
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(16, line: 1.36, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                Haptics.impact(.light)
                withAnimation(PaperMotion.animation(PaperMotion.appear)) {
                    memory.remove(item.id)
                    isFull = false
                }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15))
                    .foregroundColor(Paper.inkSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(t("ai_chat_delete")))
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 5)
    }

    private func addButton(_ kind: AIMemoryKind) -> some View {
        Button {
            Haptics.impact(.light)
            startAdding(kind)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                Text(t("ai_memory_add"))
                    .font(PaperFont.font(size: 16, weight: .semibold))
            }
            .foregroundColor(Paper.gold)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(PaperRowButtonStyle())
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
                                .font(PaperFont.font(size: 13.5))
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
                        line("crown", t("ai_memory_premium_title"), color: Paper.gold)
                    }
                    .buttonStyle(.plain)
                }
                if note.isFull {
                    Button(action: onOpen) {
                        line("tray.full", t("ai_memory_full"), color: Paper.cinnabar)
                    }
                    .buttonStyle(.plain)
                }
                if note.isDeclined {
                    line("hand.raised", t("ai_memory_not_saved"), color: Paper.inkSecondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Paper.fillSubtle))
            .winterDrift(cornerRadius: 16)
        }
    }

    @ViewBuilder
    private var changes: some View {
        if !saved.isEmpty {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 4) {
                    line("checkmark", t("ai_memory_saved"), color: Paper.gold)
                    ForEach(saved) { item in
                        Text("• \(item.text)")
                            .font(PaperFont.font(size: 13.5))
                            .foregroundColor(Paper.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        if note.removedCount > 0 {
            line("minus", String(format: t("ai_memory_forgot"), note.removedCount), color: Paper.inkSecondary)
        }
        if !saved.isEmpty || memory.canRestore(messageID) {
            Button(action: onUndo) {
                Text(t("ai_memory_undo"))
                    .font(PaperFont.font(size: 14, weight: .semibold))
                    .foregroundColor(Paper.gold)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func line(_ icon: String, _ text: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(color)
            Text(text)
                .font(PaperFont.font(size: 13.5, weight: .medium))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
