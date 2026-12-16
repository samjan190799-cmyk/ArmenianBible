import SwiftUI

struct BibleReaderView: View {
    @ObservedObject var manager = BibleManager.shared
    @State private var navigationPath: [BibleNavigationState] = []
    @State private var showingSearch = false
    /// Место из ссылки (чтение дня, избранное, виджет). Живёт, пока пользователь на этом тексте:
    /// сбрасывается, когда он вернулся к каталогу или ушёл с вкладки Библии. Так результат не зависит
    /// от того, в каком порядке SwiftUI вызовет onAppear корня и экрана чтения.
    @State private var pendingDeepLink: BibleNavigationState? = nil
    
    private var accentColor: Color {
        manager.accentTheme.color
    }
    
    private var backgroundColor: Color {
        Paper.page
    }
    
    /// Возврат к каталогу книг. Если перед этим пришла ссылка на конкретное место и оно ещё не показано,
    /// остаёмся на нём: переход на вкладку Библии вызывает этот сброс уже ПОСЛЕ того, как путь выставлен,
    /// и без этой проверки пользователь попадал в каталог вместо текста.
    private func resetToCatalogRoot() {
        if let pending = pendingDeepLink {
            navigationPath = [pending]
        } else {
            navigationPath = []
        }
        // Если только что просили открыть «Нарек», раздел не сбрасываем
        if !manager.isNarekOpenPending {
            manager.selectedReaderSection = 0
        }
    }
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                PaperBackground()
                
                VStack(spacing: 0) {
                    Picker("", selection: $manager.selectedReaderSection) {
                        Text("tab_bible".localized(for: manager.appLanguage)).tag(0)
                        Text("narekatsi_title".localized(for: manager.appLanguage)).tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    
                    if manager.selectedReaderSection == 0 {
                        BibleBookListView(navigationPath: $navigationPath)
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        NarekatsiView()
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: manager.selectedReaderSection)
            }
            .onChange(of: manager.selectedReaderSection) { newSection in
                if newSection == 1 {
                    navigationPath = []
                }
            }
            .onAppear {
                // При входе на экран Библии открываем каталог книг (если нет ссылки на конкретное место)
                resetToCatalogRoot()
                #if DEBUG || targetEnvironment(simulator)
                // Для снимков в App Store: -bible_search_query "текст" открывает поиск сразу с этим запросом
                if UserDefaults.standard.string(forKey: "bible_search_query") != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        showingSearch = true
                    }
                }
                #endif
            }
            .onChange(of: manager.activeTabSelection) { newTab in
                if newTab == 3 {
                    // Пользователь нажал на таб Библии — сбрасываем в корень каталога книг
                    resetToCatalogRoot()
                } else {
                    // Ушли с вкладки: ссылка устарела, при возвращении снова открываем каталог
                    pendingDeepLink = nil
                }
            }
            .onChange(of: navigationPath) { path in
                // Пользователь вернулся к каталогу — ссылка больше не ждёт показа
                if path.isEmpty {
                    pendingDeepLink = nil
                }
            }
            .navigationTitle(manager.selectedReaderSection == 0 ? "tab_bible".localized(for: manager.appLanguage) : "narekatsi_title".localized(for: manager.appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if manager.selectedReaderSection == 0 {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            showingSearch = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(accentColor)
                        }
                    }
                }
            }
            .sheet(isPresented: $showingSearch) {
                BibleSearchView(navigationPath: $navigationPath, isPresented: $showingSearch)
            }
            .navigationDestination(for: BibleNavigationState.self) { state in
                switch state {
                case .reader(let book, let chapter, let targetVerse):
                    // Без .id при замене пути (Библия уже открыта на прошлом стихе, а пришла новая ссылка) SwiftUI оставляет
                    // тот же экран со старым состоянием: initialChapter и страница остаются от прежнего места
                    BibleChapterReaderView(book: book, initialChapter: chapter, targetVerse: targetVerse)
                        .id(state)
                }
            }
            .onReceive(manager.$deepLinkBookId) { bookId in
                guard let bId = bookId else { return }
                let chapter = manager.deepLinkChapter ?? 1
                let verse = manager.deepLinkVerse

                // @Published сообщает о новом значении до того, как запишет его: обнулить номер книги прямо здесь нельзя,
                // после выхода из обработчика в нём снова оказалась бы книга прошлой ссылки
                DispatchQueue.main.async {
                    manager.deepLinkBookId = nil
                    manager.deepLinkChapter = nil
                    manager.deepLinkVerse = nil
                }

                if let book = BibleDatabase.shared.getBook(id: bId) {
                    let target = BibleNavigationState.reader(book: book, chapter: chapter, targetVerse: verse)
                    pendingDeepLink = target
                    navigationPath = [target]
                }
            }
        }
    }
}

