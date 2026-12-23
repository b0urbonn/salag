# Contributing to Salag

Contributions from Philippine developers, researchers, and everyday users are welcome—especially updated local scam patterns, verified official domains, false-positive fixes, and Taglish clarity improvements.

## Non-Negotiable Project Rules

Before opening a pull request, keep these invariants intact:

1. **Zero `INTERNET` permission.** Never add `android.permission.INTERNET`, analytics libraries, crash reporters, ad SDKs, remote config fetchers, or cloud backends. Keep `tools:node="remove"` on `android.permission.INTERNET` in `android/app/src/release/AndroidManifest.xml`.
2. **Zero real personal data in commits or issues.** Never include real phone numbers, OTPs, account numbers, names, or unredacted personal SMS screenshots in test fixtures, examples, or issue descriptions. Always anonymize samples first.
3. **Honest second-opinion framing.** Copy and UI states must never claim a message or video call is "100% safe" or "guaranteed legitimate."
4. **Upgrade-safe package ID.** Keep `applicationId` (`ph.pixel6.hinto_muna`) and Kotlin package (`ph.pixel6.hinto_muna`) unchanged so existing Android installs upgrade cleanly without uninstall conflicts.

## Reporting a New PH Scam Pattern (No Code Needed)

If you encountered a new SMS or chat scam in the Philippines and do not want to edit code, open an issue using the [Report a New PH Scam Pattern](.github/ISSUE_TEMPLATE/scam_pattern.md) template with an anonymized text sample and defanged link (for example, `gcash-verify[.]xyz`).

## Updating Scam Patterns & Official Domains

Salag's detection rules live in `assets/rules/scam_rules_ph.json` and are evaluated in two places:

- **In-app Dart engine:** `lib/core/rules/scam_analyzer.dart`, `lib/core/rules/url_inspector.dart`, and `lib/core/rules/link_xray.dart`
- **Background Android SMS evaluator:** `android/app/src/main/kotlin/ph/pixel6/hinto_muna/OfflineScamEvaluator.kt`

### Schema of `assets/rules/scam_rules_ph.json`

The bundled JSON ruleset contains six top-level sections:

- `version`: Ruleset version string (for example, `"1.0.0"`).
- `official_domains`: Registrable domains owned by verified Philippine banks, e-wallets, couriers, telcos, e-commerce platforms, and government agencies (for example, `"gcash.com"`, `"bdo.com.ph"`, `"phlpost.gov.ph"`).
- `brand_domains`: Structured brand entries mapping aliases and domain tokens to official domains:
  ```json
  "gotyme": {
    "display_name": "GoTyme",
    "official_domains": ["gotyme.com.ph"],
    "aliases": ["gotyme", "go tyme", "gotyme bank"],
    "domain_tokens": ["gotyme"],
    "category": "bank",
    "has_app": true
  }
  ```
- `shorteners`: Known URL shortener domains (`"bit.ly"`, `"tinyurl.com"`, etc.).
- `offplatform_redirect_hosts`: Chat redirect hosts frequently used in task/job scams (`"t.me"`, `"wa.me"`, `"invite.viber.com"`, etc.).
- `suspicious_tlds`: High-abuse TLDs flagged when paired with non-official links (`".xyz"`, `".top"`, `".click"`, etc.).
- `rules`: Weighted rule definitions rendered in the Result screen and Warning Card:
  ```json
  {
    "id": "parcel_fee_link",
    "weight": 30,
    "icon_name": "package",
    "title": "Pekeng Parcel o Delivery Fee Link",
    "explanation": "Madalas magpanggap ang scammers na courier (PHLPost, J&T, LBC)...",
    "safe_card_label": "May babala tungkol sa parcel at link o bayad"
  }
  ```

### Checklist for Rule or Domain Changes

1. **Update `assets/rules/scam_rules_ph.json`.**
   - Verify official domains against the institution's official website or BSP/SEC/DICT listing before adding them to `official_domains` or `brand_domains`.
   - If you add a new rule object, ensure `assets/icons/<icon_name>.svg` exists (verified automatically by unit tests).
2. **Sync the Dart engine (`lib/core/rules/`).**
   - Update heuristics in `scam_analyzer.dart`, `url_inspector.dart`, or `link_xray.dart` when adding a new pattern class or rule ID.
3. **Sync the native Kotlin evaluator (`android/app/src/main/kotlin/ph/pixel6/hinto_muna/OfflineScamEvaluator.kt`).**
   - Keep `officialDomains`, `shorteners`, `suspiciousTlds`, `brandKeywords`, and regex rules aligned with the Dart engine so background SMS alerts match in-app scan results.
4. **Add unit tests in `test/rules_engine_test.dart`.**
   - Add at least one anonymized **true-positive** scam sample proving the new pattern triggers the expected rule IDs and risk level.
   - Add at least one **false-positive guard** (for example, a legitimate bank OTP notice or real delivery confirmation without phishing cues) proving normal texts are not over-flagged.

## Development Workflow

Run static analysis and the full test suite before opening a pull request:

```bash
flutter pub get
flutter analyze
flutter test
```

If your changes touch `android/`, `pubspec.yaml`, or native Kotlin code, also build the split release APKs and confirm `android.permission.INTERNET` is absent:

```bash
flutter build apk --release --split-per-abi
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

## Pull Request Guidelines

- Keep pull requests scoped to one logical change (for example, a new scam pattern family, a UI bug fix, or an Android SMS fix).
- Describe what changed, why it is needed, and how you tested it.
- For rule changes, include the before/after score and triggered flags for your test samples.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
