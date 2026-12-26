# Contributing to Guardia

Contributions from Philippine and global developers, security researchers, and everyday users are welcome — especially updated scam patterns, verified official domains, false-positive fixes, and Taglish clarity improvements.

## Non-Negotiable Project Rules

Before opening a pull request, keep these invariants intact:

1. **Offline-first core & strict permission allowlist.** Core text scanning, Link X-Ray, Default SMS Shield, Offline CallBlock (`ROLE_CALL_SCREENING`), and Video Call Deepfake Guard must stay 100% offline. Never add analytics libraries, crash reporters, ad SDKs, remote config fetchers, Guardia backend servers, or unauthorized permissions (especially `READ_CALL_LOG`, location, camera, microphone, or `AccessibilityService`). `android.permission.INTERNET` is restricted strictly to optional user-initiated Hugging Face `.litertlm` downloads and opt-in BYOK Cloud Gemini (`x-goog-api-key` header only, explicit consent gate).
2. **Backup & D2D hygiene.** Keep `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` intact so local history, CallBlock rules, and optional API keys cannot leak into cloud backups or Android 12+ device transfers.
3. **Zero real personal data in commits or issues.** Never include real phone numbers, OTPs, account numbers, names, API keys, or unredacted personal SMS screenshots in test fixtures, examples, or issue descriptions. Always anonymize samples first.
4. **Honest second-opinion framing & AI accountability.** Copy and UI states must never claim a message, call, or video is "100% safe" or "guaranteed legitimate", and every AI reply must retain its provenance badge and in-app **Flag / Report** control.
5. **Upgrade-safe package ID.** Keep `applicationId` (`ph.pixel6.hinto_muna`) and Kotlin package (`ph.pixel6.hinto_muna`) unchanged so existing Salag/Guardia installs upgrade seamlessly without uninstall conflicts.

## Reporting a New Scam Pattern (No Code Needed)

If you encountered a new SMS, chat, or link scam and do not want to edit code, open an issue using the [Report a New PH Scam Pattern](.github/ISSUE_TEMPLATE/scam_pattern.md) template with an anonymized text sample and defanged link (for example, `gcash-verify[.]xyz`).

## Updating Scam Patterns & Official Domains (Rules v2.1.0)

Guardia's bundled detection rules live in `assets/rules/scam_rules_ph.json` (**Rules v2.1.0**) and are evaluated in two places:

- **In-app Dart engine:** `lib/core/rules/scam_analyzer.dart`, `lib/core/rules/url_inspector.dart`, and `lib/core/rules/link_xray.dart`
- **Background Android SMS evaluator:** `android/app/src/main/kotlin/ph/pixel6/hinto_muna/OfflineScamEvaluator.kt`

### Schema of `assets/rules/scam_rules_ph.json`

Alongside `version` (`"2.1.0"`), the bundled JSON ruleset contains **seven** data sections:

1. `official_domains` (**110** entries): Verified registrable domains owned by Philippine banks, e-wallets, couriers, telcos, utilities, government agencies, and global services (for example, `"gcash.com"`, `"bdo.com.ph"`, `"phlpost.gov.ph"`).
2. `brand_domains` (**75** entries): Structured brand mappings linking aliases and domain tokens to verified official domains:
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
3. `shorteners` (**32** entries): Known URL shortener domains (`"bit.ly"`, `"tinyurl.com"`, etc.).
4. `offplatform_redirect_hosts` (**10** entries): Chat redirect hosts frequently abused in task/job scams (`"t.me"`, `"wa.me"`, `"invite.viber.com"`, etc.).
5. `abused_free_hosts` (**18** entries): Free static hosting, tunnel, and form domains frequently abused to host phishing pages (`"ngrok.io"`, `"trycloudflare.com"`, `"workers.dev"`, `"pages.dev"`, `"firebaseapp.com"`, etc.).
6. `suspicious_tlds` (**38** entries): High-abuse TLDs flagged when paired with non-official links (`".xyz"`, `".top"`, `".click"`, etc.).
7. `rules` (**24** weighted rules covering PH & global threat patterns): Rule definitions rendered in Scam Check, Result, and Zero-PII Warning Cards:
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
   - Keep `officialDomains`, `shorteners`, `abusedFreeHosts`, `suspiciousTlds`, `brandKeywords`, and regex rules aligned with the Dart engine so background SMS alerts match in-app scan results.
4. **Add unit tests in `test/rules_engine_test.dart`.**
   - Add at least one anonymized **true-positive** scam sample proving the new pattern triggers the expected rule IDs and risk level.
   - Add at least one **false-positive guard** (for example, a legitimate bank OTP notice or real delivery confirmation without phishing cues) proving normal texts are not over-flagged.

## Development Workflow

Run static analysis and the full test suite before opening a pull request:

```bash
flutter pub get
flutter analyze
flutter test
(cd android && ./gradlew testPlayDebugUnitTest testDirectDebugUnitTest --no-daemon)
python3 scripts/build_web_guard_lists.py --verify
```

If your changes touch `android/`, `pubspec.yaml`, or native Kotlin code, also build the Play-flavor split release APKs and verify the permission allowlist (see [SECURITY.md](SECURITY.md) for the full allowlist script):

```bash
flutter build apk --release --flavor play --split-per-abi
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk
```

Confirm zero unauthorized permissions (such as `READ_CALL_LOG`, location, camera, microphone, or ad IDs) were introduced.

## Pull Request Guidelines

- Keep pull requests scoped to one logical change (for example, a new scam pattern family, an AI UX fix, or an Android SMS/CallBlock improvement).
- Describe what changed, why it is needed, and how you tested it.
- For rule changes, include the before/after score and triggered flags for your anonymized test samples.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
