import SwiftUI
import UIKit

extension NSAttributedString.Key {
    /// Номер стиха, которому принадлежит этот кусок текста
    static let verseNumber = NSAttributedString.Key("verseNumber")
    /// Цвет маркера под стихом; полоски рисует `VerseLayoutManager`
    static let verseMarker = NSAttributedString.Key("verseMarker")
}

// MARK: - Нативный компонент для свободного выделения и копирования текста через UITextView
struct SelectableBibleTextView: UIViewRepresentable {
    let attributedText: NSAttributedString
    let language: AppLanguage
    /// Вырез в левом верхнем углу текста под буквицу; `.zero`, если буквицы нет
    var initialCut: CGSize = .zero
    let onVerseTapped: (Int) -> Void
    let onRemoveHighlight: (Int) -> Void
    /// Стих, к которому надо прокрутить главу (переход по ссылке); вместе с `onVerseOffset`
    var scrollToVerse: Int? = nil
    /// Сообщает, на каком расстоянии от верха текста начинается нужный стих при текущей ширине
    var onVerseOffset: ((CGFloat) -> Void)? = nil
    /// Сообщает, где начинается каждый стих (расстояние от верха текста, по возрастанию): нужно, чтобы по положению
    /// прокрутки понять, на каком стихе остановился читатель
    var onVerseStarts: (([(verse: Int, y: CGFloat)]) -> Void)? = nil

    func makeUIView(context: Context) -> VerseTextView {
        let textView = VerseTextView.make()
        textView.onLayout = { [weak coordinator = context.coordinator] view in
            coordinator?.reportVerseOffsetIfNeeded(in: view)
            coordinator?.reportVerseStartsIfNeeded(in: view)
        }
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = false
        // Высоту поля считаем сами по всему тексту, поэтому контейнер не должен обрезать текст по высоте поля
        textView.textContainer.heightTracksTextView = false
        textView.backgroundColor = .clear
        let side = ReaderTypeMetrics.sideInset
        textView.textContainerInset = UIEdgeInsets(top: 0, left: side, bottom: 0, right: side)
        textView.textContainer.lineFragmentPadding = 0
        textView.delegate = context.coordinator
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.setContentHuggingPriority(.required, for: .vertical)
        textView.linkTextAttributes = [:]
        textView.textDragDelegate = context.coordinator
        // Страница доходит до края экрана: отступ для полоски внизу поле добавлять себе не должно
        textView.contentInsetAdjustmentBehavior = .never

        let tapGesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tapGesture.delegate = context.coordinator
        textView.addGestureRecognizer(tapGesture)

        return textView
    }

    func updateUIView(_ uiView: VerseTextView, context: Context) {
        context.coordinator.onVerseTapped = onVerseTapped
        context.coordinator.onRemoveHighlight = onRemoveHighlight
        context.coordinator.language = language
        context.coordinator.scrollToVerse = scrollToVerse
        context.coordinator.onVerseOffset = onVerseOffset
        context.coordinator.onVerseStarts = onVerseStarts
        uiView.show(attributedText, initialCut: initialCut)
        // Текст мог смениться (другая глава, размер шрифта): положение стиха пересчитается при следующей раскладке
        uiView.setNeedsLayout()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: VerseTextView, context: Context) -> CGSize? {
        // Ширину берём у самого окна, а не у экрана: на iPhone Duo окно бывает уже экрана (две колонки, отступ у строки состояния)
        let candidates: [CGFloat?] = [proposal.width, uiView.superview?.bounds.width, uiView.window?.bounds.width]
        // Без внятной ширины раскладку не навязываем: на нулевой ширине высота текста получилась бы огромной
        guard let width = candidates.compactMap({ $0 }).first(where: { $0 > 0 && $0.isFinite }) else { return nil }
        return CGSize(width: width, height: uiView.height(forWidth: width))
    }

    /// Где в тексте начинается стих (по номеру стиха в атрибутах строки)
    static func verseLocation(in text: NSAttributedString, verse: Int) -> Int? {
        var location: Int? = nil
        text.enumerateAttribute(.verseNumber, in: NSRange(location: 0, length: text.length)) { value, range, stop in
            if let number = value as? Int, number == verse {
                location = range.location
                stop.pointee = true
            }
        }
        return location
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(language: language, onVerseTapped: onVerseTapped, onRemoveHighlight: onRemoveHighlight)
    }

    class Coordinator: NSObject, UITextViewDelegate, UITextDragDelegate, UIGestureRecognizerDelegate {
        var language: AppLanguage
        var onVerseTapped: (Int) -> Void
        var onRemoveHighlight: (Int) -> Void
        /// Для какого стиха, ширины и текста смещение уже сообщено
        var reportedOffsetKey: String? = nil
        var scrollToVerse: Int? = nil
        var onVerseOffset: ((CGFloat) -> Void)? = nil
        var onVerseStarts: (([(verse: Int, y: CGFloat)]) -> Void)? = nil
        /// Для какой раскладки (ширина, высота, длина текста) начала стихов уже сообщены
        var reportedStartsKey: String? = nil

        /// Начала всех стихов главы после раскладки. Считается один раз на раскладку (ширина, высота, текст),
        /// а не на каждый проход вёрстки: в длинной главе (Псалом 118) это до ста семидесяти стихов.
        func reportVerseStartsIfNeeded(in textView: UITextView) {
            guard let report = onVerseStarts else { return }
            let width = textView.bounds.width
            let height = textView.bounds.height
            guard width > 0, height > 0 else { return }
            let text: NSAttributedString = textView.textStorage
            let key = "\(Int(width))x\(Int(height))#\(text.length)"
            guard reportedStartsKey != key else { return }

            var starts: [(verse: Int, y: CGFloat)] = []
            var seen = Set<Int>()
            text.enumerateAttribute(.verseNumber, in: NSRange(location: 0, length: text.length)) { value, range, _ in
                guard let number = value as? Int, !seen.contains(number),
                      let startPosition = textView.position(from: textView.beginningOfDocument, offset: range.location),
                      let endPosition = textView.position(from: startPosition, offset: 1),
                      let textRange = textView.textRange(from: startPosition, to: endPosition) else { return }
                let rect = textView.firstRect(for: textRange)
                guard !rect.isNull, !rect.isInfinite, rect.minY.isFinite else { return }
                seen.insert(number)
                starts.append((verse: number, y: max(0, rect.minY)))
            }
            guard !starts.isEmpty else { return }
            reportedStartsKey = key
            starts.sort { $0.y < $1.y }
            DispatchQueue.main.async { report(starts) }
        }

        /// Положение стиха берётся у самого поля после его раскладки: отдельная раскладка для измерений давала
        /// строки чуть другой высоты, и к середине главы ошибка вырастала до десятков пунктов — стих уезжал под шапку.
        /// Сообщаем после текущего прохода вёрстки: менять состояние SwiftUI во время вёрстки нельзя.
        func reportVerseOffsetIfNeeded(in textView: UITextView) {
            guard let verse = scrollToVerse, let report = onVerseOffset else { return }
            let width = textView.bounds.width
            guard width > 0, textView.bounds.height > 0 else { return }
            let text: NSAttributedString = textView.textStorage
            let key = "\(verse)@\(Int(width))#\(text.length)"
            guard reportedOffsetKey != key else { return }
            guard let start = SelectableBibleTextView.verseLocation(in: text, verse: verse),
                  let startPosition = textView.position(from: textView.beginningOfDocument, offset: start),
                  let endPosition = textView.position(from: startPosition, offset: 1),
                  let range = textView.textRange(from: startPosition, to: endPosition) else { return }
            let rect = textView.firstRect(for: range)
            guard !rect.isNull, !rect.isInfinite, rect.minY.isFinite else { return }
            reportedOffsetKey = key
            let offset = max(0, rect.minY)
            DispatchQueue.main.async { report(offset) }
        }

        init(language: AppLanguage, onVerseTapped: @escaping (Int) -> Void, onRemoveHighlight: @escaping (Int) -> Void) {
            self.language = language
            self.onVerseTapped = onVerseTapped
            self.onRemoveHighlight = onRemoveHighlight
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let textView = gesture.view as? VerseTextView else { return }

            // Если сейчас текст выделен, не перехватываем тап
            if textView.selectedRange.length > 0 {
                return
            }

            if let verseNum = textView.verseNumber(at: gesture.location(in: textView)) {
                onVerseTapped(verseNum)
            }
        }

        /// Перетаскивают текст тоже простым, как и копируют (см. `VerseTextView.copy`)
        func textDraggableView(_ textDraggableView: UIView & UITextDraggable, itemsForDrag dragRequest: UITextDragRequest) -> [UIDragItem] {
            guard let selected = textDraggableView.text(in: dragRequest.dragRange), !selected.isEmpty else {
                return dragRequest.suggestedItems
            }
            return [UIDragItem(itemProvider: NSItemProvider(object: selected as NSString))]
        }

        func textView(_ textView: UITextView, shouldInteractWith URL: URL, in characterRange: NSRange, interaction: UITextItemInteraction) -> Bool {
            if URL.scheme == "verse" {
                let raw = (URL.host ?? URL.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                if let verseNum = Int(raw) {
                    onVerseTapped(verseNum)
                    return false
                }
            }
            return true
        }

        @available(iOS 17.0, *)
        func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction) -> UIAction? {
            if case .link(let url) = textItem.content, url.scheme == "verse" {
                let raw = (url.host ?? url.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                if let verseNum = Int(raw) {
                    return UIAction { [weak self] _ in
                        self?.onVerseTapped(verseNum)
                    }
                }
            }
            return defaultAction
        }

        @available(iOS 16.0, *)
        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            // Подпись метода должна точно совпадать с UITextViewDelegate, иначе UIKit его не вызывает
            // и пунктов «Маркер» и «Убрать цвет» в меню нет
            let startOffset = range.location
            var targetVerseNum: Int? = nil

            if startOffset >= 0, startOffset < textView.textStorage.length {
                targetVerseNum = textView.textStorage.attribute(.verseNumber, at: startOffset, effectiveRange: nil) as? Int
            }

            var customActions: [UIMenuElement] = []

            if let vNum = targetVerseNum {
                let markerTitle = "edit_menu_marker".localized(for: language)
                let markerAction = UIAction(title: markerTitle, image: UIImage(systemName: "highlighter")) { [weak self] _ in
                    self?.onVerseTapped(vNum)
                }
                customActions.append(markerAction)

                let removeTitle = "remove_highlight_btn".localized(for: language)
                let removeAction = UIAction(title: removeTitle, image: UIImage(systemName: "slash.circle"), attributes: .destructive) { [weak self] _ in
                    self?.onRemoveHighlight(vNum)
                }
                customActions.append(removeAction)
            }

            var allActions = suggestedActions
            allActions.insert(contentsOf: customActions, at: 0)
            return UIMenu(children: allActions)
        }
    }
}

// MARK: - Поле текста главы
/// Собрано на своей раскладке TextKit 1. Раньше поле начинало жизнь на TextKit 2 и при первом же касании переходило
/// на TextKit 1; с вырезом под буквицу и заданным шагом строк такая смена на ходу заметно сдвинула бы текст.
/// После каждой раскладки поле просит координатора проверить, где лежит целевой стих. Повторно ничего
/// не считается: координатор помнит, что уже сообщил.
final class VerseTextView: UITextView {
    var onLayout: ((UITextView) -> Void)?

    private var initialCut: CGSize = .zero
    private var shownText: NSAttributedString?
    private var measured: (width: CGFloat, height: CGFloat)?
    /// Хранилище держим сами: контейнер и раскладка им не владеют
    private var ownedStorage: NSTextStorage?

    static func make() -> VerseTextView {
        let storage = NSTextStorage()
        let layout = VerseLayoutManager()
        // Просветы задаёт стиль абзаца; собственный межстрочный запас шрифта сбил бы шаг строк
        layout.usesFontLeading = false
        let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        let view = VerseTextView(frame: .zero, textContainer: container)
        view.ownedStorage = storage
        return view
    }

    func show(_ text: NSAttributedString, initialCut cut: CGSize) {
        if cut != initialCut {
            initialCut = cut
            textContainer.exclusionPaths = cut == .zero ? [] : [UIBezierPath(rect: CGRect(origin: .zero, size: cut))]
            forgetMeasuredHeight()
        }
        // Тот же самый текст заново не ставим: это перекладывало бы всю главу и сбрасывало выделение при любом обновлении экрана
        if let shown = shownText, shown.isEqual(to: text) { return }
        shownText = text
        attributedText = text
        forgetMeasuredHeight()
    }

    private func forgetMeasuredHeight() {
        measured = nil
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    /// Высота всего текста при такой ширине поля
    func height(forWidth width: CGFloat) -> CGFloat {
        let inner = max(1, width - textContainerInset.left - textContainerInset.right)
        let isLaidOutForWidth = abs(textContainer.size.width - inner) < 0.01
        if let measured = measured, abs(measured.width - width) < 0.01, isLaidOutForWidth { return measured.height }

        textContainer.size = CGSize(width: inner, height: CGFloat.greatestFiniteMagnitude)
        layoutManager.ensureLayout(for: textContainer)
        var bottom = max(initialCut.height, layoutManager.usedRect(for: textContainer).maxY)
        let glyphs = layoutManager.numberOfGlyphs
        if glyphs > 0 {
            bottom = max(bottom, layoutManager.lineFragmentRect(forGlyphAt: glyphs - 1, effectiveRange: nil).maxY)
        }
        let height = (bottom + textContainerInset.top + textContainerInset.bottom).rounded(.up)
        measured = (width: width, height: height)
        // Примерили другую ширину: на экране поле должно вернуться к своей
        if bounds.width > 0, abs(bounds.width - width) >= 0.01 { setNeedsLayout() }
        return height
    }

    /// Стих под пальцем. Буквица целиком относится к первому стиху, хотя рядом с её нижним краем может начинаться уже второй
    func verseNumber(at point: CGPoint) -> Int? {
        let inside = CGPoint(x: point.x - textContainerInset.left, y: point.y - textContainerInset.top)
        var index = 0
        if !CGRect(origin: .zero, size: initialCut).contains(inside) {
            index = layoutManager.characterIndex(for: inside, in: textContainer, fractionOfDistanceBetweenInsertionPoints: nil)
        }
        guard index < textStorage.length else { return nil }
        return textStorage.attribute(.verseNumber, at: index, effectiveRange: nil) as? Int
    }

    /// Копируем простым текстом: в оформленном буква под буквицей вставилась бы в чужое приложение невидимой
    override func copy(_ sender: Any?) {
        guard let range = selectedTextRange, let selected = self.text(in: range), !selected.isEmpty else {
            super.copy(sender)
            return
        }
        UIPasteboard.general.string = selected
    }

    override func layoutSubviews() {
        if bounds.width > 0 { _ = height(forWidth: bounds.width) }
        super.layoutSubviews()
        onLayout?(self)
    }
}

// MARK: - Раскладка с полосками маркера
/// Маркер ложится полосками по самим словам, как в бумажной книге. Обычный фон текста закрасил бы и просветы
/// между строками, и выделенный стих превратился бы в сплошную плашку.
final class VerseLayoutManager: NSLayoutManager {
    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: CGPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
        guard let storage = textStorage else { return }
        let shown = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        storage.enumerateAttribute(.verseMarker, in: shown) { value, range, _ in
            guard let color = value as? UIColor else { return }
            self.drawMarker(color, over: range, in: storage, at: origin)
        }
    }

    private func drawMarker(_ color: UIColor, over characters: NSRange, in storage: NSTextStorage, at origin: CGPoint) {
        let glyphs = glyphRange(forCharacterRange: characters, actualCharacterRange: nil)
        let text = storage.string as NSString
        color.setFill()
        enumerateLineFragments(forGlyphRange: glyphs) { lineRect, _, container, lineGlyphs, _ in
            var part = NSIntersectionRange(glyphs, lineGlyphs)
            // Пробел, повисший в конце строки, не закрашиваем
            while part.length > 0, text.character(at: self.characterIndexForGlyph(at: NSMaxRange(part) - 1)) == 32 {
                part.length -= 1
            }
            guard part.length > 0 else { return }

            let font = storage.attribute(.font, at: self.characterIndexForGlyph(at: part.location), effectiveRange: nil) as? UIFont
            let size = font?.pointSize ?? 18
            let words = self.boundingRect(forGlyphRange: part, in: container)
            let baseline = lineRect.minY + self.location(forGlyphAt: part.location).y
            let strip = CGRect(x: words.minX - 3, y: baseline - size * 0.86, width: words.width + 6, height: size * 1.14)
            UIBezierPath(roundedRect: strip.offsetBy(dx: origin.x, dy: origin.y), cornerRadius: size * 0.2).fill()
        }
    }
}
