# Hinto Muna — Scam Text Checker PH

**Hinto muna. Bago mag-click, bago magbayad.**

Offline, zero-permission Android app built in Flutter for Filipino families to check suspicious SMS and chat messages in plain Taglish — free, no ads, no account, and zero data leaving the phone.

## Core Architecture

- **100% Offline Rules Engine** (`assets/rules/scam_rules_ph.json` + `lib/core/rules/`):
  - Versioned bundled JSON rules updated via Play Store releases.
  - Covers OTP/PIN/password requests (with legitimate bank/GCash OTP alert safeguard), fake/lookalike PH domains against a 40-domain official PH allowlist, prize/ayuda bait, parcel fee + link, "bagong number ko 'to" + money requests, urgency/suspension threats, shortened links in financial context, like-and-earn Telegram job scams, investment doubling, financial-link context, and user-confirmed sender impersonation.
  - Honest second-opinion framing: never claims "100% safe/legit".
- **Zero-Permission Native Android Bridge** (`android/app/src/main/kotlin/ph/pixel6/hinto_muna/MainActivity.kt`):
  - Cold-start and warm-start `ACTION_SEND` (`text/plain`) share-sheet intake from Messages, Messenger, Viber, and WhatsApp.
  - Local 1080×1350 PNG Warning Card rendering (`lib/core/card/warning_card_renderer.dart`) with strict zero-PII `WarningCardPayload` isolation shared via scoped `FileProvider`.
  - Release manifest enforces `tools:node="remove"` on `android.permission.INTERNET` — zero permissions required.
- **3 Senior-Friendly Screens** (`lib/screens/`):
  1. **Check:** Shield empty state, large paste box, clipboard paste, sender-impersonation toggle, `Aa+` Big-Text toggle, and 1-tap PH scam sample chips (`Fake GCash`, `Parcel`, `Prize`).
  2. **Result:** Color-coded Risk Banner, 10-segment risk meter, live sender-impersonation toggle, staggered Taglish red flag explanations, numbered `"Ano ang dapat gawin"` steps, and zero-PII Warning Card preview + Family GC share button.
  3. **History / Matuto:** Local deletable history with confirmation modals, 6 interactive PH scam guides, 4 golden rules, official offline PH hotlines (CICC 1326, PNP-ACG, NBI, NTC, GCash 2882, Maya), Big-Text Mode setting, and offline privacy statement.

## Development & Verification

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Verify zero permissions on the compiled release APK:
```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-release.apk
```

## Launch Documentation

- [Play Store Listing & Data Safety Pack](docs/PLAY_STORE_LISTING.md)
- [POCO Physical Device QA Checklist](docs/POCO_TEST_CHECKLIST.md)

---

Built by **Raphael Dale Ogbac** (Pixel6) · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
