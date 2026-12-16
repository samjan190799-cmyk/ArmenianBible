import ActivityKit
import SwiftUI
import WidgetKit

// MARK: - Свеча в Dynamic Island и на экране блокировки
@available(iOS 16.2, *)
struct CandleLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CandleActivityAttributes.self) { context in
            CandleLockScreenView(attributes: context.attributes)
                .activityBackgroundTint(CandleIslandPalette.background)
                .activitySystemActionForegroundColor(CandleIslandPalette.amberSoft)
        } dynamicIsland: { context in
            DynamicIsland {
                // Раскрытый остров не выше 160 pt: время стоит под именем, чтобы кнопка поместилась снизу
                DynamicIslandExpandedRegion(.leading) {
                    IslandCandleView(attributes: context.attributes)
                        .frame(width: 50, height: 72)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 5) {
                        CandleIslandTitle(attributes: context.attributes, alignment: .center)
                        CandleRemainingText(attributes: context.attributes)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        CandleBurnBar(attributes: context.attributes)
                        CandlePrayButton(attributes: context.attributes, fillsWidth: true)
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                IslandCandleView(attributes: context.attributes)
                    .frame(width: 20, height: 30)
            } compactTrailing: {
                // В острове остаётся одна свеча: кружок-таймер убран
                EmptyView()
            } minimal: {
                IslandCandleView(attributes: context.attributes)
                    .frame(width: 18, height: 28)
            }
            .keylineTint(CandleIslandPalette.amber)
        }
    }
}
