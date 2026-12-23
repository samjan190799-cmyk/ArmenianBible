import SwiftUI
import WidgetKit

// MARK: - Молитва на экране блокировки: выключатель приватности
/// Остров и виджет на экране блокировки видны без разблокировки, поэтому текст молитвы там показывается
/// только с разрешения человека. Значение лежит в общем хранилище: его читают и остров, и виджет.
/// Большие и средние виджеты дополнительно помечены privacySensitive: заблокированное устройство
/// (в том числе в режиме StandBy) закрывает их текст само.
struct CandleLockPrayerRow: View {
    let language: AppLanguage

    @State private var isOn = AppGroupConstants.sharedBool(forKey: CandleConstants.showPrayerOnLockKey)

    var body: some View {
        LuysToggleRow(
            symbol: "lock",
            pigment: .plum,
            title: language.pick(
                hy: "Աղոթքը կողպման էկրանին",
                ru: "Молитва на экране блокировки",
                en: "Prayer on the Lock Screen"
            ),
            caption: language.pick(
                hy: "Ցուցադրել աղոթքի սկիզբը Dynamic Island-ում և կողպման էկրանի վիջեթում առանց ապակողպելու",
                ru: "Показывать начало молитвы в острове и виджете на экране блокировки без разблокировки. Выключено: видны только имя и время горения",
                en: "Show the start of the prayer in the island and lock-screen widget without unlocking. Off: only the name and burn time are visible"
            ),
            isOn: Binding(
                get: { isOn },
                set: { newValue in
                    isOn = newValue
                    AppGroupConstants.syncToAll { $0.set(newValue, forKey: CandleConstants.showPrayerOnLockKey) }
                    WidgetCenter.shared.reloadAllTimelines()
                }
            )
        )
    }
}
