<p align="center">
  <img src="docs/screenshots/01-compact-capsule.png" alt="SoftNotch — Компактний Dynamic Island для macOS" width="760" />
</p>

<h1 align="center">SoftNotch</h1>

<p align="center">
  <strong>Нативний Dynamic Island і розумна «чілка» для macOS з адаптивним сяйвом, Live Activities та українським інтерфейсом.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Apple_Silicon-arm64-000000?style=for-the-badge&logo=apple&logoColor=white" alt="Apple Silicon" />
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-5%2F6-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/License-MIT-3ddc97?style=for-the-badge" alt="MIT License" />
  <a href="README.en.md"><img src="https://img.shields.io/badge/Language-English-1f2937?style=for-the-badge" alt="English" /></a>
</p>

---

**SoftNotch** поєднує елегантний компактний дизайн у стилі **Dynamic Island** (з автоматичним переходом між апаратною «чілкою» MacBook та плаваючою капсулою на зовнішніх моніторах) і легковісний AppKit-оверлей з адаптивним неоновим сяйвом, системними алертами та контролем батареї — **без FaceID**, без телеметрії та без зайвого перевантаження.

---

## ✨ Основні можливості

- **Компактна «чілка» та Dynamic Island капсула:** автоматично визначає наявність фізичної чілки (`safeAreaInsets.top > 0`) і переходить у плаваючу капсулу на моніторах без неї (або у вибраний вручну режим).
- **Повна кастомізація:** 4 теми оформлення (*Obsidian*, *Glass*, *Neon*, *Midnight*), налаштування ширини, радіусу кутів, верхнього відступу, контурної рамки та розгортання при наведенні.
- **Батарея та час роботи:** відображення точного відсотка заряду та прогнозованого часу роботи від батареї або часу до повного заряджання.
- **Сяйво та апаратний HUD:**
  - **Пульсуюче сяйво зарядки** при підключенні живлення.
  - **Алерти по периметру** для батареї, температури (прямий `AppleSMC` без `root`), RAM та CPU з налаштуванням порогів.
  - **Адаптивний HaloBackdrop** через `ScreenCaptureKit` — підлаштовує яскравість ореолу під шпалери за чілкою виключно в оперативній пам'яті.
  - Заміна системного HUD **гучності та яскравості** з плавним кольоровим підсвічуванням.
- **Live Activities і розгорнута панель:**
  - **Медіа (`Now Playing`):** обкладинка треку, адаптивний еквалайзер, керування відтворенням та опційні тексти пісень через `LRCLIB`.
  - **Таймер, Календар (`EventKit`) та Завантаження:** активні події за пріоритетом у компактному й розгорнутому режимах.
  - **Файлова полиця + AirDrop:** перетягніть файли просто на капсулу, щоб зберегти або надіслати через AirDrop.
  - **Швидкі нотатки та буфер обміну (лише в RAM):** opt-in історія буфера до 30 елементів, що очищується при вимкненні.
  - **Системні сповіщення:** Wi-Fi, Bluetooth, VPN та підключення зовнішніх накопичувачів.
- **Двомовний інтерфейс (`UK / EN`):** миттєве перемикання між українською та англійською без перезапуску.

---

## 📸 Галерея інтерфейсу

| Сценарій | Прев'ю |
|---|---|
| **Пульсація при зарядці** | <img src="docs/screenshots/02-charging-pulse.png" alt="Анімація зарядки" width="560" /> |
| **HUD яскравості та гучності** | <img src="docs/screenshots/03-hud-levels.png" alt="HUD яскравості та гучності" width="560" /> |
| **Системні алерти (Батарея, Температура, RAM, CPU)** | <img src="docs/screenshots/04-system-alerts.png" alt="Системні алерти" width="560" /> |
| **Розгорнута панель: Медіа** | <img src="docs/screenshots/06-expanded-media-uk.png" alt="Медіаплеєр" width="560" /> |
| **Розгорнута панель: Батарея, Таймер, Календар** | <img src="docs/screenshots/05-expanded-battery-uk.png" alt="Батарея та події" width="560" /> |

---

## 🧱 Архітектура

Проєкт побудований як модульний Swift Package (`SoftNotchCore` + `SoftNotch` + `SoftNotchTests`):

```mermaid
flowchart LR
    UI["SwiftUI + AppKit NSPanel<br/>(NotchRootView / OverlayPanelWindow)"]
    Engine["NotchEngine<br/>(Черга станів, пріоритети Live Activities)"]
    DI["AppContainer (DI)<br/>(Протоколи + Inactive* заглушки)"]
    Services["Системні сервіси<br/>(MediaRemote, SMCReader, HaloBackdrop,<br/>HardwareHUD, IOKit Battery, EventKit)"]

    Services --> DI --> Engine --> UI
```

- **`SoftNotchCore`** — бізнес-логіка, `NotchEngine`, геометрія чілки/капсули, `SMCReader`, `HaloBackdropSampler`, `AppContainer` і локалізація (`L10n`).
- **`SoftNotch`** — легковісне вікно `NSPanel`, обробка жестів (наведення, клік, свайпи, Drag & Drop), Glow-шейдери та вікно налаштувань.
- **`SoftNotchTests`** — модульні `XCTest`-тести двигуна, геометрії, DI, алертів, згладжування ореолу та локалізації.

---

## 🔒 Безпека та приватність

- **Без FaceID:** пароль macOS ніколи не запитується, не зберігається в Keychain і не вводиться через емуляцію клавіш.
- **Офлайн за замовчуванням:** нуль телеметрії, аналітики чи фонової перевірки оновлень. Єдиний зовнішній запит — `lrclib.net`, і лише якщо ви самі ввімкнете пошук текстів пісень.
- **Пам'ять без диска:** семпли `HaloBackdropSampler` (`256×24`) та opt-in історія буфера обміну живуть виключно в оперативній пам'яті.
- **Верифіковані релізи:** CI-аудит витоку локальних шляхів і токенів (`scripts/audit_release.py`), контрольні суми `SHA256SUMS.txt`, підтримка `minisign` та GitHub Build Provenance (`actions/attest-build-provenance`).

Детальніше у [PRIVACY.md](PRIVACY.md) та [SECURITY.md](SECURITY.md).

---

## 🛠️ Встановлення та збірка з коду

Вимоги: **Apple Silicon (arm64)**, **macOS 14+**, **Xcode / Command Line Tools**.

```bash
git clone https://github.com/galkasv/SoftNotch.git
cd SoftNotch

# Запуск тестів та перевірка приватності
swift test
python3 scripts/audit_release.py

# (Опціонально) створити локальний сертифікат, щоб дозвіл Accessibility не злітав при перезбірках
./scripts/setup-signing.sh

# Збірка Build/SoftNotch.app
./scripts/build.sh
open Build/SoftNotch.app

# Пакування DMG / ZIP та SHA256SUMS.txt у Dist/
./scripts/package.sh
```

---

## 🙏 Походження проєкту та подяки

Проєкт **SoftNotch** створено за допомогою **Antigravity (Google DeepMind)** на основі технічного аналізу та найкращих архітектурних ідей таких open-source додатків:

- **[DynamicNotch](https://github.com/jackson-storm/DynamicNotch)** — ідея архітектури `NotchEngine` (черга станів і пріоритети Live Activities), DI-контейнер `AppContainer` із тест-заглушками, компактний вигляд (`Compact`) та плавна геометрія переходу між чілкою і плаваючою капсулою Dynamic Island.
- **[NotchDeck](https://github.com/systemAdmin-ai/NotchDeck)** — прагматична легковісність AppKit-оверлею, прямий `AppleSMC` читач температури без `root`, концепція `HaloBackdrop` через `ScreenCaptureKit`, анімації зарядки/алертів і пайплайн підписаних релізів (`SHA256SUMS.txt`, `minisign`, GitHub Attestation).
- **[mediaremote-adapter](https://github.com/ungive/mediaremote-adapter)** *(BSD-3-Clause)* — системна інтеграція з `MediaRemote` для відображення й керування поточним відтворенням медіа.

---

## 📄 Ліцензії

Код **SoftNotch** поширюється під ліцензією [MIT](LICENSE).
Сторонні компоненти (`mediaremote-adapter`, BSD-3-Clause) зазначені у [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
