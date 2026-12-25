import Cocoa
import Combine
import ServiceManagement

public enum WeatherTheme: String, CaseIterable, Codable, Identifiable {
    case snow = "snow"
    case rain = "rain"
    case autumn = "autumn"
    case desert = "desert"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .snow: return "Зима"
        case .rain: return "Дождь"
        case .autumn: return "Осень"
        case .desert: return "Пустыня"
        }
    }

    public var symbolName: String {
        switch self {
        case .snow: return "snowflake"
        case .rain: return "cloud.rain.fill"
        case .autumn: return "leaf.fill"
        case .desert: return "sun.dust.fill"
        }
    }

    public var fallbackSymbolName: String {
        switch self {
        case .snow: return "snowflake"
        case .rain: return "cloud.rain"
        case .autumn: return "leaf"
        case .desert: return "wind"
        }
    }

    public var activeStatusText: String {
        switch self {
        case .snow: return "Снег идёт поверх окон"
        case .rain: return "Дождь стучит по крышам окон"
        case .autumn: return "Листопад кружит над окнами"
        case .desert: return "Песчаный ветер метёт барханы"
        }
    }

    public var pausedStatusText: String {
        switch self {
        case .snow: return "Снегопад на паузе"
        case .rain: return "Дождь на паузе"
        case .autumn: return "Листопад на паузе"
        case .desert: return "Песчаная буря на паузе"
        }
    }

    public var pauseActionTitle: String {
        switch self {
        case .snow: return "Пауза снегопада"
        case .rain: return "Пауза дождя"
        case .autumn: return "Пауза листопада"
        case .desert: return "Пауза бури"
        }
    }

    public var resumeActionTitle: String {
        switch self {
        case .snow: return "Включить снегопад"
        case .rain: return "Включить дождь"
        case .autumn: return "Включить листопад"
        case .desert: return "Включить бурю"
        }
    }

    public var intensityTitle: String {
        switch self {
        case .snow: return "Интенсивность снега"
        case .rain: return "Сила ливня"
        case .autumn: return "Густота листопада"
        case .desert: return "Плотность песка"
        }
    }

    public var pileTitle: String {
        switch self {
        case .snow: return "Высота сугробов"
        case .rain: return "Глубина луж"
        case .autumn: return "Слой листвы"
        case .desert: return "Высота барханов"
        }
    }

    public var dockToggleTitle: String {
        switch self {
        case .snow: return "Снег на панели Dock (когда окна скрыты)"
        case .rain: return "Лужи на панели Dock (когда окна скрыты)"
        case .autumn: return "Листва на панели Dock (когда окна скрыты)"
        case .desert: return "Барханы на панели Dock (когда окна скрыты)"
        }
    }

    public var toolToggleTitle: String {
        switch self {
        case .snow: return "Маленькая лопатка для чистки снега"
        case .rain: return "Резиновый сгон для луж"
        case .autumn: return "Садовые мини-грабли для листвы"
        case .desert: return "Кисть археолога для песка"
        }
    }

    public var mascotToggleTitle: String {
        switch self {
        case .snow: return "Маленький снеговичок в сугробе"
        case .rain: return "Мини-зонтик (защищает от капель)"
        case .autumn: return "Ёжик с осенним листиком"
        case .desert: return "Цветущий кактус сагуаро"
        }
    }

    public var clearButtonTitle: String {
        switch self {
        case .snow: return "Стереть сугробы"
        case .rain: return "Слить лужи"
        case .autumn: return "Смести листву"
        case .desert: return "Развеять барханы"
        }
    }

    public var clearButtonSymbol: String {
        switch self {
        case .snow: return "wind.snow"
        case .rain: return "drop.degreesign.slash"
        case .autumn: return "wind"
        case .desert: return "aqi.medium"
        }
    }

    /// Relative maximum surface pile multiplier compared to `maxDrift`.
    /// Rain forms sleek shallow reflective puddles; snow, leaves, and sand build taller drifts/dunes.
    public var pileCapMultiplier: CGFloat {
        switch self {
        case .snow: return 1.0
        case .rain: return 0.44
        case .autumn: return 0.82
        case .desert: return 0.92
        }
    }

    public var throwActionTitle: String {
        switch self {
        case .snow: return "Бросить снежок"
        case .rain: return "Капля-плюх"
        case .autumn: return "Вихрь листвы"
        case .desert: return "Песчаный шар"
        }
    }

    public var throwActionSymbol: String {
        switch self {
        case .snow: return "circle.fill"
        case .rain: return "drop.fill"
        case .autumn: return "leaf.fill"
        case .desert: return "aqi.medium"
        }
    }
}

public enum MascotHat: String, CaseIterable, Codable, Identifiable {
    case none = "none"
    case topHat = "topHat"
    case santaHat = "santaHat"
    case bobbleHat = "bobbleHat"
    case crown = "crown"
    case ushanka = "ushanka"
    case elfHat = "elfHat"
    case antlers = "antlers"
    case headphones = "headphones"
    case cap = "cap"
    case viking = "viking"
    case pirateHat = "pirateHat"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "Без шапки"
        case .topHat: return "Цилиндр"
        case .santaHat: return "Санта"
        case .bobbleHat: return "Помпон"
        case .crown: return "Корона"
        case .ushanka: return "Ушанка"
        case .elfHat: return "Эльф"
        case .antlers: return "Рожки"
        case .headphones: return "Наушники"
        case .cap: return "Кепка"
        case .viking: return "Викинг"
        case .pirateHat: return "Пират"
        }
    }
}

public enum MascotFace: String, CaseIterable, Codable, Identifiable {
    case classic = "classic"
    case happy = "happy"
    case cool = "cool"
    case sleepy = "sleepy"
    case blush = "blush"
    case mustache = "mustache"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .classic: return "Классика"
        case .happy: return "Радость"
        case .cool: return "Авиаторы"
        case .sleepy: return "Сонный"
        case .blush: return "Румянец"
        case .mustache: return "Усы"
        }
    }
}

public enum MascotAccessory: String, CaseIterable, Codable, Identifiable {
    case redScarf = "redScarf"
    case blueScarf = "blueScarf"
    case stripedScarf = "stripedScarf"
    case bowtie = "bowtie"
    case goldChain = "goldChain"
    case flower = "flower"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .redScarf: return "Красный"
        case .blueScarf: return "Синий"
        case .stripedScarf: return "Полосатый"
        case .bowtie: return "Бабочка"
        case .goldChain: return "Цепь"
        case .flower: return "Цветок"
        }
    }
}

public enum UmbrellaSkin: String, CaseIterable, Codable, Identifiable {
    case skyGold = "skyGold"
    case berryRose = "berryRose"
    case mintGlass = "mintGlass"
    case sunset = "sunset"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .skyGold: return "Небо"
        case .berryRose: return "Ягода"
        case .mintGlass: return "Мята"
        case .sunset: return "Закат"
        }
    }
}

public enum CatBreed: String, CaseIterable, Codable, Identifiable {
    case black = "black"
    case ginger = "ginger"
    case white = "white"
    case calico = "calico"
    case siamese = "siamese"
    case tuxedo = "tuxedo"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .black: return "Чёрный"
        case .ginger: return "Рыжий"
        case .white: return "Снежный"
        case .calico: return "Трёхцвет."
        case .siamese: return "Сиамский"
        case .tuxedo: return "Смокинг"
        }
    }
}

public enum SnowmanBody: String, CaseIterable, Codable, Identifiable {
    case classic = "classic"
    case icy = "icy"
    case golden = "golden"
    case gingerbread = "gingerbread"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .classic: return "Снежный"
        case .icy: return "Ледяной"
        case .golden: return "Золотой"
        case .gingerbread: return "Пряник"
        }
    }
}

public enum MascotOutfit: String, CaseIterable, Codable, Identifiable {
    case none = "none"
    case cozySweater = "cozySweater"
    case santaCoat = "santaCoat"
    case hoodie = "hoodie"
    case tuxedoVest = "tuxedoVest"
    case puffer = "puffer"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "Без одежды"
        case .cozySweater: return "Свитер"
        case .santaCoat: return "Шуба"
        case .hoodie: return "Худи"
        case .tuxedoVest: return "Жилетка"
        case .puffer: return "Пуховик"
        }
    }
}

public enum PetSpecies: String, CaseIterable, Codable, Identifiable {
    case cat = "cat"
    case corgi = "corgi"
    case penguin = "penguin"
    case fox = "fox"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cat: return "Котёнок"
        case .corgi: return "Корги"
        case .penguin: return "Пингвин"
        case .fox: return "Лисичка"
        }
    }
}

public struct MascotStyle: Codable, Equatable, Hashable {
    public var hat: MascotHat
    public var face: MascotFace
    public var accessory: MascotAccessory
    public var umbrellaSkin: UmbrellaSkin
    public var catBreed: CatBreed
    public var snowmanBody: SnowmanBody
    public var outfit: MascotOutfit
    public var petSpecies: PetSpecies

    public init(
        hat: MascotHat = .topHat,
        face: MascotFace = .classic,
        accessory: MascotAccessory = .redScarf,
        umbrellaSkin: UmbrellaSkin = .skyGold,
        catBreed: CatBreed = .black,
        snowmanBody: SnowmanBody = .classic,
        outfit: MascotOutfit = .none,
        petSpecies: PetSpecies = .cat
    ) {
        self.hat = hat
        self.face = face
        self.accessory = accessory
        self.umbrellaSkin = umbrellaSkin
        self.catBreed = catBreed
        self.snowmanBody = snowmanBody
        self.outfit = outfit
        self.petSpecies = petSpecies
    }

    enum CodingKeys: String, CodingKey {
        case hat, face, accessory, umbrellaSkin, catBreed, snowmanBody, outfit, petSpecies
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hat = try c.decodeIfPresent(MascotHat.self, forKey: .hat) ?? .topHat
        face = try c.decodeIfPresent(MascotFace.self, forKey: .face) ?? .classic
        accessory = try c.decodeIfPresent(MascotAccessory.self, forKey: .accessory) ?? .redScarf
        umbrellaSkin = try c.decodeIfPresent(UmbrellaSkin.self, forKey: .umbrellaSkin) ?? .skyGold
        catBreed = try c.decodeIfPresent(CatBreed.self, forKey: .catBreed) ?? .black
        snowmanBody = try c.decodeIfPresent(SnowmanBody.self, forKey: .snowmanBody) ?? .classic
        outfit = try c.decodeIfPresent(MascotOutfit.self, forKey: .outfit) ?? .none
        petSpecies = try c.decodeIfPresent(PetSpecies.self, forKey: .petSpecies) ?? .cat
    }

    public static let customizerHeadlines: [String] = [
        "Стиль на все 100.",
        "Выглядит свежо.",
        "Он не сможет отказать.",
        "Снеговик одобряет.",
        "Зима в тренде."
    ]

    public func makeShareURL(theme: WeatherTheme, showPet: Bool) -> URL? {
        var comps = URLComponents()
        comps.scheme = "snowtop"
        comps.host = "pet"
        comps.queryItems = [
            URLQueryItem(name: "v", value: "1"),
            URLQueryItem(name: "t", value: theme.rawValue),
            URLQueryItem(name: "h", value: hat.rawValue),
            URLQueryItem(name: "f", value: face.rawValue),
            URLQueryItem(name: "a", value: accessory.rawValue),
            URLQueryItem(name: "u", value: umbrellaSkin.rawValue),
            URLQueryItem(name: "b", value: catBreed.rawValue),
            URLQueryItem(name: "s", value: snowmanBody.rawValue),
            URLQueryItem(name: "o", value: outfit.rawValue),
            URLQueryItem(name: "sp", value: petSpecies.rawValue),
            URLQueryItem(name: "p", value: showPet ? "1" : "0")
        ]
        return comps.url
    }

    public static func decodeShareURL(_ url: URL) -> (theme: WeatherTheme?, style: MascotStyle, showPet: Bool?)? {
        guard url.scheme?.lowercased() == "snowtop",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = comps.queryItems else {
            return nil
        }
        var map: [String: String] = [:]
        for item in items {
            if let v = item.value { map[item.name] = v }
        }
        var style = MascotStyle()
        if let rawH = map["h"], let h = MascotHat(rawValue: rawH) { style.hat = h }
        if let rawF = map["f"], let f = MascotFace(rawValue: rawF) { style.face = f }
        if let rawA = map["a"], let a = MascotAccessory(rawValue: rawA) { style.accessory = a }
        if let rawU = map["u"], let u = UmbrellaSkin(rawValue: rawU) { style.umbrellaSkin = u }
        if let rawB = map["b"], let b = CatBreed(rawValue: rawB) { style.catBreed = b }
        if let rawS = map["s"], let s = SnowmanBody(rawValue: rawS) { style.snowmanBody = s }
        if let rawO = map["o"], let o = MascotOutfit(rawValue: rawO) { style.outfit = o }
        if let rawSp = map["sp"], let sp = PetSpecies(rawValue: rawSp) { style.petSpecies = sp }
        let theme = map["t"].flatMap { WeatherTheme(rawValue: $0) }
        let pet: Bool? = map["p"].map { $0 != "0" }
        return (theme, style, pet)
    }
}

public enum WeatherDirectionPreset: String, CaseIterable, Identifiable {
    case left = "left"
    case down = "down"
    case right = "right"
    case gusts = "gusts"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .left: return "Влево"
        case .down: return "Прямо"
        case .right: return "Вправо"
        case .gusts: return "Порывы"
        }
    }

    public var symbolName: String {
        switch self {
        case .left: return "arrow.down.left"
        case .down: return "arrow.down"
        case .right: return "arrow.down.right"
        case .gusts: return "wind"
        }
    }
}

public struct AppEntry: Codable, Equatable, Hashable, Identifiable {
    public var bundleID: String
    public var name: String
    public var id: String { key }
    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
    public var key: String { bundleID.isEmpty ? name : bundleID }
}

public final class SnowPreferences: ObservableObject {
    public static let shared = SnowPreferences()
    public static let maxWindMagnitude: Double = 2.4
    private let defaults: UserDefaults

    @Published public var theme: WeatherTheme {
        didSet { defaults.set(theme.rawValue, forKey: "snow.theme") }
    }
    @Published public var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "snow.isEnabled") }
    }
    @Published public var flakeLimit: Double {
        didSet {
            let clamped = min(480, max(60, flakeLimit))
            if clamped != flakeLimit { flakeLimit = clamped; return }
            defaults.set(clamped, forKey: "snow.flakeLimit")
        }
    }
    @Published public var maxDrift: Double {
        didSet {
            let clamped = min(18, max(5, maxDrift))
            if clamped != maxDrift { maxDrift = clamped; return }
            defaults.set(clamped, forKey: "snow.maxDrift")
        }
    }
    @Published public var wind: Double {
        didSet {
            let lim = Self.maxWindMagnitude
            let clamped = min(lim, max(-lim, wind))
            if clamped != wind { wind = clamped; return }
            defaults.set(clamped, forKey: "snow.wind")
        }
    }
    @Published public var gustyWind: Bool {
        didSet { defaults.set(gustyWind, forKey: "snow.gustyWind") }
    }
    @Published public var showShovel: Bool {
        didSet { defaults.set(showShovel, forKey: "snow.showShovel") }
    }
    @Published public var showSnowman: Bool {
        didSet { defaults.set(showSnowman, forKey: "snow.showSnowman") }
    }
    @Published public var dockSnow: Bool {
        didSet { defaults.set(dockSnow, forKey: "snow.dockSnow") }
    }
    @Published public var showPet: Bool {
        didSet { defaults.set(showPet, forKey: "snow.showPet") }
    }
    @Published public var autoCleaner: Bool {
        didSet { defaults.set(autoCleaner, forKey: "snow.autoCleaner") }
    }
    @Published public var liveEvents: Bool {
        didSet { defaults.set(liveEvents, forKey: "snow.liveEvents") }
    }
    @Published public var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: "snow.soundEnabled") }
    }
    @Published public var cursorSweep: Bool {
        didSet { defaults.set(cursorSweep, forKey: "snow.cursorSweep") }
    }
    @Published public var musicDance: Bool {
        didSet { defaults.set(musicDance, forKey: "snow.musicDance") }
    }
    @Published public var autoPauseMeetings: Bool {
        didSet { defaults.set(autoPauseMeetings, forKey: "snow.autoPauseMeetings") }
    }
    @Published public var atmosphereFX: Bool {
        didSet { defaults.set(atmosphereFX, forKey: "snow.atmosphereFX") }
    }
    @Published public var liveWeatherSync: Bool {
        didSet { defaults.set(liveWeatherSync, forKey: "snow.liveWeatherSync") }
    }
    @Published public var mascotStyle: MascotStyle {
        didSet {
            if let data = try? JSONEncoder().encode(mascotStyle) {
                defaults.set(data, forKey: "snow.mascotStyle")
            }
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let rawTheme = defaults.string(forKey: "snow.theme"),
           let parsed = WeatherTheme(rawValue: rawTheme) {
            self.theme = parsed
        } else {
            self.theme = .snow
        }
        self.isEnabled = defaults.object(forKey: "snow.isEnabled") as? Bool ?? true
        let savedFlakes = defaults.object(forKey: "snow.flakeLimit") as? Double ?? 260
        self.flakeLimit = min(480, max(60, savedFlakes))
        let savedDrift = defaults.object(forKey: "snow.maxDrift") as? Double ?? 10
        self.maxDrift = min(18, max(5, savedDrift))
        let lim = Self.maxWindMagnitude
        let savedWind = defaults.object(forKey: "snow.wind") as? Double ?? 0
        self.wind = min(lim, max(-lim, savedWind))
        self.gustyWind = defaults.object(forKey: "snow.gustyWind") as? Bool ?? false
        self.showShovel = defaults.object(forKey: "snow.showShovel") as? Bool ?? true
        self.showSnowman = defaults.object(forKey: "snow.showSnowman") as? Bool ?? true
        self.dockSnow = defaults.object(forKey: "snow.dockSnow") as? Bool ?? true
        self.showPet = defaults.object(forKey: "snow.showPet") as? Bool ?? true
        self.autoCleaner = defaults.object(forKey: "snow.autoCleaner") as? Bool ?? true
        self.liveEvents = defaults.object(forKey: "snow.liveEvents") as? Bool ?? true
        self.soundEnabled = defaults.object(forKey: "snow.soundEnabled") as? Bool ?? true
        self.cursorSweep = defaults.object(forKey: "snow.cursorSweep") as? Bool ?? true
        self.musicDance = defaults.object(forKey: "snow.musicDance") as? Bool ?? true
        self.autoPauseMeetings = defaults.object(forKey: "snow.autoPauseMeetings") as? Bool ?? true
        self.atmosphereFX = defaults.object(forKey: "snow.atmosphereFX") as? Bool ?? true
        self.liveWeatherSync = defaults.object(forKey: "snow.liveWeatherSync") as? Bool ?? false
        if let data = defaults.data(forKey: "snow.mascotStyle"),
           let decoded = try? JSONDecoder().decode(MascotStyle.self, from: data) {
            self.mascotStyle = decoded
        } else {
            self.mascotStyle = MascotStyle()
        }
    }

    public var activeDirectionPreset: WeatherDirectionPreset? {
        if gustyWind { return .gusts }
        if abs(wind) <= 0.12 { return .down }
        if wind <= -0.8 { return .left }
        if wind >= 0.8 { return .right }
        return nil
    }

    public func applyDirectionPreset(_ preset: WeatherDirectionPreset) {
        switch preset {
        case .left:
            gustyWind = false
            wind = -1.35
        case .down:
            gustyWind = false
            wind = 0
        case .right:
            gustyWind = false
            wind = 1.35
        case .gusts:
            gustyWind = true
        }
    }

    public func resetWeather() {
        isEnabled = true
        flakeLimit = 260
        maxDrift = 10
        wind = 0
        gustyWind = false
        showShovel = true
        showSnowman = true
        dockSnow = true
        showPet = true
        autoCleaner = true
        liveEvents = true
        soundEnabled = true
        cursorSweep = true
        musicDance = true
        autoPauseMeetings = true
        atmosphereFX = true
        liveWeatherSync = false
        mascotStyle = MascotStyle()
    }
}

public final class ExclusionStore: ObservableObject {
    public static let shared = ExclusionStore()
    private let defaults: UserDefaults
    private let storageKey: String
    @Published public private(set) var entries: [AppEntry] = []

    public init(defaults: UserDefaults = .standard, key: String = "excludedAppsV1") {
        self.defaults = defaults
        self.storageKey = key
        load()
    }

    public func load() {
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([AppEntry].self, from: data) {
            entries = decoded
        } else {
            entries = []
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: storageKey)
        }
    }

    public func isExcluded(bundleID: String?, ownerName: String) -> Bool {
        let bid = bundleID ?? ""
        return entries.contains { e in
            (!bid.isEmpty && !e.bundleID.isEmpty && e.bundleID == bid) ||
            (e.name.caseInsensitiveCompare(ownerName) == .orderedSame)
        }
    }

    @discardableResult
    public func add(_ entry: AppEntry) -> Bool {
        guard !isExcluded(bundleID: entry.bundleID, ownerName: entry.name) else { return false }
        var next = entries
        next.append(entry)
        next.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        entries = next
        save()
        return true
    }

    public func remove(at index: Int) {
        guard entries.indices.contains(index) else { return }
        var next = entries
        next.remove(at: index)
        entries = next
        save()
    }

    public func remove(_ entry: AppEntry) {
        entries.removeAll { $0.key == entry.key }
        save()
    }
}

// MARK: - Weather physics & geometry helpers (tested)

public let snowCornerRadius: CGFloat = 10
public let dockCornerRadius: CGFloat = 20

public func effectiveWind(baseWind: CGFloat, gusty: Bool, timeSeconds: CGFloat, theme: WeatherTheme) -> CGFloat {
    var w = baseWind
    if gusty {
        let swing: CGFloat = (theme == .desert) ? 1.55 : 1.25
        let gust = sin(timeSeconds * 0.55) * swing + 0.42 * sin(timeSeconds * 1.37)
        w = max(-2.6, min(2.6, baseWind * 0.55 + gust))
    } else if theme == .desert && abs(baseWind) < 0.15 {
        // Desert sand always carries a subtle natural thermal breeze even in calm mode
        w += 0.55
    }
    return w
}

public func particleStepVelocity(
    theme: WeatherTheme,
    size: CGFloat,
    baseVy: CGFloat,
    phase: CGFloat,
    sway: CGFloat,
    wind: CGFloat
) -> CGVector {
    switch theme {
    case .snow:
        return CGVector(dx: sin(phase) * sway + wind * 1.15, dy: baseVy)
    case .rain:
        return CGVector(dx: wind * 3.2 + sin(phase) * 0.08, dy: baseVy)
    case .autumn:
        let glide = sin(phase) * (sway * 1.9) + cos(phase * 0.5) * 0.35
        let lift = -abs(sin(phase)) * 0.22
        return CGVector(dx: glide + wind * 1.45, dy: max(0.45, baseVy + lift))
    case .desert:
        let wave = sin(phase * 1.6) * (sway * 0.8)
        return CGVector(dx: wind * 2.85 + wave, dy: baseVy)
    }
}

/// Checks whether a falling raindrop hits the planted/held mini umbrella canopy.
/// Canopy dome sits ~20pt above the umbrella foot with half-width `canopyRadius`.
public func hitsUmbrellaCanopy(
    prevPoint: CGPoint,
    currPoint: CGPoint,
    umbrellaFoot: CGPoint,
    canopyRadius: CGFloat = 21
) -> Bool {
    let canopyY = umbrellaFoot.y - 21
    let minX = umbrellaFoot.x - canopyRadius
    let maxX = umbrellaFoot.x + canopyRadius
    guard currPoint.x >= minX && currPoint.x <= maxX else { return false }
    let normX = (currPoint.x - umbrellaFoot.x) / max(1, canopyRadius)
    let domeOffset = (1 - normX * normX) * 7.5
    let domeY = canopyY - domeOffset
    return (prevPoint.y <= domeY + 4 && currPoint.y >= domeY - 2) ||
           (currPoint.y >= domeY && currPoint.y <= umbrellaFoot.y + 2 && prevPoint.y <= umbrellaFoot.y)
}

public func windowCornerInset(_ ix: Int, width n: Int, radius: CGFloat = snowCornerRadius) -> CGFloat {
    let d = CGFloat(min(ix, n - ix))
    if d >= radius { return 0 }
    let t = radius - d
    return radius - (radius * radius - t * t).squareRoot()
}

public func driftVerticalSpan(
    windowTop: CGFloat,
    menuBarH: CGFloat,
    ix: Int,
    width n: Int,
    pileHeight h: CGFloat,
    isDock: Bool = false
) -> (upperY: CGFloat, lowerY: CGFloat) {
    let rad = isDock ? dockCornerRadius : snowCornerRadius
    let c = windowCornerInset(ix, width: n, radius: rad)
    let edgeY = windowTop + c
    let headroom = max(0, edgeY - menuBarH)
    let upH = min(h, headroom)
    let squeezed = max(0, h - upH)
    let d = CGFloat(min(ix, n - ix))
    if isDock {
        let endCap = min(1, d / 5.0)
        let cornerWrap = d < rad ? (1.0 - d / rad) * min(h * 0.55, 5.5) : 0
        let downH = (2.2 + cornerWrap) * endCap
        return (edgeY - upH, edgeY + downH)
    } else {
        let edgeFade = min(1, d / 14.0)
        let downH = (1.8 + 0.26 * squeezed) * edgeFade
        return (edgeY - upH, edgeY + downH)
    }
}

public func shouldShowDockSnow(
    screenSize: CGSize,
    menuBarH: CGFloat,
    bottomInset: CGFloat,
    dockRect: CGRect,
    appWindowRects: [CGRect]
) -> Bool {
    guard bottomInset >= 32, dockRect.width >= 120, dockRect.height >= 36 else { return false }
    let workW = screenSize.width
    let workH = max(1, screenSize.height - menuBarH - bottomInset)
    for r in appWindowRects {
        if r.width >= screenSize.width * 0.95 && r.height >= screenSize.height * 0.95 {
            return false
        }
        if r.width >= workW * 0.85 && r.height >= workH * 0.85 {
            return false
        }
        if r.maxY >= dockRect.minY - 10 && r.maxX > dockRect.minX + 8 && r.minX < dockRect.maxX - 8 {
            return false
        }
    }
    return true
}

public struct WindowOcclusionBox {
    public var real: CGRect
    public var excluded: Bool
    public init(real: CGRect, excluded: Bool = false) {
        self.real = real
        self.excluded = excluded
    }
}

public func isPointCovered(_ pt: CGPoint, above idx: Int, boxes: [WindowOcclusionBox], maxPile: CGFloat = 10) -> Bool {
    let limit = min(idx, boxes.count)
    for i in 0..<limit {
        let topPad: CGFloat = boxes[i].excluded ? (maxPile + 6) : 0
        let r = CGRect(x: boxes[i].real.minX,
                       y: boxes[i].real.minY - topPad,
                       width: boxes[i].real.width,
                       height: boxes[i].real.height + topPad)
        if r.contains(pt) { return true }
    }
    return false
}

public func isFlakeMaskedByExcludedFrontWindow(_ pt: CGPoint, boxes: [WindowOcclusionBox]) -> Bool {
    for b in boxes {
        if b.real.insetBy(dx: -2, dy: -2).contains(pt) {
            return b.excluded
        }
    }
    return false
}

// MARK: - Bug report diagnostics

public struct AppReportDiagnostic {
    public var appName: String
    public var bundleID: String
    public var appVersion: String
    public var windowFrame: CGRect
    public var menuBarHeight: CGFloat
    public var snowtopVersion: String
    public var macOSVersion: String

    public init(appName: String, bundleID: String, appVersion: String, windowFrame: CGRect,
                menuBarHeight: CGFloat, snowtopVersion: String, macOSVersion: String) {
        self.appName = appName
        self.bundleID = bundleID
        self.appVersion = appVersion
        self.windowFrame = windowFrame
        self.menuBarHeight = menuBarHeight
        self.snowtopVersion = snowtopVersion
        self.macOSVersion = macOSVersion
    }

    public func formatMarkdown(comment: String, hasScreenshotInClipboard: Bool) -> String {
        let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines: [String] = []
        lines.append("### Описание проблемы")
        lines.append(trimmed.isEmpty ? "_Опишите, что не так с погодой в этом приложении_" : trimmed)
        lines.append("")
        lines.append("### Скриншот")
        if hasScreenshotInClipboard {
            lines.append("> Скриншот скопирован в буфер обмена: нажмите **Cmd+V** прямо в это поле, чтобы вставить картинку.")
        } else {
            lines.append("_Прикрепите или вставьте скриншот (Cmd+V)_")
        }
        lines.append("")
        lines.append("### Диагностика приложения")
        lines.append("- **Приложение:** \(appName) (`\(bundleID.isEmpty ? "unknown" : bundleID)`, v\(appVersion.isEmpty ? "?" : appVersion))")
        lines.append("- **Окно:** `x=\(Int(windowFrame.minX)), y=\(Int(windowFrame.minY)), w=\(Int(windowFrame.width)), h=\(Int(windowFrame.height))` (menuBarH=`\(Int(menuBarHeight))`)")
        lines.append("- **Snowtop:** `v\(snowtopVersion)` | Тема: `\(SnowPreferences.shared.theme.rawValue)` | macOS `\(macOSVersion)`")
        return lines.joined(separator: "\n")
    }

    public func makeGitHubIssueURL(repo: String, comment: String, hasScreenshotInClipboard: Bool) -> URL? {
        let title = "[App] \(appName): погода ложится некорректно"
        let body = formatMarkdown(comment: comment, hasScreenshotInClipboard: hasScreenshotInClipboard)
        var comps = URLComponents(string: "https://github.com/\(repo)/issues/new")
        comps?.queryItems = [
            URLQueryItem(name: "title", value: title),
            URLQueryItem(name: "labels", value: "app-compat"),
            URLQueryItem(name: "body", value: body)
        ]
        return comps?.url
    }
}

// MARK: - Anonymous Install & Active Usage Telemetry (zero PII)

public enum AnonymousTelemetry {
    private static let installIDKey = "snowtop.anonymousInstallID"

    public static func installID(defaults: UserDefaults = .standard) -> (id: String, isFirstLaunch: Bool) {
        if let existing = defaults.string(forKey: installIDKey), existing.count >= 8 {
            return (existing, false)
        }
        let fresh = UUID().uuidString.lowercased()
        defaults.set(fresh, forKey: installIDKey)
        return (fresh, true)
    }

    public static func currentCPUArch() -> String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #else
        return "unknown"
        #endif
    }

    public static func currentMacOSVersion() -> String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    public static func makePayload(
        defaults: UserDefaults = .standard,
        appVersion: String,
        theme: WeatherTheme,
        event: String? = nil
    ) -> [String: String] {
        let info = installID(defaults: defaults)
        let resolvedEvent = event ?? (info.isFirstLaunch ? "first_launch" : "app_launch")
        return [
            "installId": info.id,
            "event": resolvedEvent,
            "appVersion": appVersion,
            "osVersion": currentMacOSVersion(),
            "arch": currentCPUArch(),
            "theme": theme.rawValue
        ]
    }

    public static func ping(
        defaults: UserDefaults = .standard,
        appVersion: String,
        theme: WeatherTheme,
        event: String? = nil,
        endpoint: URL = URL(string: "https://snowtop-chi.vercel.app/api/telemetry")!
    ) {
        let payload = makePayload(defaults: defaults, appVersion: appVersion, theme: theme, event: event)
        guard let body = try? JSONSerialization.data(withJSONObject: payload, options: []) else { return }
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.timeoutInterval = 5
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Snowtop/\(appVersion)", forHTTPHeaderField: "User-Agent")
        req.httpBody = body
        URLSession.shared.dataTask(with: req) { _, _, _ in }.resume()
    }
}

// MARK: - Auto-Update Manifest, Version Comparison & Safe Target Resolution

public struct UpdateReleaseInfo: Equatable {
    public let version: String
    public let downloadURL: URL
    public let fallbackURL: URL?
    public let cdnURL: URL?
    public let title: String
    public let notice: String
    public let isCritical: Bool

    public init(
        version: String,
        downloadURL: URL,
        fallbackURL: URL? = nil,
        cdnURL: URL? = nil,
        title: String,
        notice: String,
        isCritical: Bool = false
    ) {
        self.version = version
        self.downloadURL = downloadURL
        self.fallbackURL = fallbackURL
        self.cdnURL = cdnURL
        self.title = title
        self.notice = notice
        self.isCritical = isCritical
    }
}

public enum UpdateManifestParser {
    private static let lastPromptVersionKey = "snowtop.updater.lastPromptVersion"
    private static let lastPromptTimestampKey = "snowtop.updater.lastPromptAt"

    public static func cleanVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        if let dash = s.firstIndex(of: "-") {
            s = String(s[..<dash])
        }
        return s
    }

    public static func isVersionNewer(_ candidate: String, than current: String) -> Bool {
        let a = cleanVersion(candidate).split(separator: ".").map { Int($0) ?? 0 }
        let b = cleanVersion(current).split(separator: ".").map { Int($0) ?? 0 }
        let count = max(a.count, b.count)
        for i in 0..<count {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    public static func parseVercelManifest(_ data: Data, currentVersion: String) -> UpdateReleaseInfo? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawVer = obj["version"] as? String else {
            return nil
        }
        let ver = cleanVersion(rawVer)
        guard !ver.isEmpty, isVersionNewer(ver, than: currentVersion) else { return nil }
        guard let dlStr = obj["downloadUrl"] as? String, let dlURL = URL(string: dlStr) else { return nil }

        let fallbackURL = (obj["fallbackUrl"] as? String).flatMap(URL.init(string:))
        let cdnURL = (obj["cdnUrl"] as? String).flatMap(URL.init(string:))
        let critBelow = (obj["criticalBelow"] as? String) ?? "1.2.0"
        let isCrit = isVersionNewer(critBelow, than: currentVersion)
        let title = (obj["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let notice = (obj["notice"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        return UpdateReleaseInfo(
            version: ver,
            downloadURL: dlURL,
            fallbackURL: fallbackURL,
            cdnURL: cdnURL,
            title: (title?.isEmpty == false) ? title! : "Доступна новая сборка Snowtop v\(ver)",
            notice: (notice?.isEmpty == false) ? notice! : "Рекомендуем обновить приложение до актуальной сборки.",
            isCritical: isCrit
        )
    }

    public static func parseGitHubRelease(_ data: Data, currentVersion: String) -> UpdateReleaseInfo? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String else {
            return nil
        }
        let ver = cleanVersion(tag)
        guard !ver.isEmpty, isVersionNewer(ver, than: currentVersion) else { return nil }
        let assets = obj["assets"] as? [[String: Any]] ?? []
        guard let zipStr = assets.compactMap({ $0["browser_download_url"] as? String }).first(where: { $0.hasSuffix(".zip") }),
              let zipURL = URL(string: zipStr) else {
            return nil
        }

        let body = (obj["body"] as? String) ?? ""
        let cleanLine = body
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "").trimmingCharacters(in: .whitespaces) }
            .first(where: { !$0.isEmpty && !$0.hasPrefix("http") })

        return UpdateReleaseInfo(
            version: ver,
            downloadURL: zipURL,
            fallbackURL: nil,
            cdnURL: URL(string: "https://snowtop-chi.vercel.app/downloads/Snowtop-\(ver).zip"),
            title: "Доступна новая сборка Snowtop v\(ver)",
            notice: cleanLine ?? "Исправлена стабильность работы поверх всех окон macOS. Обновление установится автоматически.",
            isCritical: isVersionNewer("1.2.0", than: currentVersion)
        )
    }

    public static func resolveInstallTargetPath(
        currentBundlePath: String,
        parentWritable: Bool,
        applicationsWritable: Bool,
        homeDirectory: String
    ) -> String {
        let isTranslocated = currentBundlePath.contains("/AppTranslocation/")
        let isMountedVolume = currentBundlePath.hasPrefix("/Volumes/")
        let isAppBundle = currentBundlePath.hasSuffix(".app")

        if !isTranslocated && !isMountedVolume && isAppBundle && parentWritable {
            return currentBundlePath
        }
        if applicationsWritable {
            return "/Applications/Snowtop.app"
        }
        let cleanHome = homeDirectory.hasSuffix("/") ? String(homeDirectory.dropLast()) : homeDirectory
        return "\(cleanHome)/Applications/Snowtop.app"
    }

    public static func shouldAutoPromptModal(
        defaults: UserDefaults,
        version: String,
        isCritical: Bool,
        now: TimeInterval = Date().timeIntervalSince1970
    ) -> Bool {
        let lastVer = defaults.string(forKey: lastPromptVersionKey) ?? ""
        let lastAt = defaults.double(forKey: lastPromptTimestampKey)
        if lastVer != version || lastAt <= 0 {
            return true
        }
        let cooldown: TimeInterval = isCritical ? (4 * 3600) : (12 * 3600)
        return (now - lastAt) >= cooldown
    }

    public static func recordModalPrompt(
        defaults: UserDefaults,
        version: String,
        now: TimeInterval = Date().timeIntervalSince1970
    ) {
        defaults.set(version, forKey: lastPromptVersionKey)
        defaults.set(now, forKey: lastPromptTimestampKey)
    }
}

public final class UpdateStateStore: ObservableObject {
    public static let shared = UpdateStateStore()
    @Published public var availableUpdate: UpdateReleaseInfo? = nil
    @Published public var isInstalling: Bool = false
    @Published public var errorMessage: String? = nil

    public init() {}
}

// MARK: - WindowServer Click-Through Hit-Testing Helper

public enum OverlayHitTesting {
    /// Returns true ONLY when the mouse cursor is directly over an interactive figurine silhouette
    /// below the macOS menu bar, or while an active drag is already in progress.
    /// Keeps `window.ignoresMouseEvents = true` 99.9% of the time so WindowServer never intercepts clicks.
    public static func shouldCaptureMouse(
        dragging: Bool,
        isEnabled: Bool,
        isVisible: Bool,
        cursorScreenPoint: CGPoint,
        primaryScreenHeight: CGFloat,
        menuBarHeight: CGFloat,
        windowFrame: CGRect,
        localCenter: CGPoint,
        radius: CGFloat
    ) -> Bool {
        guard isEnabled && isVisible else { return false }
        if dragging { return true }

        if primaryScreenHeight > 0 {
            let cgY = primaryScreenHeight - cursorScreenPoint.y
            if cgY < menuBarHeight {
                return false
            }
        }

        guard windowFrame.contains(cursorScreenPoint) else { return false }
        let localX = cursorScreenPoint.x - windowFrame.minX
        let localY = cursorScreenPoint.y - windowFrame.minY
        let dx = localX - localCenter.x
        let dy = localY - localCenter.y
        return (dx * dx + dy * dy) <= (radius * radius)
    }
}

// MARK: - Bundle Path Classifier & Auto-Move to /Applications

public enum AppInstallLocation: String, Equatable {
    case applications
    case diskImage
    case translocated
    case downloadsOrTemp
    case developmentOrCustom
}

public enum AppInstallService {
    private static func trimTrailingSlash(_ path: String) -> String {
        var s = path.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.count > 1 && s.hasSuffix("/") {
            s.removeLast()
        }
        return s
    }

    public static func classify(
        bundlePath: String,
        homeDirectory: String = NSHomeDirectory()
    ) -> AppInstallLocation {
        let path = trimTrailingSlash(bundlePath)
        guard path.hasSuffix(".app") else {
            return .developmentOrCustom
        }
        let home = trimTrailingSlash(homeDirectory)

        if path.contains("/AppTranslocation/") ||
           path.hasPrefix("/private/var/folders/") ||
           path.hasPrefix("/var/folders/") {
            return .translocated
        }

        if path.hasPrefix("/Volumes/") {
            return .diskImage
        }

        if path.hasPrefix("/Applications/") ||
           (!home.isEmpty && path.hasPrefix("\(home)/Applications/")) {
            return .applications
        }

        if (!home.isEmpty && (path.hasPrefix("\(home)/Downloads/") || path.hasPrefix("\(home)/Desktop/"))) ||
           path.hasPrefix("/tmp/") ||
           path.hasPrefix("/private/tmp/") {
            return .downloadsOrTemp
        }

        return .developmentOrCustom
    }

    public static func shouldPromptMoveOnLaunch(location: AppInstallLocation) -> Bool {
        switch location {
        case .diskImage, .translocated, .downloadsOrTemp:
            return true
        case .applications, .developmentOrCustom:
            return false
        }
    }

    public static func canOfferMoveToApplications(
        bundlePath: String = Bundle.main.bundlePath,
        homeDirectory: String = NSHomeDirectory()
    ) -> Bool {
        let path = trimTrailingSlash(bundlePath)
        guard path.hasSuffix(".app") else { return false }
        return classify(bundlePath: path, homeDirectory: homeDirectory) != .applications
    }

    public static func preferredDestinationPath(
        bundleName: String = "Snowtop.app",
        applicationsWritable: Bool,
        homeDirectory: String = NSHomeDirectory()
    ) -> String {
        if applicationsWritable {
            return "/Applications/\(bundleName)"
        }
        let home = trimTrailingSlash(homeDirectory)
        return "\(home)/Applications/\(bundleName)"
    }

    public static func clearQuarantine(at bundlePath: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
        proc.arguments = ["-dr", "com.apple.quarantine", bundlePath]
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        try? proc.run()
        proc.waitUntilExit()
    }

    /// Copies the `.app` bundle into `/Applications` (with automatic fallback to `~/Applications`)
    /// using `/usr/bin/ditto` and removes `com.apple.quarantine`.
    @discardableResult
    public static func installBundleToApplications(
        sourceBundlePath: String,
        applicationsDirectory: String = "/Applications",
        homeDirectory: String = NSHomeDirectory(),
        bundleName: String = "Snowtop.app",
        runQuarantineClear: Bool = true,
        fileManager: FileManager = .default
    ) throws -> String {
        let src = trimTrailingSlash(sourceBundlePath)
        guard src.hasSuffix(".app"), fileManager.fileExists(atPath: src) else {
            throw NSError(domain: "SnowtopInstall", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Исходный пакет Snowtop.app не найден."
            ])
        }

        let cleanApps = trimTrailingSlash(applicationsDirectory)
        let cleanHome = trimTrailingSlash(homeDirectory)
        let candidates = [
            "\(cleanApps)/\(bundleName)",
            "\(cleanHome)/Applications/\(bundleName)"
        ]

        var lastError: Error?
        for dest in candidates {
            if dest == src {
                if runQuarantineClear { clearQuarantine(at: dest) }
                return dest
            }
            let parent = (dest as NSString).deletingLastPathComponent
            do {
                if !fileManager.fileExists(atPath: parent) {
                    try fileManager.createDirectory(atPath: parent, withIntermediateDirectories: true)
                }
                guard fileManager.isWritableFile(atPath: parent) else {
                    throw NSError(domain: "SnowtopInstall", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "Нет прав на запись в \(parent)"
                    ])
                }
                let staging = "\(parent)/.snowtop-staging-\(UUID().uuidString).app"
                defer { try? fileManager.removeItem(atPath: staging) }

                let ditto = Process()
                ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                ditto.arguments = [src, staging]
                try ditto.run()
                ditto.waitUntilExit()
                guard ditto.terminationStatus == 0 else {
                    throw NSError(domain: "SnowtopInstall", code: Int(ditto.terminationStatus), userInfo: [
                        NSLocalizedDescriptionKey: "Не удалось скопировать пакет через ditto"
                    ])
                }

                if fileManager.fileExists(atPath: dest) {
                    try fileManager.removeItem(atPath: dest)
                }
                try fileManager.moveItem(atPath: staging, toPath: dest)
                if runQuarantineClear {
                    clearQuarantine(at: dest)
                }
                return dest
            } catch {
                lastError = error
                continue
            }
        }

        throw lastError ?? NSError(domain: "SnowtopInstall", code: 3, userInfo: [
            NSLocalizedDescriptionKey: "Не удалось перенести Snowtop.app в папку Программы."
        ])
    }
}

// MARK: - Launch at Login Service (SMAppService primary, Plist injectable test fallback)

public protocol LaunchAtLoginBackend {
    var isRegistered: Bool { get }
    func register() throws
    func unregister() throws
}

public final class SystemSMAppServiceBackend: LaunchAtLoginBackend {
    public init() {}

    public var isRegistered: Bool {
        SMAppService.mainApp.status == .enabled
    }

    public func register() throws {
        if SMAppService.mainApp.status != .enabled {
            try SMAppService.mainApp.register()
        }
    }

    public func unregister() throws {
        let st = SMAppService.mainApp.status
        if st == .enabled || st == .requiresApproval {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// Injectable plist backend reserved strictly for unit tests (never writes to `~/Library/LaunchAgents` in production).
public final class PlistLaunchAgentBackend: LaunchAtLoginBackend {
    public let directoryURL: URL
    public let label: String
    public let executablePath: String
    private let fileManager: FileManager

    public init(
        directoryURL: URL,
        label: String = "dev.lookforexcuses.snowtop",
        executablePath: String = "/Applications/Snowtop.app/Contents/MacOS/snowtop",
        fileManager: FileManager = .default
    ) {
        self.directoryURL = directoryURL
        self.label = label
        self.executablePath = executablePath
        self.fileManager = fileManager
    }

    public var plistURL: URL {
        directoryURL.appendingPathComponent("\(label).plist")
    }

    public var isRegistered: Bool {
        fileManager.fileExists(atPath: plistURL.path)
    }

    public func register() throws {
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        let dict: [String: Any] = [
            "Label": label,
            "ProgramArguments": [executablePath],
            "RunAtLoad": true,
            "LimitLoadToSessionType": "Aqua"
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
        try data.write(to: plistURL, options: .atomic)
    }

    public func unregister() throws {
        if fileManager.fileExists(atPath: plistURL.path) {
            try fileManager.removeItem(at: plistURL)
        }
    }
}

public final class LaunchAtLoginService {
    public static let configuredKey = "launchAtLoginConfigured"
    public static let enabledKey = "launchAtLoginEnabled"
    public static let pendingEnableAfterMoveKey = "snowtop.pendingLaunchAtLoginAfterMove"

    public static let shared = LaunchAtLoginService()

    private let defaults: UserDefaults
    private let primaryBackend: LaunchAtLoginBackend
    private let fallbackBackend: LaunchAtLoginBackend?

    public init(
        defaults: UserDefaults = .standard,
        primaryBackend: LaunchAtLoginBackend = SystemSMAppServiceBackend(),
        fallbackBackend: LaunchAtLoginBackend? = nil
    ) {
        self.defaults = defaults
        self.primaryBackend = primaryBackend
        self.fallbackBackend = fallbackBackend
    }

    public var isConfigured: Bool {
        defaults.object(forKey: Self.configuredKey) as? Bool ?? false
    }

    public var isEnabled: Bool {
        if primaryBackend.isRegistered {
            return true
        }
        if let fb = fallbackBackend, fb.isRegistered {
            return true
        }
        return false
    }

    public func markPendingEnableAfterMove() {
        defaults.set(true, forKey: Self.pendingEnableAfterMoveKey)
    }

    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Bool {
        var applied = false
        do {
            if enabled {
                try primaryBackend.register()
            } else {
                try primaryBackend.unregister()
            }
            if let fb = fallbackBackend, !enabled, fb.isRegistered {
                try? fb.unregister()
            }
            applied = true
        } catch {
            if let fb = fallbackBackend {
                do {
                    if enabled {
                        try fb.register()
                    } else {
                        try fb.unregister()
                    }
                    applied = true
                } catch {
                    NSLog("LaunchAtLogin fallback error: \(error)")
                }
            } else {
                NSLog("LaunchAtLogin SMAppService error: \(error)")
            }
        }

    let nowActive = enabled ? (isEnabled || applied) : isEnabled
        defaults.set(true, forKey: Self.configuredKey)
        defaults.set(enabled ? nowActive : false, forKey: Self.enabledKey)
        return applied
    }

    /// Automatically registers launch-at-login on the first launch from `/Applications` (or after auto-move),
    /// while strictly respecting a manual user opt-out (`launchAtLoginConfigured = true`, `launchAtLoginEnabled = false`).
    public func configureOnLaunchIfNeeded(location: AppInstallLocation) {
        guard location == .applications else { return }

        if defaults.bool(forKey: Self.pendingEnableAfterMoveKey) {
            defaults.removeObject(forKey: Self.pendingEnableAfterMoveKey)
            _ = setEnabled(true)
            return
        }

        if !isConfigured {
            _ = setEnabled(true)
            return
        }

        let desired = defaults.bool(forKey: Self.enabledKey)
        if desired && !isEnabled {
            _ = setEnabled(true)
        }
    }
}

// MARK: - Desktop Pet Eye-Tracking & Snowball Bounce Math (v1.3)

/// Computes clamped pupil offset in AppKit/CG coordinates (`dy` positive = upward in AppKit,
/// or screen-space delta when both points share the same coordinate space).
public func eyeLookOffset(
    petPoint: CGPoint,
    cursorPoint: CGPoint,
    maxOffset: CGFloat = 1.8,
    deadZone: CGFloat = 120.0
) -> CGVector {
    let dx = cursorPoint.x - petPoint.x
    let dy = cursorPoint.y - petPoint.y
    let dist = hypot(dx, dy)
    guard dist > 0.5 else { return .zero }
    let strength = min(1.0, dist / max(1.0, deadZone))
    let mag = maxOffset * strength
    return CGVector(dx: (dx / dist) * mag, dy: (dy / dist) * mag)
}

/// Evaluates whether a falling snowball hits the top drift surface of a window and returns the bounce impulse.
public func snowballSurfaceImpact(
    prevY: CGFloat,
    currY: CGFloat,
    ballX: CGFloat,
    windowRect: CGRect,
    pileAtX: CGFloat,
    menuBarH: CGFloat,
    isDock: Bool
) -> CGFloat? {
    guard ballX > windowRect.minX + 6 && ballX < windowRect.maxX - 6 else { return nil }
    let ix = Int(ballX - windowRect.minX)
    let span = driftVerticalSpan(
        windowTop: windowRect.minY,
        menuBarH: menuBarH,
        ix: ix,
        width: max(2, Int(windowRect.width)),
        pileHeight: pileAtX,
        isDock: isDock
    )
    let surfY = max(menuBarH, span.upperY)
    if prevY <= surfY + 2 && currY >= surfY - 1 {
        return surfY
    }
    return nil
}

/// Computes parabolic arc point when the desktop pet leaps from one window roof to another (`progress` in 0...1).
public func petJumpPoint(
    from start: CGPoint,
    to end: CGPoint,
    progress: CGFloat,
    arcHeight: CGFloat = 46.0
) -> CGPoint {
    let t = min(1.0, max(0.0, progress))
    let x = start.x + (end.x - start.x) * t
    let linearY = start.y + (end.y - start.y) * t
    let lift = 4.0 * arcHeight * t * (1.0 - t)
    return CGPoint(x: x, y: linearY - lift)
}

// MARK: - v1.4 Cursor Sweep, Live WMO Weather & Meeting Auto-Pause

/// Maps Open-Meteo WMO weather code + wind + temperature to a Snowtop theme, wind tilt, and flake limit.
public func mapWMOCodeToWeather(
    wmoCode: Int,
    windSpeedKmh: Double,
    temperatureC: Double
) -> (theme: WeatherTheme, wind: Double, intensity: Double) {
    let windNorm = min(SnowPreferences.maxWindMagnitude, max(0.0, windSpeedKmh / 16.0))
    switch wmoCode {
    case 71, 73, 75, 77, 85, 86:
        let heavy = (wmoCode == 75 || wmoCode == 86) ? 380.0 : 280.0
        return (.snow, windNorm, heavy)
    case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99:
        let heavy = (wmoCode >= 65 || wmoCode >= 81) ? 400.0 : 280.0
        return (.rain, windNorm, heavy)
    default:
        if temperatureC >= 22.0 {
            return (.desert, max(0.4, windNorm), 220.0)
        } else if temperatureC <= 1.0 {
            return (.snow, windNorm, 200.0)
        } else {
            return (.autumn, max(0.3, windNorm), 220.0)
        }
    }
}

public let meetingPauseOwners: Set<String> = [
    "zoom.us",
    "Keynote",
    "OBS",
    "OBS Studio",
    "Microsoft Teams",
    "Webex"
]

/// Returns true when a fullscreen presentation or video-call window covers the primary screen.
public func shouldAutoPauseForMeetingWindow(
    ownerName: String,
    windowFrame: CGRect,
    screenSize: CGSize
) -> Bool {
    guard meetingPauseOwners.contains(ownerName) else { return false }
    return windowFrame.width >= screenSize.width * 0.94 && windowFrame.height >= screenSize.height * 0.92
}

/// Checks if rapid cursor movement sweeps along a window top surface and returns sweep speed (> 0 when active).
public func cursorSweepSpeed(
    prevPoint: CGPoint,
    currPoint: CGPoint,
    windowRect: CGRect,
    pileAtX: CGFloat
) -> CGFloat? {
    guard pileAtX > 1.2,
          currPoint.x >= windowRect.minX + 6,
          currPoint.x <= windowRect.maxX - 6,
          currPoint.y >= windowRect.minY - max(18, pileAtX + 6),
          currPoint.y <= windowRect.minY + 12 else {
        return nil
    }
    let speed = hypot(currPoint.x - prevPoint.x, currPoint.y - prevPoint.y)
    return speed >= 6.0 ? min(36.0, speed) : nil
}
