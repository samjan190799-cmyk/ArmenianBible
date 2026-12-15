import SwiftUI

/// Макет экрана блокировки для снимков в CI (-openTab lockscreen): обои, дата, часы и настоящие виджеты приложения
/// (крест с цитатой и круглый хачкар из LockScreenQuoteViews.swift). Подходит и iPhone, и iPad.
struct iPadLockScreenShowcaseView: View {
    @ObservedObject var manager = BibleManager.shared
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var language: AppLanguage { manager.appLanguage }
    private var isPad: Bool { sizeClass == .regular }

    /// Известный стих из подборки экрана блокировки, который помещается в виджет целиком
    private var verse: BibleVerse {
        for ref in ["Psalms 27:1", "Matthew 28:20", "John 8:12", "Psalms 23:1"] {
            if let found = BibleVerse.lockQuotes.first(where: { $0.refEn == ref }),
               LockQuoteCard.fitsAtSmallestSize(found.widgetText(for: language), design: .serif, widget: LockWidgetPreviewScene.widgetSize) {
                return found
            }
        }
        return BibleVerse.lockQuotes[0]
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeCode)
        formatter.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        let text = formatter.string(from: Date())
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    var body: some View {
        ZStack {
            WallpaperArtBackground(theme: .ararat, photoSize: .full)
                .ignoresSafeArea()

            LinearGradient(
                colors: [Color.black.opacity(0.28), Color.clear, Color.black.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.top, 20)
                    .padding(.bottom, 16)

                Text(dateText)
                    .font(.system(size: isPad ? 28 : 22, weight: .semibold))
                    .foregroundColor(.white.opacity(0.95))

                Text("9:41")
                    .font(.system(size: isPad ? 150 : 108, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.bottom, 8)

                HStack(spacing: 14) {
                    quoteWidget

                    ZStack {
                        Circle().fill(.ultraThinMaterial)
                        LockQuoteCircle(prayerDone: false, systemPlate: false, forceMono: true)
                    }
                    .frame(width: 76, height: 76)
                }
                .shadow(color: .black.opacity(0.35), radius: 10, y: 3)

                Spacer()

                HStack {
                    lockButton("flashlight.off.fill")
                    Spacer()
                    lockButton("camera.fill")
                }
                .padding(.horizontal, 44)
                .frame(maxWidth: isPad ? 700 : .infinity)
                .padding(.bottom, 28)
            }
        }
        .statusBarHidden(true)
        .onAppear { exportWidgetIfRequested() }
    }

    private var quoteWidget: some View {
        LockQuoteCard(text: verse.widgetText(for: language), reference: verse.reference(for: language), design: .serif, forceMono: true)
            .frame(width: 172, height: 76)
    }

    /// Крупная картинка самого виджета для увеличенной врезки на кадре магазина (-lock_export YES):
    /// снимок экрана при увеличении был бы мутным
    private func exportWidgetIfRequested() {
        guard UserDefaults.standard.bool(forKey: "lock_export") else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let renderer = ImageRenderer(content: quoteWidget)
            renderer.scale = 8
            guard let data = renderer.uiImage?.pngData(),
                  let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
            try? data.write(to: folder.appendingPathComponent("lock_widget.png"), options: .atomic)
        }
    }

    private func lockButton(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 20, weight: .medium))
            .foregroundColor(.white)
            .frame(width: 52, height: 52)
            .background(Circle().fill(.ultraThinMaterial))
    }
}
