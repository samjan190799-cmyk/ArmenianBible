import SwiftUI
import MapKit
import CoreLocation

// MARK: - Местоположение (необязательно, только на устройстве)
/// Положение нужно лишь чтобы показать расстояние до святынь; оно нигде не сохраняется и никуда не отправляется.
final class SanctuaryLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var status: CLAuthorizationStatus

    private let manager = CLLocationManager()

    override init() {
        status = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var isAuthorized: Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if isAuthorized {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

// MARK: - Карта святынь
struct SanctuaryMapView: View {
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var subscription = SubscriptionManager.shared
    @StateObject private var location = SanctuaryLocation()
    @Environment(\.dismiss) private var dismiss

    private enum Mode: Hashable { case map, list }

    @State private var mode: Mode = .map
    @State private var selected: Sanctuary?
    @State private var isShowingPaywall = false
    @State private var manuscriptLaunch: ManuscriptLaunch?
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 40.25, longitude: 45.1),
        span: MKCoordinateSpan(latitudeDelta: 2.2, longitudeDelta: 2.8)
    )

    private var language: AppLanguage { manager.appLanguage }
    private var sites: [Sanctuary] { SanctuaryCatalog.all }

    private func isLocked(_ site: Sanctuary) -> Bool {
        !subscription.isPremium && !site.isFree
    }

    private func distanceText(_ site: Sanctuary) -> String? {
        guard let here = location.location else { return nil }
        let km = Int((site.distance(from: here) / 1000).rounded())
        return language.pick(hy: "\(km) կմ", ru: "\(km) км", en: "\(km) km")
    }

    private var sortedSites: [Sanctuary] {
        guard let here = location.location else { return sites }
        return sites.sorted { $0.distance(from: here) < $1.distance(from: here) }
    }

    /// Ближайшая святыня, если человек от неё не дальше 15 км
    private var nearbySite: Sanctuary? {
        guard let here = location.location,
              let nearest = sites.min(by: { $0.distance(from: here) < $1.distance(from: here) }),
              nearest.distance(from: here) < 15_000 else { return nil }
        return nearest
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    PaperBackground()
                    VStack(spacing: 0) {
                        controls
                        if mode == .map {
                            mapLayer
                        } else {
                            listLayer
                        }
                    }
                    if let site = selected {
                        // Высота карточки считается от высоты самого окна, а не экрана
                        detailCard(site, maxContentHeight: geo.size.height * 0.36)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(language.pick(hy: "Սրբավայրերի քարտեզ", ru: "Карта святынь", en: "Map of Sanctuaries"))
                        .font(PaperFont.font(size: 17, weight: .semibold))
                        .foregroundColor(Paper.ink)
                }
                LuysCloseItem(language: language) {
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: "map")
        }
        .fullScreenCover(item: $manuscriptLaunch) { launch in
            ManuscriptStudioView(source: launch.source)
        }
        .onAppear {
            Funnel.track("feature_used", ["feature": "sanctuary_map"])
            runLaunchArguments()
            if location.isAuthorized { location.request() }
        }
    }

    // MARK: Переключатели
    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                LuysTabs<Mode>(
                    items: [
                        .init(value: Mode.map, title: language.pick(hy: "Քարտեզ", ru: "Карта", en: "Map")),
                        .init(value: Mode.list, title: language.pick(hy: "Ցանկ", ru: "Список", en: "List"))
                    ],
                    selection: $mode
                )

                LuysRoundButton(
                    symbol: location.location == nil ? "location" : "location.fill",
                    label: language.pick(hy: "Մոտակայքում", ru: "Рядом со мной", en: "Near me"),
                    color: location.location == nil ? Paper.inkSecondary : Paper.gold
                ) {
                    location.request()
                }
            }

            if let nearby = nearbySite, selected == nil {
                Button {
                    Haptics.impact(.soft)
                    select(nearby)
                } label: {
                    LuysRow(
                        title: nearby.name(language),
                        caption: language.pick(hy: "Մոտակայքում", ru: "Рядом с вами", en: "Near you")
                    ) {
                        LuysIconNiche(symbol: "mappin.and.ellipse", pigment: .garnet)
                    }
                    .paperSheet(cornerRadius: 18)
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .frame(maxWidth: 640)
    }

    // MARK: Карта
    private var mapLayer: some View {
        Map(
            coordinateRegion: $region,
            interactionModes: .all,
            showsUserLocation: location.isAuthorized,
            annotationItems: sites
        ) { site in
            MapAnnotation(coordinate: site.coordinate) {
                Button {
                    Haptics.impact(.light)
                    select(site)
                } label: {
                    SanctuaryPin(
                        title: site.name(language),
                        isSelected: selected?.id == site.id
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(site.name(language)))
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }

    // MARK: Список
    private var listLayer: some View {
        ScrollView(showsIndicators: false) {
            LuysGroup(language: language) {
                LazyVStack(spacing: 0) {
                    ForEach(sortedSites) { site in
                        siteRow(site)
                        if site.id != sortedSites.last?.id {
                            LuysDivider(inset: 67)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 28)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    private func siteRow(_ site: Sanctuary) -> some View {
        Button {
            Haptics.impact(.light)
            mode = .map
            select(site)
        } label: {
            LuysRow(
                title: site.name(language),
                caption: [site.region(language), site.era(language)].joined(separator: " · ")
            ) {
                LuysIconNiche(symbol: "cross", pigment: .lapis)
            } trailing: {
                HStack(spacing: 10) {
                    if let distance = distanceText(site) {
                        Text(distance)
                            .font(PaperFont.font(size: 14).monospacedDigit())
                            .foregroundColor(Paper.inkSecondary)
                    }
                    if isLocked(site) {
                        Image(systemName: "lock")
                            .font(.system(size: 13))
                            .foregroundColor(Paper.inkTertiary)
                    } else {
                        LuysChevron()
                    }
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    // MARK: Карточка святыни
    private func detailCard(_ site: Sanctuary, maxContentHeight: CGFloat) -> some View {
        let locked = isLocked(site)
        let verse = locked ? nil : SanctuaryCatalog.verse(for: site, language: language)
        let feast = locked ? nil : SanctuaryCatalog.nextFeast(for: site)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(site.name(language))
                        .font(PaperFont.font(size: 21, weight: .semibold))
                        .foregroundColor(Paper.ink)
                    Text([site.region(language), site.era(language), distanceText(site)].compactMap { $0 }.joined(separator: " · "))
                        .font(PaperFont.font(size: 13.5))
                        .foregroundColor(Paper.inkSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                LuysRoundButton(symbol: "xmark", label: language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")) {
                    withAnimation(PaperMotion.animation(PaperMotion.appear)) { selected = nil }
                }
            }

            if locked {
                lockedBlock
            } else {
                let content = VStack(alignment: .leading, spacing: 16) {
                    Text(site.history(language))
                        .font(PaperFont.font(size: 16.5))
                        .foregroundColor(Paper.ink)
                        .lineSpacing(AIChatText.spacing(16.5, line: 1.44, language: language))
                        .fixedSize(horizontal: false, vertical: true)

                    if let feast {
                        HStack(spacing: 13) {
                            LuysIconNiche(symbol: "calendar", pigment: .garnet, width: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(language.pick(hy: "Մոտակա տոնը", ru: "Ближайший праздник", en: "Next feast"))
                                    .font(PaperFont.font(size: 13))
                                    .foregroundColor(Paper.inkSecondary)
                                Text("\(feast.title(for: language)) · \(feast.formattedDate(for: language))")
                                    .font(PaperFont.font(size: 15.5, weight: .medium))
                                    .foregroundColor(Paper.ink)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let verse {
                        HStack(alignment: .top, spacing: 14) {
                            Capsule()
                                .fill(Paper.goldFill)
                                .frame(width: 3)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(verse.text)
                                    .font(PaperFont.font(size: 17))
                                    .foregroundColor(Paper.ink)
                                    .lineSpacing(AIChatText.spacing(17, line: 1.46, language: language))
                                Text(verse.reference)
                                    .font(PaperFont.font(size: 14, weight: .semibold))
                                    .foregroundColor(Paper.gold)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ViewThatFits(in: .vertical) {
                    content
                    ScrollView { content }
                }
                .frame(maxHeight: maxContentHeight)

                HStack(spacing: 12) {
                    Button {
                        openInMaps(site)
                    } label: {
                        LuysButtonLabel(title: language.pick(hy: "Երթուղի", ru: "Маршрут", en: "Directions"), symbol: "map")
                    }
                    .buttonStyle(LuysButtonStyle(kind: .secondary))

                    if let verse {
                        Button {
                            Haptics.impact(.soft)
                            let page = ManuscriptPage(
                                text: verse.text,
                                reference: verse.reference,
                                language: language,
                                style: ManuscriptPage.preferredStyle,
                                name: ManuscriptPage.rememberedName
                            )
                            manuscriptLaunch = ManuscriptLaunch(source: .curated(first: page))
                        } label: {
                            LuysButtonLabel(title: language.pick(hy: "Ձեռագրի վրա", ru: "На рукопись", en: "To manuscript"), symbol: "scroll")
                        }
                        .buttonStyle(LuysButtonStyle(kind: .secondary))
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(SanctuaryPalette.surface)
                .shadow(color: Paper.shadow, radius: 18, x: 0, y: -4)
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(SanctuaryPalette.border, lineWidth: 1))
        .winterDrift(cornerRadius: 26)
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: 640)
    }

    private var lockedBlock: some View {
        VStack(spacing: 16) {
            Text(language.pick(
                hy: "Այս սրբավայրը բաց է Premium-ով: Անվճար են Էջմիածինը, Խոր Վիրապը, Գեղարդը և Տաթևը:",
                ru: "Эта святыня открыта с Premium. Бесплатно доступны Эчмиадзин, Хор Вирап, Гегард и Татев.",
                en: "This sanctuary opens with Premium. Etchmiadzin, Khor Virap, Geghard and Tatev are free."
            ))
            .font(PaperFont.font(size: 16))
            .foregroundColor(Paper.ink)
            .lineSpacing(AIChatText.spacing(16, line: 1.42, language: language))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(language.pick(hy: "Բացել Premium", ru: "Открыть Premium", en: "Unlock Premium")) {
                Haptics.impact(.soft)
                isShowingPaywall = true
            }
            .buttonStyle(LuysButtonStyle())
        }
    }

    // MARK: Действия
    private func select(_ site: Sanctuary) {
        withAnimation(PaperMotion.appear) {
            selected = site
            region = MKCoordinateRegion(
                // Центр ниже святыни: пин поднимается над карточкой (у закрытой святыни карточка ниже)
                center: CLLocationCoordinate2D(latitude: site.latitude - (isLocked(site) ? 0.05 : 0.105), longitude: site.longitude),
                span: MKCoordinateSpan(latitudeDelta: 0.35, longitudeDelta: 0.35)
            )
        }
    }

    private func openInMaps(_ site: Sanctuary) {
        Haptics.impact(.soft)
        let item = MKMapItem(placemark: MKPlacemark(coordinate: site.coordinate))
        item.name = site.name(language)
        item.openInMaps()
    }

    /// Аргументы запуска для скриншотов в CI: -sanctuary_select khor_virap -sanctuary_mode list
    private func runLaunchArguments() {
        let defaults = UserDefaults.standard
        if defaults.string(forKey: "sanctuary_mode") == "list" {
            mode = .list
        }
        if let id = defaults.string(forKey: "sanctuary_select"), let site = SanctuaryCatalog.site(id: id) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if mode == .list { mode = .map }
                select(site)
            }
        }
    }
}

// MARK: - Пин на карте
struct SanctuaryPin: View {
    let title: String
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 4) {
            LuysIconNiche(symbol: "cross.fill", pigment: isSelected ? .garnet : .lapis, width: isSelected ? 40 : 29)
                .shadow(color: Paper.shadow, radius: 4, y: 2)
            if isSelected {
                Text(title)
                    .font(PaperFont.font(size: 13, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(SanctuaryPalette.surface))
                    .overlay(Capsule().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
                    .fixedSize()
            }
        }
        .animation(PaperMotion.animation(PaperMotion.press), value: isSelected)
    }
}

// MARK: - Карточка на главном экране
struct SanctuaryMapBannerCardView: View {
    let language: AppLanguage
    let secondaryAccentColor: Color
    let primaryTextColor: Color
    let onOpen: () -> Void

    @ObservedObject private var subscription = SubscriptionManager.shared

    private var eyebrowText: String {
        language.pick(hy: "ՍՐԲԱՎԱՅՐԵՐԻ ՔԱՐՏԵԶ", ru: "КАРТА СВЯТЫНЬ", en: "SANCTUARY MAP")
    }

    private var titleText: String {
        language.pick(hy: "Վանքեր և եկեղեցիներ", ru: "Монастыри и храмы Армении", en: "Monasteries and churches of Armenia")
    }

    private var subtitleText: String {
        language.pick(
                        hy: "Պատմություն, տոներ և համարներ յուրաքանչյուր վայրի համար",
                        ru: "История, праздники и стихи для каждого места",
                        en: "History, feasts and verses for every place"
                    )
    }

    var body: some View {
        HomeSectionCard(
            art: .map,
            eyebrow: eyebrowText,
            title: titleText,
            subtitle: subtitleText,
            badge: subscription.isPremium ? nil : HomeCardBadge(text: "PREMIUM"),
            onOpen: onOpen
        )
    }
}
