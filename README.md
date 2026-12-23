# Hinto Muna

Open-source Android SMS client and Philippine scam text checker. Built in Flutter and Kotlin to inspect suspicious messages locally on-device with zero `INTERNET` permission, no accounts, no ads, and no telemetry.

## Features

- **Messages**: Full Android SMS inbox that works as your Default SMS App (`ROLE_SMS`) or side-by-side as an incoming SMS listener. Includes live local scam alerts, two-way texting, local contact name lookup, conversation search, unread and scam-alert filters, and message or thread deletion.
- **Check**: Paste suspicious text or forward it from the Android share sheet (`ACTION_SEND`) for a weighted breakdown of Philippine scam red flags in English or Taglish. Includes **Link X-Ray** to separate misleading subdomains from the actual registrable domain, copy non-clickable defanged domains, and optionally hand off a URL to VirusTotal in your external browser.
- **Emergency Rescue Kit**: Actionable checklists for four urgent scenarios (shared OTP/MPIN, clicked phishing link, sent money, or leaked ID/personal details), paired with Philippine agency hotlines (CICC 1326, PNP-ACG, NBI, NTC, GCash, Maya) and copyable incident report templates.
- **Learn**: Offline directory of verified Philippine banks, e-wallets, couriers, telcos, and government agencies, common scam breakdowns, four golden rules, and an interactive **Spotter** quiz ("Real or Scam?").
- **Warning Card**: Locally rendered `1080x1350` PNG warning card that strips raw message text, sender numbers, and contact names before sharing to family group chats via scoped `FileProvider`.

## Permissions & Privacy

Hinto Muna never requests `android.permission.INTERNET`. All message scanning, rule scoring, Link X-Ray dissection, and Warning Card rendering run locally on your phone.

| Permission | Required | Purpose |
| :--- | :--- | :--- |
| `android.permission.READ_SMS` | For Messages tab | Reads local SMS threads from Android Telephony to display conversations and score messages on-device. |
| `android.permission.RECEIVE_SMS` | For live alerts | Receives incoming `SMS_DELIVER` (Default SMS) and `SMS_RECEIVED` broadcasts to warn against high-risk texts locally. |
| `android.permission.SEND_SMS` | For sending replies | Sends outgoing SMS messages and replies from the Messages and New Message screens. |
| `android.permission.RECEIVE_MMS` | For Default SMS role | Required by Android `ROLE_SMS` to register as a Default SMS App for incoming MMS WAP push broadcasts. |
| `android.permission.POST_NOTIFICATIONS` | Android 13+ alerts | Displays incoming SMS notifications and scam warning banners. |
| `android.permission.READ_CONTACTS` | Optional | Resolves phone numbers to local contact names in conversations, notifications, and New Message autocomplete. All SMS features still work if denied. |

### Zero `INTERNET` Permission Guarantee

- `android/app/src/release/AndroidManifest.xml` explicitly removes `android.permission.INTERNET` using `tools:node="remove"` so transitive dependencies cannot introduce network access into release builds.
- `android:allowBackup="false"` prevents Android Auto Backup from uploading local preferences or scan history to cloud storage.
- External actions such as **Check on VirusTotal** or opening an official agency site hand off an `https://` URL to your device's browser via Android `ACTION_VIEW` only when you tap the button.

Verify any compiled release APK directly with Android SDK `aapt2`:

```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Confirm that `android.permission.INTERNET` does not appear in the output.

## Build & Test

### Prerequisites

- Flutter stable channel (Dart SDK `^3.11.0`)
- JDK 17 (Temurin or equivalent)
- Android SDK (`compileSdk 36`, `targetSdk 35`)

### Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

## Architecture

```text
hinto-muna/
├── assets/
│   ├── brand/                        # App icon and adaptive launcher vectors
│   ├── icons/                        # Local SVG icon set
│   └── rules/
│       └── scam_rules_ph.json        # Bundled PH scam rules, 40 official domains, shorteners, suspicious TLDs
├── lib/
│   ├── app.dart                      # App shell, 5-tab navigation, Share and sms: intent routing
│   ├── core/
│   │   ├── card/                     # Zero-PII PNG Warning Card renderer
│   │   ├── data/                     # PH official directory, scam guides, rescue checklists, Spotter quiz data
│   │   ├── l10n/                     # English and Taglish localization strings
│   │   ├── models/                   # Immutable analysis, rule, and settings models
│   │   ├── platform/                 # Android MethodChannel and EventChannel bridge
│   │   ├── rules/                    # Dart rule engine (scam_analyzer, url_inspector, link_xray, rule_config)
│   │   └── storage/                  # Local SharedPreferences history and settings persistence
│   ├── screens/                      # Check, Messages, New Message, SMS Thread, Result, History, Learn, Spotter, Emergency Rescue, Onboarding, Settings
│   ├── theme/                        # Design tokens and theme palettes
│   └── widgets/                      # Link X-Ray card, risk meter, Bantay mascot, shared UI components
├── android/app/src/
│   ├── main/
│   │   ├── AndroidManifest.xml       # SMS/MMS/notification/contacts permissions and ROLE_SMS declarations
│   │   └── kotlin/ph/pixel6/hinto_muna/
│   │       ├── MainActivity.kt       # Platform bridge, Telephony/Contacts queries, FileProvider sharing
│   │       ├── SmsReceiver.kt        # Incoming SMS_DELIVER / SMS_RECEIVED receiver and notifications
│   │       ├── OfflineScamEvaluator.kt # Native Kotlin mirror of PH scam rules for background SMS alerts
│   │       └── MmsAndHeadlessServices.kt # ROLE_SMS MMS receiver and quick-reply service
│   └── release/
│       └── AndroidManifest.xml       # Release manifest guard removing android.permission.INTERNET
└── test/
    ├── rules_engine_test.dart        # PH scam detection, allowlist, and false-positive guard tests
    ├── storage_and_card_test.dart    # Local persistence and Warning Card PII isolation tests
    ├── twists_test.dart              # Link X-Ray, Emergency Rescue, and Spotter tests
    └── widget_test.dart              # UI flow, Messages tab, and 200% font-scale tests
```

## Contributing & Security

- [Contributing Guide](CONTRIBUTING.md) — adding PH scam patterns, updating official domains, syncing the Kotlin evaluator, and running checks.
- [Security Policy](SECURITY.md) — reporting vulnerabilities or detection bypasses and auditing the release APK.
- [License](LICENSE) — released under the MIT License.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
