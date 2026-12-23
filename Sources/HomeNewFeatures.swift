import SwiftUI

// MARK: - Окна новых разделов главного экрана
/// Три окна одним модификатором: цепочка модификаторов главного экрана и так длинная
struct HomeNewFeatureSheets: ViewModifier {
    @Binding var isShowingPuzzle: Bool
    @Binding var isShowingPrayerHours: Bool
    @Binding var isShowingRecap: Bool
    let colorScheme: ColorScheme?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isShowingPuzzle) {
                VersePuzzleView()
                    .preferredColorScheme(colorScheme)
            }
            .sheet(isPresented: $isShowingPrayerHours) {
                PrayerHoursView()
                    .preferredColorScheme(colorScheme)
            }
            .sheet(isPresented: $isShowingRecap) {
                LuysRecapView()
                    .preferredColorScheme(colorScheme)
            }
    }
}
