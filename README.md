<div align="center">

<img src="assets/images/folia_logo.png" alt="FOLIA Logo" width="110" />

# FOLIA

**Split bills. Track spending. Settle up.** — a receipt scanner, budget tracker, and bill-splitting app made especially for students.

[![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-%230175C2.svg?style=for-the-badge&logo=Dart&logoColor=white)](https://dart.dev/)
[![SQLite](https://img.shields.io/badge/SQLite-%2307405e.svg?style=for-the-badge&logo=sqlite&logoColor=white)](https://www.sqlite.org/)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-lightgrey.svg)](#installation)

</div>

---

## About

Splitting a canteen bill, a hostel dinner, or a weekend trip between friends usually ends with everyone guessing who owes whom — and the person who paid doing the maths in their head. **FOLIA** removes the guesswork:

1. Scan a paper receipt with your camera (or type it in manually) — FOLIA reads the merchant, date, items, and total on-device.
2. Track where your money goes with a category breakdown and monthly budgets for things like food, travel, and going out.
3. Split any bill item-by-item between friends — who had what, in what quantity — and see exactly who owes how much.
4. Share a clean, branded summary (image or PDF) so nobody has to take your word for the maths.

Everything is stored **locally on your device** in SQLite — no accounts, no server, no uploads. Your spending stays private.

---

## Features

### Receipt capture
- **Camera scanner** with a guided frame, flash toggle, and gallery import — OCR runs **on-device** (Google ML Kit, English), parsing merchant, date, line items, quantities, and totals automatically.
- **Manual entry** for receipts you don't have anymore: big total field, date/category pickers, and line items that **auto-sum** into the bill total as you type prices.
- **Review before saving** — every OCR result is editable (items, quantities, prices, category) before it lands in your history.

### Dashboard & budgets
- Spending donut by category (Groceries, Food & Dining, Travel, Shopping, and more) with a tappable legend showing amounts and percentages, plus a “top spend” centre.
- **Time filter** (dropdown): Today · This Month · Last Month · All Time.
- **Monthly budgets per category** that always calculate against the *current* month, showing spent/limit, % used, and how much is left (or over). Add, edit, or delete budgets — delete has Undo.
- Receipt list with **swipe-to-delete + Undo** (the receipt is only permanently deleted when the snackbar dismisses).

### Split bills — the student favourite
- **Ready to Split** queue: bills with line items waiting to be split; **Split Bills** tab: bills already split (swipe-free delete via the trash button or long-press, with Undo — the receipt returns to Ready to Split).
- **Who is splitting this?** — pick people, or tap **saved friends** suggestions (see below).
- **Item-by-item assignment**: tap a friend's chip to charge them for an item, **Everyone/Clear** quick actions, and per-person **quantity steppers** for shared items (e.g. 2 of the 3 dosas were yours). Unassigned items split equally by default — the UI tells you so.
- **Live per-person totals** in the footer while you split, so you see the damage before saving.
- Re-editing a saved split **preload​s previous assignments**; leaving with unsaved changes asks before discarding.
- **Saved friends**: everyone you split with is saved automatically and offered as one-tap suggestions next time (tap to add, long-press to remove) — no more retyping names for every bill.

### Friends & balances
- **Who owes you**, grouped by friend with a per-bill breakdown.
- Settle a **single bill** (✓ button, with Undo) or **all bills** for a friend (with confirmation).
- **Split History** with one-tap sharing (see below).

### Sharing a split bill
- Short bills share as a **branded PNG image** (dark card, FOLIA header, date, per-person sections with consumed quantities and amounts, bill total) — perfect for WhatsApp.
- **Long bills automatically become a multi-page PDF** (same design, running headers, page numbers, tiny file size) when they exceed **20 item rows** or **3 people (including you)** — no more unreadable giant images.
- Quantities are shown per person: `2× Milk` when someone consumed a whole number, `Milk (0.5 shared)` for shared remainders.

---

## Video


https://github.com/user-attachments/assets/45cae8f6-e3a3-40d7-8182-9dad9c42c118



---

## Tech stack

| Layer | Technology |
|---|---|
| Framework | Flutter (Dart SDK `^3.10.4`) |
| State management | Riverpod (`flutter_riverpod`) |
| Local database | SQLite via `sqflite` (`Folia.db`) |
| Receipt OCR | Google ML Kit (`google_mlkit_text_recognition`, on-device) |
| Camera / gallery | `camera`, `image_picker` |
| Charts | `fl_chart` |
| Sharing | `share_plus` (PNG + PDF), `path_provider` |
| PDF generation | `pdf` (dart_pdf) with bundled Noto Sans fonts (₹ glyph support) |
| Formatting | `intl` (₹ currency, dates) |
| UX polish | `lottie` animations, `uuid` |

Design system: dark ink background (`#121212`), glassmorphic surfaces, pastel category palette, cyan `#E0F7FA` → pink `#F8BBD0` brand gradient, shared widgets under `lib/core/`.

---

## Folder structure

```
├── lib/
│   ├── main.dart                   # App entry, theme, DB init
│   ├── splash_screen.dart          # Branded splash (tap to skip)
│   ├── core/
│   │   ├── database/
│   │   │   └── database_helper.dart        # SQLite schema + all queries/CRUD
│   │   ├── theme/
│   │   │   └── category_style.dart     # category icons/colours
│   │   └── widgets/
│   │       ├── glass_container.dart    # Glass surface used app-wide
│   │       ├── glass_text_field.dart
│   │       ├── gradient_button.dart        # Brand gradient CTA
│   │       └── processing_overlay.dart     # Lottie loading overlay
│   └── features/
│       ├── dashboard/ # Home:overview donut, budgets, recent receipts
│       │   ├── presentation/       #   home_screen, main_layout, widgets/
│       │   └── providers/          #   receipt_provider (dashboard state/filters)
│       ├── scanner/                # Receipt capture & entry
│       │   ├── presentation/       #   camera, manual entry, receipt preview
│       │   │   └── widgets/        #   category_picker, line_item_editor
│       │   ├── services/           #   receipt_scanner_service (ML Kit)
│       │   └── utils/        # receipt_parser (OCR text → structured bill)
│       └── splits/                 # Split bills, balances, sharing
│           └── presentation/       #   splits_screen (tabs + people sheet),
│                                   #   split_detail (per-item splitting),
│                                   #   balances (who owes you, history),
│                                   #   receipt_share (share model + PDF builder)
├── test/             # Unit tests (share model, PDF, totals, palette)
├── pubspec.yaml
└── analysis_options.yaml
```

The app follows a feature-first layout: each feature owns its `presentation/` (UI) and `providers/` or `services/`/`utils/` (logic), while shared database, theme, and widget code lives under `lib/core/`.

---

## Installation

### Option 1 — Download from GitHub Releases (Android, easiest)

1. Open the [latest release](https://github.com/Ajallen14/WalletPulse/releases/latest) page.
2. Under **Assets**, download the APK from the latest release (e.g. `app-release.apk`).
3. On your phone, allow installs from your browser/files app if prompted (**Settings → Apps → Special access → Install unknown apps**).
4. Tap the downloaded APK and install **FOLIA**.
5. Open the app — no account or setup needed. Grant camera access when you first scan a receipt.

> To publish a new downloadable build: run `flutter build apk --release`, then attach `build/app/outputs/flutter-apk/app-release.apk` to a new GitHub Release.

### Option 2 — Build from source

**Prerequisites**

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.10.4`)
- Android SDK (Android Studio) and/or Xcode (for iOS, macOS only)
- A physical Android/iOS device is recommended — the scanner needs a real camera (emulators work for everything except live scanning)

**Steps**

```bash
# 1. Clone the repository
git clone https://github.com/Ajallen14/Folia.git
cd Folia

# 2. Install dependencies
flutter pub get

# 3. (Optional) verify your setup
flutter doctor

# 4. Run on a connected device or emulator
flutter devices          # confirm your device is listed
flutter run
```

No API keys or `.env` files are needed — OCR runs on-device with ML Kit.

### Building release binaries

```bash
# Android APK (release)
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk

# Android App Bundle (for Play Store upload)
flutter build appbundle --release

# iOS (requires macOS + Xcode)
flutter build ios --release
```

Release builds require your own signing keystore for distribution outside of personal installs — see the [Flutter signing guide](https://docs.flutter.dev/deployment/android#signing-the-app).

---

## How to use

1. **Add a bill** — tap the scanner button (bottom centre), then either **photo** (right) to scan a receipt or **edit** (left) for manual entry. Use the gallery icon if the receipt is already a photo.
2. **Check the details** — fix merchant, date, category, items, or total if OCR misread anything, then save.
3. **Watch your money** — the dashboard's dropdown switches between Today / This Month / Last Month / All Time. Set category budgets from **Monthly Budgets → +**.
4. **Split with friends** — open **Splits**, pick a bill under *Ready to Split*, tap saved-friend suggestions (or type names — they're saved for next time), tap **Start Splitting**, assign items to people (Everyone/Clear shortcuts and quantity steppers included), then **Save Splits**.
5. **Settle & share** — open **Friends & Balances** (top-right people icon) to see who owes you, mark bills as paid, and share a bill summary from Split History (image for short bills, PDF automatically for long ones).

**Tips for good scans:** lay the receipt flat in good light, fill the frame, and keep it straight — prices in `##.00` format read most reliably.

---

## Data & privacy

- All data (receipts, items, budgets, splits, saved friends) lives in a local SQLite database (`Folia.db`) in the app's documents directory.
- **No accounts, no backend, no analytics, no ads.** Receipt OCR runs entirely on-device via ML Kit; photos are never uploaded.
- Removing the app deletes its local database.

---

## Permissions

- **Camera** — scanning receipts (requested at runtime, only when you open the scanner).
- **Photos/Media** — only when you explicitly pick an image from your gallery.
- The system share sheet is used to send bill summaries to WhatsApp, Messages, mail, etc.

---

## Contributing

Contributions are welcome:

1. Fork the repository and create a branch (`git checkout -b feature/my-change`).
2. Make your change, keeping the feature-first structure (`lib/features/...`, shared code in `lib/core/`).
3. Run `flutter analyze` and `flutter test` — both should pass.
4. Open a pull request describing what changed and why.

Please keep UI changes consistent with the existing design system (dark glass surfaces, pastel category palette, cyan→pink gradient for primary actions) and reuse `lib/core/widgets/` before adding new ones.

