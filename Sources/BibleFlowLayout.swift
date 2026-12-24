import SwiftUI

// MARK: - FlowLayout для красивого выравнивания чипсов тегов
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /// Между рядами, если там промежуток другой
    var lineSpacing: CGFloat?

    /// Чип длиннее строки (например, с длинным именем) ужимается до её ширины, а не уходит за край экрана
    private func proposal(for subview: LayoutSubview, within width: CGFloat) -> ProposedViewSize {
        subview.sizeThatFits(.unspecified).width > width ? ProposedViewSize(width: width, height: nil) : .unspecified
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let containerWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(self.proposal(for: subview, within: containerWidth))
            if currentX + size.width > containerWidth && currentX > 0 {
                currentX = 0
                currentY += lineHeight + (lineSpacing ?? spacing)
                lineHeight = 0
            }
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        return CGSize(width: containerWidth, height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX: CGFloat = bounds.minX
        var currentY: CGFloat = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let subviewProposal = self.proposal(for: subview, within: bounds.width)
            let size = subview.sizeThatFits(subviewProposal)
            if currentX + size.width > bounds.maxX && currentX > bounds.minX {
                currentX = bounds.minX
                currentY += lineHeight + (lineSpacing ?? spacing)
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: subviewProposal)
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
