# Hinto Muna — Google Play Store Listing & Launch Pack (v1.0.0)

> Before locking the Play Store listing, do one final Play Store search for **"Hinto Muna"** to confirm name availability.

## 1. Store Listing Copy

- **App Name (max 30 chars):** `Hinto Muna: Scam Text Checker` *(29 chars)*
  - Alternate (33 chars — trim if Play enforces 30-char cap): `Hinto Muna: Scam Text Checker PH`
- **Short Description (max 80 chars):**
  `Paste a suspicious text. Check red flags offline. Free, no ads, no account.` *(75 chars)*
- **Category:** Tools (Secondary tags: Safety, Privacy, Philippines)
- **Content Rating:** Everyone / PEGI 3
- **Pricing:** Free (No ads, No in-app purchases)

### Full Description (Taglish + English)

**Hinto muna. Bago mag-click, bago magbayad.**

May dumating bang kahina-hinalang text o chat tungkol sa GCash, Maya, bangko, parcel fee, premyo, o "bagong number" ng kamag-anak? I-copy at i-paste — o i-Share direkta sa **Hinto Muna** — para malaman agad sa simpleng Taglish kung may mga red flag at ano ang dapat gawin.

**Bakit Hinto Muna?**
- **100% Offline:** Walang internet permission ang app. Gumagana kahit naka-Airplane Mode o walang load/data.
- **Pribado sa Phone Mo:** Walang server, walang AI cloud upload, walang account, walang ads. Lahat ng tsine-check mong text ay nananatili lang sa device mo.
- **Ginawa para sa Pamilyang Pilipino:** Malalaking letra (may Big-Text Mode para kay Nanay, Tatay, Lolo, at Lola) at malinaw na Taglish explanation.
- **One-Tap Warning Card para sa Family GC:** Gumagawa ng malinis na warning card image (walang personal data o orihinal na text) na puwedeng i-share agad sa Messenger, Viber, o WhatsApp para balaan ang buong pamilya.
- **Local History at Matuto:** Balikan o burahin anumang oras ang mga nakaraang check, pag-aralan ang karaniwang modus sa Pilipinas, at tingnan ang mga opisyal na hotline (CICC 1326, PNP-ACG, NBI, NTC, GCash 2882, Maya).

**Paano Gamitin (Wala pang 10 Segundo):**
1. I-copy ang kahina-hinalang text — o piliin ang **Share → Hinto Muna**.
2. Tingnan agad ang resulta: **Mataas ang red flags**, **May kahina-hinala**, o **Walang obvious na red flag**.
3. Basahin ang dahilan at mga hakbang na dapat gawin.
4. I-tap ang **I-share ang Warning Card sa Family GC** para makaiwas din ang pamilya.

**Tapat na Paalala:**
Ang Hinto Muna ay gumagamit ng offline rules bilang **second opinion lamang**, hindi 100% garantiya. Hindi nito binabasa nang kusa ang SMS inbox mo. Mag-ingat pa rin at laging i-verify sa opisyal na app o hotline bago mag-click o magbayad.

Gawa ni Raphael Dale Ogbac (Pixel6) · https://b0urbonn.github.io
May bagong scam pattern na gusto mong idagdag? Mag-email sa `infotech.dale03@gmail.com`.

---

## 2. Google Play Data Safety Form (100% Honest)

- **Does your app collect or share any of the required user data types?** → **No**
- **Reason (verifiable in APK manifest):** Release APK contains **zero `android.permission.INTERNET`**, zero analytics SDKs, zero ad SDKs, zero accounts, and zero SMS read permissions.
- **Privacy Policy URL:** Host a concise 1-page static privacy policy on `https://b0urbonn.github.io/hinto-muna-privacy` stating no data is collected, transmitted, or stored off-device.

---

## 3. Required Store Graphics & Screenshots Checklist

- [x] **App Icon (512×512 PNG):** Ready at `assets/brand/play_store_512.png`
- [ ] **Feature Graphic (1024×500 PNG):** Tinted sage `#F3F5F3` backdrop + Shield-Pause mark + `"Hinto muna. Bago mag-click, bago magbayad."` + offline badge.
- [ ] **Phone Screenshots (real POCO device, 4–6 shots):**
  1. **Check Screen** (with Shield empty state + Paste box + Fake GCash / Parcel / Prize chips)
  2. **Red Result Screen** (`Mataas ang red flags` on Fake GCash text + 10-segment risk meter + red flags)
  3. **Share Warning Card Preview** (clean 1080×1350 card ready for Family GC, showing zero personal data)
  4. **Big-Text Mode** (same Result/Check screen with `Aa+` turned ON showing senior-friendly typography)
  5. **Matuto & Official PH Hotlines** (common PH scams + CICC 1326 / PNP-ACG / GCash 2882)

---

## 4. Launch Demo & Community Sharing Angle (Pixel6 / Facebook)

1. **15–25s Screen Recording on POCO (Airplane Mode ON!):**
   - Show Airplane Mode icon in status bar.
   - Receive/open fake GCash text → Share → **Hinto Muna**.
   - Instant `Mataas ang red flags` (80/100) + Taglish explanation.
   - Tap **I-share ang Warning Card sa Family GC** → show clean card landing in Messenger.
2. **Call-to-Action:** Ask people to **install it on their parents' phone** and **share the warning card to their family GC** whenever someone asks *"Scam ba 'to?"*.
