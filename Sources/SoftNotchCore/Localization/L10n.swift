import Foundation
import Combine

public enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case system = "system"
    case uk = "uk"
    case en = "en"

    public var id: String { rawValue }

    @MainActor
    public var displayName: String {
        switch self {
        case .system: return L10n.shared.tr("lang.system")
        case .uk: return "Українська"
        case .en: return "English"
        }
    }
}

@MainActor
public final class L10n: ObservableObject {
    public static let shared = L10n()
    public static let didChange = Notification.Name("SoftNotch.L10nDidChange")

    private let defaults: UserDefaults
    private let key = "SoftNotch.language"

    @Published public private(set) var mode: AppLanguage
    @Published public private(set) var effective: AppLanguage

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.string(forKey: key) ?? AppLanguage.system.rawValue
        let parsed = AppLanguage(rawValue: raw) ?? .system
        self.mode = parsed
        self.effective = Self.resolveEffective(parsed)
    }

    public func set(_ language: AppLanguage) {
        mode = language
        effective = Self.resolveEffective(language)
        defaults.set(language.rawValue, forKey: key)
        NotificationCenter.default.post(name: Self.didChange, object: self)
    }

    public static func resolveEffective(_ mode: AppLanguage, preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        switch mode {
        case .uk: return .uk
        case .en: return .en
        case .system:
            if let first = preferredLanguages.first?.lowercased(), first.hasPrefix("uk") {
                return .uk
            }
            return .en
        }
    }

    public func tr(_ key: String) -> String {
        let lang = effective == .uk ? "uk" : "en"
        return Self.translations[key]?[lang] ?? Self.translations[key]?["en"] ?? key
    }

    public func tr(_ key: String, _ args: CVarArg...) -> String {
        String(format: tr(key), locale: Locale(identifier: effective == .uk ? "uk_UA" : "en_US"), arguments: args)
    }

    public static func text(_ key: String) -> String {
        MainActor.assumeIsolated {
            shared.tr(key)
        }
    }

    // Complete bilingual dictionary (Ukrainian + English)
    public static let translations: [String: [String: String]] = [
        // General / App
        "app.name": ["uk": "SoftNotch", "en": "SoftNotch"],
        "lang.system": ["uk": "Системна", "en": "System"],
        "menu.openPanel": ["uk": "Відкрити панель", "en": "Open Panel"],
        "menu.collapsePanel": ["uk": "Згорнути панель", "en": "Collapse Panel"],
        "menu.settings": ["uk": "Налаштування…", "en": "Settings…"],
        "menu.demoAlert": ["uk": "Тест сяйва та зарядки", "en": "Test Glow & Charging"],
        "menu.restoreActivity": ["uk": "Відновити згорнуте", "en": "Restore Dismissed"],
        "menu.quit": ["uk": "Вийти з SoftNotch", "en": "Quit SoftNotch"],

        // Tabs in Expanded Deck
        "tab.media": ["uk": "Медіа", "en": "Media"],
        "tab.activities": ["uk": "Батарея", "en": "Battery"],
        "tab.tray": ["uk": "Файли й нотатки", "en": "Tray & Notes"],

        // Compact / Media
        "media.nothingPlaying": ["uk": "Нічого не відтворюється", "en": "Nothing Playing"],
        "media.openPlayer": ["uk": "Увімкніть музику або відео", "en": "Play music or video"],
        "media.lyrics": ["uk": "Текст пісні", "en": "Lyrics"],
        "media.lyricsLoading": ["uk": "Пошук тексту…", "en": "Fetching lyrics…"],
        "media.lyricsUnavailable": ["uk": "Текст пісні не знайдено", "en": "No lyrics found"],
        "media.output": ["uk": "Аудіовихід", "en": "Audio Output"],

        // Metrics
        "metric.cpu": ["uk": "Процесор", "en": "CPU"],
        "metric.ram": ["uk": "Пам'ять", "en": "Memory"],
        "metric.temp": ["uk": "Температура", "en": "Temp"],
        "metric.battery": ["uk": "Батарея", "en": "Battery"],
        "metric.batteryHoursShort": ["uk": "г", "en": "h"],
        "metric.batteryMinutesShort": ["uk": "хв", "en": "m"],
        "metric.batteryCalculating": ["uk": "Розрахунок…", "en": "Calculating…"],
        "metric.disk": ["uk": "Диск вільно", "en": "Disk Free"],
        "metric.uptime": ["uk": "Аптайм", "en": "Uptime"],
        "metric.network": ["uk": "Мережа", "en": "Network"],
        "metric.vpn": ["uk": "VPN", "en": "VPN"],
        "metric.topProcesses": ["uk": "Топ мережевих процесів", "en": "Top Network Processes"],
        "metric.runningProcesses": ["uk": "Активні процеси", "en": "Running Processes"],
        "metric.killProcess": ["uk": "Завершити", "en": "Quit"],
        "metric.forceKill": ["uk": "Примусово", "en": "Force Quit"],
        "metric.purgeMemory": ["uk": "Очистити кеш RAM", "en": "Purge RAM Cache"],
        "metric.purging": ["uk": "Очищення…", "en": "Purging…"],
        "metric.purged": ["uk": "Кеш очищено", "en": "Cache purged"],
        "metric.purgeCancelled": ["uk": "Скасовано", "en": "Cancelled"],
        "metric.purgeFailed": ["uk": "Потрібні права адміністратора", "en": "Admin privileges required"],

        // Alerts & HUD
        "hud.volume": ["uk": "Гучність", "en": "Volume"],
        "hud.muted": ["uk": "Без звуку", "en": "Muted"],
        "hud.brightness": ["uk": "Яскравість", "en": "Brightness"],
        "hud.charging": ["uk": "Заряджається", "en": "Charging"],
        "hud.batteryFull": ["uk": "Заряджено повністю", "en": "Fully Charged"],
        "hud.batteryLow": ["uk": "Низький заряд", "en": "Low Battery"],
        "hud.ramAlert": ["uk": "Високе завантаження RAM", "en": "High Memory Usage"],
        "hud.cpuAlert": ["uk": "Високе навантаження CPU", "en": "High CPU Load"],
        "hud.tempAlert": ["uk": "Висока температура", "en": "High Temperature"],
        "hud.wifiConnected": ["uk": "Wi-Fi підключено", "en": "Wi-Fi Connected"],
        "hud.wifiDisconnected": ["uk": "Wi-Fi відключено", "en": "Wi-Fi Disconnected"],
        "hud.bluetoothConnected": ["uk": "Bluetooth підключено", "en": "Bluetooth Connected"],
        "hud.vpnConnected": ["uk": "VPN активний", "en": "VPN Connected"],
        "hud.vpnDisconnected": ["uk": "VPN вимкнено", "en": "VPN Disconnected"],
        "hud.driveMounted": ["uk": "Підключено накопичувач", "en": "External Drive Mounted"],

        // Productivity Deck & Tools
        "deck.profiles": ["uk": "Профілі задач", "en": "Task Profiles"],
        "deck.addProfile": ["uk": "Новий профіль", "en": "New Profile"],
        "deck.apps": ["uk": "Швидкий запуск", "en": "Quick Launch"],
        "deck.addApp": ["uk": "Додати програму…", "en": "Add App…"],
        "deck.shelf": ["uk": "Полиця файлів та AirDrop", "en": "File Tray & AirDrop"],
        "deck.dropHint": ["uk": "Перетягніть файли сюди", "en": "Drop files here"],
        "deck.airdrop": ["uk": "AirDrop", "en": "AirDrop"],
        "deck.clearShelf": ["uk": "Очистити", "en": "Clear"],
        "tools.notes": ["uk": "Швидкі нотатки", "en": "Quick Notes"],
        "tools.notesPlaceholder": ["uk": "Запишіть ідею або посилання…", "en": "Jot down a note or link…"],
        "tools.clipboard": ["uk": "Буфер обміну (лише RAM)", "en": "Clipboard (RAM-only)"],
        "tools.clipboardOff": ["uk": "Історія буфера вимкнена (увімкніть у Налаштуваннях)", "en": "Clipboard history is off (enable in Settings)"],
        "tools.clipboardClear": ["uk": "Очистити буфер", "en": "Clear History"],
        "tools.timer": ["uk": "Таймер", "en": "Timer"],
        "tools.timerStart": ["uk": "Старт", "en": "Start"],
        "tools.timerStop": ["uk": "Стоп", "en": "Stop"],
        "tools.calendar": ["uk": "Найближча подія", "en": "Next Event"],
        "tools.calendarNoAccess": ["uk": "Надайте доступ до Календаря", "en": "Grant Calendar access"],
        "tools.calendarNone": ["uk": "Сьогодні подій немає", "en": "No upcoming events today"],
        "tools.capture": ["uk": "Знімок та запис екрана", "en": "Screenshot & Screen Recording"],
        "tools.screenshotArea": ["uk": "Знімок області", "en": "Capture Area"],
        "tools.screenshotFull": ["uk": "Знімок екрана", "en": "Capture Screen"],
        "tools.recordScreen": ["uk": "Запис екрана", "en": "Record Screen"],
        "tools.stopRecording": ["uk": "Зупинити запис", "en": "Stop Recording"],
        "tools.mic": ["uk": "Мікрофон", "en": "Microphone"],
        "tools.sysAudio": ["uk": "Системний звук", "en": "System Audio"],
        "tools.downloads": ["uk": "Завантаження", "en": "Downloads"],
        "tools.keyboardMode": ["uk": "Windows-клавіатура", "en": "Windows Keyboard"],
        "tools.keyboardActive": ["uk": "Активно (Alt+Shift / Ctrl→Cmd)", "en": "Active (Alt+Shift / Ctrl→Cmd)"],
        "tools.keyboardWaiting": ["uk": "Очікування зовнішньої клавіатури", "en": "Waiting for external keyboard"],
        "tools.keyboardOff": ["uk": "Вимкнено", "en": "Off"],
        "tools.keyboardPermission": ["uk": "Потрібен дозвіл Input Monitoring", "en": "Input Monitoring permission required"],

        // Settings
        "settings.title": ["uk": "Налаштування SoftNotch", "en": "SoftNotch Settings"],
        "settings.section.general": ["uk": "Загальні", "en": "General"],
        "settings.section.appearance": ["uk": "Вигляд та капсула", "en": "Appearance & Capsule"],
        "settings.section.hud": ["uk": "Сяйво та алерти", "en": "Glow & Alerts"],
        "settings.section.activities": ["uk": "Live Activities та алерти", "en": "Live Activities & Alerts"],
        "settings.section.tools": ["uk": "Інструменти", "en": "Tools"],
        "settings.section.privacy": ["uk": "Приватність та дозволи", "en": "Privacy & Permissions"],
        "perm.calendarShort": ["uk": "Показувати події Календаря", "en": "Show Calendar Events"],

        "settings.language": ["uk": "Мова інтерфейсу", "en": "Interface Language"],
        "settings.launchAtLogin": ["uk": "Запускати при вході в систему", "en": "Launch at Login"],
        "settings.showMenuBarIcon": ["uk": "Показувати іконку в меню-барі", "en": "Show Menu Bar Icon"],
        "settings.surfaceMode": ["uk": "Режим форми", "en": "Surface Mode"],
        "settings.surfaceMode.auto": ["uk": "Авто (Чілка / Dynamic Island капсула)", "en": "Auto (Notch / Dynamic Island Capsule)"],
        "settings.surfaceMode.notch": ["uk": "Завжди прив'язана чілка", "en": "Always Notch"],
        "settings.surfaceMode.capsule": ["uk": "Завжди капсула Dynamic Island", "en": "Always Dynamic Island Capsule"],
        "settings.displayTarget": ["uk": "Екран відображення", "en": "Target Display"],
        "settings.displayTarget.builtIn": ["uk": "Вбудований або головний", "en": "Built-in or Main"],
        "settings.displayTarget.active": ["uk": "Активний екран (за курсором)", "en": "Active Screen (Cursor)"],
        "settings.theme": ["uk": "Тема оформлення", "en": "Visual Theme"],
        "settings.theme.obsidian": ["uk": "Obsidian (як DynamicNotch)", "en": "Obsidian (DynamicNotch style)"],
        "settings.theme.glass": ["uk": "Матове скло", "en": "Frosted Glass"],
        "settings.theme.neon": ["uk": "Неон", "en": "Neon"],
        "settings.theme.midnight": ["uk": "Північ", "en": "Midnight"],
        "settings.compactWidth": ["uk": "Ширина компактної капсули", "en": "Compact Capsule Width"],
        "settings.expandedWidth": ["uk": "Ширина розгорнутої панелі", "en": "Expanded Panel Width"],
        "settings.capsuleCornerRadius": ["uk": "Радіус кутів капсули", "en": "Capsule Corner Radius"],
        "settings.capsuleTopOffset": ["uk": "Відступ капсули зверху", "en": "Capsule Top Offset"],
        "settings.hoverToExpand": ["uk": "Розгортати при наведенні", "en": "Expand on Hover"],
        "settings.showOutline": ["uk": "Тонка рамка навколо капсули", "en": "Subtle Capsule Border"],
        "settings.showLockScreen": ["uk": "Показувати медіа на екрані блокування", "en": "Show Media on Lock Screen"],

        "settings.haloEnabled": ["uk": "Увімкнути підсвітку-ореол (Halo)", "en": "Enable Halo Glow"],
        "settings.haloAdaptive": ["uk": "Адаптувати яскравість під фон (ScreenCaptureKit)", "en": "Backdrop-Adaptive Halo (ScreenCaptureKit)"],
        "settings.haloIntensity": ["uk": "Інтенсивність сяйва", "en": "Glow Intensity"],
        "settings.chargingGlow": ["uk": "Пульсуюче сяйво при зарядці", "en": "Charging Pulse Glow"],
        "settings.hudVolumeBrightness": ["uk": "Замінити системний HUD гучності/яскравості", "en": "Replace System Volume/Brightness HUD"],
        "settings.alertsBattery": ["uk": "Алерт низького заряду (%)", "en": "Low Battery Alert (%)"],
        "settings.alertsRAM": ["uk": "Алерт RAM (%)", "en": "Memory Alert (%)"],
        "settings.alertsCPU": ["uk": "Алерт CPU (%)", "en": "CPU Alert (%)"],
        "settings.alertsTemp": ["uk": "Алерт температури (°C)", "en": "Temperature Alert (°C)"],
        "settings.lyricsEnabled": ["uk": "Завантажувати тексти пісень (LRCLIB)", "en": "Fetch Song Lyrics (LRCLIB)"],
        "settings.clipboardEnabled": ["uk": "Зберігати історію буфера (лише в RAM)", "en": "Enable RAM-Only Clipboard History"],
        "settings.keyboardAuto": ["uk": "Авторежим Windows-клавіатури для зовнішніх пристроїв", "en": "Auto Windows Keyboard Mode for External Keyboards"],
        "settings.permAccessibility": ["uk": "Accessibility (перехоплення клавіш HUD)", "en": "Accessibility (HUD Key Interception)"],
        "settings.permScreenCapture": ["uk": "Screen Recording (адаптивний HaloBackdrop)", "en": "Screen Recording (Adaptive HaloBackdrop)"],
        "settings.permCalendar": ["uk": "Календар (найближчі події)", "en": "Calendar (Upcoming Events)"],
        "settings.granted": ["uk": "Надано", "en": "Granted"],
        "settings.notGranted": ["uk": "Не надано", "en": "Not Granted"],
        "settings.request": ["uk": "Надати…", "en": "Grant…"],
        "settings.privacyNote": ["uk": "Без FaceID, без телеметрії, без хмарної синхронізації. Запити в мережу йдуть лише до LRCLIB, якщо ввімкнено тексти пісень.", "en": "No FaceID, no telemetry, no cloud sync. Network requests only reach LRCLIB when lyrics fetching is enabled."]
    ]
}
