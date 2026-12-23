# Security Policy

## Reporting a Vulnerability or Bypass

If you discover a security vulnerability, privacy leak, permission regression, crash on malformed SMS/URL input, or a high-impact scam detection bypass, please report it privately by email instead of opening a public issue:

- **Contact:** `infotech.dale03@gmail.com`

Please include:

- Salag version (from Settings or `pubspec.yaml`)
- Android version and device model
- Clear reproduction steps or a minimal proof of concept
- For scam detection bypasses, an **anonymized** sample text (redact all real names, mobile numbers, OTPs, and account numbers)

For routine new Philippine scam messages that do not involve an application security bug, use the public [Report a New PH Scam Pattern](.github/ISSUE_TEMPLATE/scam_pattern.md) issue template.

## Privacy Architecture

Salag is designed so message and video-call inspection cannot transmit content off your device:

- **No `INTERNET` permission:** `android/app/src/release/AndroidManifest.xml` explicitly removes `android.permission.INTERNET` via `tools:node="remove"` during Android manifest merging.
- **No cloud backup of local history:** `android:allowBackup="false"` is set on `<application>` in `android/app/src/main/AndroidManifest.xml`.
- **Scoped Warning Card sharing:** Generated Warning Card PNGs exclude raw message text, sender numbers, and contact names, and are shared only through Android `FileProvider` with temporary read grants.
- **Explicit external browser handoff:** Features such as **Check on VirusTotal** or opening an official directory link invoke `Intent.ACTION_VIEW` for an `https://` URL so your device's browser handles the connection only when you explicitly tap the button.

## Independently Auditing the Release APK

Anyone can verify that a compiled Salag release APK contains zero `INTERNET` permission using Android SDK `aapt2`:

```bash
aapt2 dump permissions app-arm64-v8a-release.apk
```

Automated check (exits non-zero if `android.permission.INTERNET` is present):

```bash
if aapt2 dump permissions app-arm64-v8a-release.apk | grep -Fq "android.permission.INTERNET"; then
  echo "FAIL: android.permission.INTERNET found in release APK"
  exit 1
else
  echo "PASS: Zero INTERNET permission verified"
fi
```

The same check runs automatically on every push and pull request in `.github/workflows/ci.yml`.

## Scope & Honest Disclaimer

Salag is an **on-device second opinion**, not a 100% guarantee of safety or legitimacy.

- Novel phishing domains, hijacked legitimate accounts, social-engineering chats without known keywords, or subtle deepfake calls can score **Low Risk** or **Natural** (false negatives).
- Legitimate messages containing shortened links or urgent wording, or low-light/compressed video frames, can occasionally trigger warnings (false positives).
- Never rely solely on an automated score before sending money, sharing an OTP/MPIN, or entering credentials. Always verify directly inside the official bank, e-wallet, courier, or government app, or call a trusted number you already know.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
