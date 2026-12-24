import SwiftUI

// MARK: - Экран чтения стихов главы (с поддержкой свайпов и перелистывания)

struct BibleChapterReaderView: View {
    let book: BibleBook
    @State var initialChapter: Int
    let targetVerse: Int?
    
    @ObservedObject var manager = BibleManager.shared
    @State private var currentChapterIndex: Int = 0
    @State private var showNavigationHints = true
    @State private var animateHint = false
    @State private var showingChapterSheet = false
    
    private var accentColor: Color {
        manager.accentTheme.color
    }
    
    var body: some View {
        ZStack {
            Paper.page.ignoresSafeArea()
            
            PageCurlReaderView(
                book: book,
                currentChapterIndex: $currentChapterIndex,
                initialChapter: initialChapter,
                targetVerse: targetVerse
            ) { book, chapter, targetV in
                BibleSingleChapterView(book: book, chapter: chapter, targetVerse: targetV)
            }
            // Страница доходит до нижнего края экрана: текст гаснет там сам (ReaderPageFade)
            .ignoresSafeArea(.container, edges: .bottom)
            // Статистика: сколько открывают главы и листают дальше (Funnel, анонимно; без названий книг)
            .onAppear {
                Funnel.track("feature_used", ["feature": "bible_open"])
            }
            .onChange(of: currentChapterIndex) { _ in
                Funnel.track("feature_used", ["feature": "bible_page_turn"])
            }

            // Анимированные стрелки-подсказки перелистывания
            if showNavigationHints {
                HStack {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 24, weight: .light))
                        .foregroundColor(accentColor.opacity(0.45))
                        .padding(.leading, 12)
                        .offset(x: animateHint ? -6 : 0)
                        .shadow(color: .black.opacity(0.15), radius: 2)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.system(size: 24, weight: .light))
                        .foregroundColor(accentColor.opacity(0.45))
                        .padding(.trailing, 12)
                        .offset(x: animateHint ? 6 : 0)
                        .shadow(color: .black.opacity(0.15), radius: 2)
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 1.0).loops(autoreverses: true)) {
                        animateHint = true
                    }
                    // Плавно скрываем стрелочки через 4.5 секунды
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) {
                        withAnimation(.easeOut(duration: 0.8)) {
                            showNavigationHints = false
                        }
                    }
                }
                .allowsHitTesting(false) // Чтобы стрелочки не перехватывали жесты
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // Пока читают главу, нижнее меню не закрывает текст; оно возвращается вместе с выходом к списку книг
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            // Открытие главы место остановки не меняет: оно запишется, когда человек начнёт читать
            currentChapterIndex = initialChapter - 1
            manager.saveLastReadLocation(bookId: book.id, chapter: initialChapter)
        }
        .onDisappear {
            manager.cancelReadingDew()
            manager.offerReviewAfterReading()
        }
        // Остался на главе заметное время — это место остановки (стих из ссылки сохраняется, если открывали по ссылке)
        .task(id: currentChapterIndex) {
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            let chapter = currentChapterIndex + 1
            manager.recordChapterDwell(bookId: book.id, chapter: chapter, verse: chapter == initialChapter ? targetVerse : nil)
        }
        .onChange(of: currentChapterIndex) { newValue in
            let newChapter = newValue + 1
            // Сам перелистнул или выбрал другую главу (а не открытие экрана): место остановки — начало этой главы
            let previous = manager.activeReading
            manager.saveLastReadLocation(bookId: book.id, chapter: newChapter)
            if let previous = previous, previous.bookId == book.id, previous.chapter != newChapter {
                manager.recordChapterChange(bookId: book.id, chapter: newChapter)
            }
            // Если пользователь перелистнул сам, скрываем подсказки
            if showNavigationHints {
                withAnimation(.easeOut(duration: 0.4)) {
                    showNavigationHints = false
                }
            }
        }
        .toolbar {
            // Кастомный заголовок с возможностью выбора главы
            ToolbarItem(placement: .principal) {
                Button {
                    triggerHaptic(.light)
                    showingChapterSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Text("\(book.name) \(currentChapterIndex + 1)")
                            .font(PaperFont.font(size: 17, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(Paper.ink)
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 14) {
                    // Меню выбора перевода Библии
                    Menu {
                        Section("menu_translation_title".localized(for: manager.appLanguage)) {
                            Button {
                                manager.setAppLanguage(.armenian)
                                manager.setArmenianEdition(.ararat)
                            } label: {
                                HStack {
                                    Text("edition_ararat_title".localized(for: manager.appLanguage))
                                    if manager.appLanguage == .armenian && manager.armenianEdition == .ararat {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                            
                            Button {
                                manager.setAppLanguage(.armenian)
                                manager.setArmenianEdition(.echmiadzin)
                            } label: {
                                HStack {
                                    Text("edition_echmiadzin_title".localized(for: manager.appLanguage))
                                    if manager.appLanguage == .armenian && manager.armenianEdition == .echmiadzin {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                            
                            Button {
                                manager.setAppLanguage(.russian)
                            } label: {
                                HStack {
                                    Text("edition_russian".localized(for: manager.appLanguage))
                                    if manager.appLanguage == .russian {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                            
                            Button {
                                manager.setAppLanguage(.english)
                            } label: {
                                HStack {
                                    Text("edition_english".localized(for: manager.appLanguage))
                                    if manager.appLanguage == .english {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "character.book.closed.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(accentColor)
                    }
                    
                    // Единое меню настройки размера шрифта
                    Menu {
                        Button {
                            manager.setBibleFontSize(15.0)
                        } label: {
                            HStack {
                                Text("font_size_small".localized(for: manager.appLanguage))
                                if manager.bibleFontSize == 15.0 { Image(systemName: "checkmark") }
                            }
                        }
                        
                        Button {
                            manager.setBibleFontSize(18.0)
                        } label: {
                            HStack {
                                Text("font_size_medium".localized(for: manager.appLanguage))
                                if manager.bibleFontSize == 18.0 { Image(systemName: "checkmark") }
                            }
                        }
                        
                        Button {
                            manager.setBibleFontSize(22.0)
                        } label: {
                            HStack {
                                Text("font_size_large".localized(for: manager.appLanguage))
                                if manager.bibleFontSize == 22.0 { Image(systemName: "checkmark") }
                            }
                        }
                    } label: {
                        Image(systemName: "textformat.size")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(accentColor)
                    }
                }
            }
        }
        .sheet(isPresented: $showingChapterSheet) {
            BibleChapterPicker(book: book, currentChapter: currentChapterIndex + 1) { chapter in
                currentChapterIndex = chapter - 1
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
}
