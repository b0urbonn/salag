import 'package:flutter/foundation.dart';

/// Single source of truth for Guardia's app version, bundled rules version,
/// and release metadata referenced across Settings, Changelog, and legal docs.
class AppReleaseInfo {
  AppReleaseInfo._();

  static const String appVersion = '1.5.1';
  static const String appVersionLabel = 'v$appVersion';
  static const int buildNumber = 18;
  static const String bundledRulesVersion = '2.1.0';
  static const String effectiveDateEn = 'December 2026';
  static const String effectiveDateTaglish = 'Disyembre 2026';
}

enum ChangelogTag {
  added,
  improved,
  fixed,
  security;

  String label({required bool isTaglish}) {
    if (isTaglish) {
      return switch (this) {
        ChangelogTag.added => 'BAGO',
        ChangelogTag.improved => 'PINAGANDA',
        ChangelogTag.fixed => 'INAYOS',
        ChangelogTag.security => 'SEGURIDAD',
      };
    }
    return switch (this) {
      ChangelogTag.added => 'NEW',
      ChangelogTag.improved => 'IMPROVED',
      ChangelogTag.fixed => 'FIXED',
      ChangelogTag.security => 'SECURITY',
    };
  }
}

@immutable
class ChangelogItem {
  const ChangelogItem({
    required this.tag,
    required this.titleEn,
    required this.titleTaglish,
    required this.detailEn,
    required this.detailTaglish,
  });

  final ChangelogTag tag;
  final String titleEn;
  final String titleTaglish;
  final String detailEn;
  final String detailTaglish;

  String title({required bool isTaglish}) => isTaglish ? titleTaglish : titleEn;
  String detail({required bool isTaglish}) =>
      isTaglish ? detailTaglish : detailEn;
}

@immutable
class ChangelogRelease {
  const ChangelogRelease({
    required this.version,
    required this.dateEn,
    required this.dateTaglish,
    required this.headlineEn,
    required this.headlineTaglish,
    required this.items,
    this.isLatest = false,
  });

  final String version;
  final String dateEn;
  final String dateTaglish;
  final String headlineEn;
  final String headlineTaglish;
  final List<ChangelogItem> items;
  final bool isLatest;

  String date({required bool isTaglish}) => isTaglish ? dateTaglish : dateEn;
  String headline({required bool isTaglish}) =>
      isTaglish ? headlineTaglish : headlineEn;
}

/// Offline bilingual release history displayed in Settings → Changelog.
class AppChangelog {
  AppChangelog._();

  static const List<ChangelogRelease> releases = [
    ChangelogRelease(
      version: 'v1.5.1',
      dateEn: 'December 27, 2026',
      dateTaglish: 'Disyembre 27, 2026',
      headlineEn:
          'Web Guard Bulk Blocking, Searchable Site Viewers & Terminal-Style Block Log',
      headlineTaglish:
          'Web Guard Bulk Blocking, May Search na Site Viewers at Terminal-Style na Block Log',
      isLatest: true,
      items: [
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Block Whole Site Lists at Once',
          titleTaglish: 'Mag-block ng Buong Listahan ng Sites nang Isang Bagsak',
          detailEn:
              'The Web Guard quick-add field now accepts pasted lists — one domain per line or comma/space separated. Every entry is normalized and de-duplicated automatically, already-blocked domains are skipped with a count, and matching Allowlist entries are removed so nothing conflicts.',
          detailTaglish:
              'Tumatanggap na ang Web Guard quick-add field ng mga naka-paste na listahan — isang domain kada linya o hiwalay sa comma/space. Awtomatikong na-no-normalize at na-de-duplicate ang bawat entry, nilalaktawan ang mga naka-block na nang dati kasama ang bilang, at tinatanggal ang tugmang Allowlist entries para walang salungatan.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Scrollable Blocked & Allowed Site Viewers',
          titleTaglish: 'May Sariling Scroll at Search na Blocked at Allowed Site Viewers',
          detailEn:
              'Long custom lists no longer stretch the Blocked tab. Tapping the Blocked sites or Always Allowed card opens a dedicated full-height viewer with its own scrolling and live search, so hundreds of rules stay fast and easy to manage. Each blocked site still opens a details sheet with its coverage and a one-tap unblock.',
          detailTaglish:
              'Hindi na humahaba ang Blocked tab kahit libu-libong rules. Kapag pinindot ang Blocked sites o Always Allowed card, bubukas ang dedikadong fullscreen viewer na may sariling scroll at live search para mabilis mahanap ang rules. May detalye pa ring sheet ang bawat blocked site kasama ang saklaw at isang-tap na unblock.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Terminal-Style Block Log with Tap-for-Details',
          titleTaglish: 'Terminal-Style na Block Log na may Tap-for-Details',
          detailEn:
              'The Web Guard log is now a compact monospace console — one line per blocked attempt with timestamp, severity-colored BLOCK tag, domain, reason and relative time. Tap any row for a centered details popup showing the exact time, reason, and vendor, plus quick Allow / Block-again actions. Allow now shows an Undo snackbar, and snackbar action labels are smaller and cleaner.',
          detailTaglish:
              'Ang Web Guard log ay naging compact na monospace console na — isang linya kada blocked attempt na may timestamp, severity-colored na BLOCK tag, domain, reason at relative time. Pindutin ang kahit anong row para sa centered details popup na may eksaktong oras, dahilan at vendor, kasama ang mabilisang Allow / I-block ulit. May Undo snackbar na ang Allow, at mas maliit na ang snackbar action labels.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Guardia Lifetime Now ₱249',
          titleTaglish: 'Guardia Lifetime Ngayon ay ₱249 na',
          detailEn:
              'The Lifetime unlock is now priced at ₱249 — a one-time purchase that is yours forever — with a support-the-dev tagline on the paywall.',
          detailTaglish:
              'Ang Lifetime unlock ay nagiging ₱249 na — isang beses lang bayad, sa iyo na habambuhay — may tagline na nagpapakita ng suporta sa developer sa paywall.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.5.0',
      dateEn: 'December 27, 2026',
      dateTaglish: 'Disyembre 27, 2026',
      headlineEn:
          'Floating Deepfake & Quick-Scan Bubble, Redesigned Call Guard & Per-Brain AI RAM Controls',
      headlineTaglish:
          'Floating Deepfake at Quick-Scan Bubble, Bagong Call Guard UI at Per-Brain AI RAM Controls',
      isLatest: false,
      items: [
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Floating Deepfake & Quick-Scan Bubble (Opt-In)',
          titleTaglish: 'Floating Deepfake at Quick-Scan Bubble (Opsyonal)',
          detailEn:
              'Enable an optional draggable bubble over other apps (OFF by default, with prominent privacy disclosure) to start or stop Deepfake Call Guard without leaving your call, watch a live scan percentage on the bubble itself, run a quick local "Scan check" on pasted texts, and open your latest alert result in one tap. Simple ON/OFF control with larger touch targets, high-contrast labels readable on any background, and a persistent notification Stop action. Reads zero content from other apps and still shows Android\'s native screen-capture consent prompt per session.',
          detailTaglish:
              'I-enable ang opsyonal na draggable bubble sa ibabaw ng ibang apps (OFF by default, may malinaw na privacy disclosure) para mag-start o mag-stop ng Deepfake Call Guard nang hindi umaalis sa tawag, makita ang live scan percentage mismo sa bubble, mag-quick "Scan check" ng nai-paste na text nang lokal, at buksan ang pinakabagong alert result sa isang tap. Payak na ON/OFF control na may mas malalaking touch targets, malinaw na label sa anumang background, at Stop action sa notification. Walang binabasa sa ibang apps at laging humihingi ng native Android screen-capture consent bawat session.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Redesigned Video Call Deepfake Guard Screen & Viewfinder',
          titleTaglish: 'Mas Malinis na Video Call Deepfake Guard Screen at Viewfinder',
          detailEn:
              'Refreshed the Deepfake tab on Guardia\'s unified single-tone canvas with an animated sonar-pulse Start orb, cleaner face-tracking viewfinder with ambient portrait framing, single clear score header, and non-truncating Face Swap / AI Video / Latency metrics.',
          detailTaglish:
              'Pinaganda ang Deepfake tab sa malinis na unified theme canvas na may animated sonar-pulse Start orb, mas malinaw na face viewfinder na may ambient portrait framing, iisang malinaw na score header, at kumpletong Face Swap / AI Video / Latency metrics.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Per-Brain On-Device AI RAM Controls',
          titleTaglish: 'Per-Brain na Kontrol sa On-Device AI RAM',
          detailEn:
              'Both the Scam Check engine picker and Guardia AI Engine now track the exact loaded local brain in RAM, showing "In RAM" status with per-model Load to RAM / Unload from RAM controls and a swap confirmation dialog before replacing a resident model.',
          detailTaglish:
              'Makikita na sa Scam Check engine picker at Guardia AI Engine kung aling local AI brain ang eksaktong naka-load sa RAM, may "In RAM" status, per-model na Load to RAM / Unload from RAM buttons, at kumpirmasyon bago palitan ang model sa RAM.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Streamlined Settings — Configure Protection Sheet & Lifetime Card',
          titleTaglish: 'Mas Maayos na Settings — Configure Protection Sheet at Lifetime Card',
          detailEn:
              'Grouped all protection toggles (Default SMS, Call Screening, Floating Bubble, Web Guard, Adware Cleaner, and AI Engine) into a live Configure Protection bottom sheet, refreshed the Guardia Lifetime card, and added a Get in touch shortcut.',
          detailTaglish:
              'Pinagsama-sama ang lahat ng protection toggles (Default SMS, Call Screening, Floating Bubble, Web Guard, Adware Cleaner, at AI Engine) sa isang live na Configure Protection sheet, pinaganda ang Guardia Lifetime card, at nagdagdag ng Get in touch shortcut.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'One Floating Control, Top-Anchored Notifications & Solid Call Guard Actions',
          titleTaglish: 'Isang Floating Control, Top Notifications at Solid na Call Guard Buttons',
          detailEn:
              'Merged the old video-call floating pill into the single Floating Bubble (the pill HUD no longer appears while the bubble is on), moved every in-app snackbar to the top of the screen so messages are never hidden behind the bottom nav or bubble, and made the Call Guard Unlock / Scan a Screenshot actions solid, tappable buttons.',
          detailTaglish:
              'Pinag-isa ang lumang video-call floating pill sa iisang Floating Bubble (hindi na lumalabas ang pill HUD habang naka-on ang bubble), inilipat ang lahat ng in-app snackbar sa itaas ng screen para hindi matakpan ng bottom nav o bubble, at ginawa ang Call Guard Unlock / Scan a Screenshot na solid at madaling pindutin.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Android 14–16 MediaProjection Consent, Quota Sync & Stability Fixes',
          titleTaglish: 'Inayos ang Android 14–16 MediaProjection Consent, Quota Sync at Stability',
          detailEn:
              'Hardened in-call MediaProjection consent across Android 14–16 partial screen sharing, synced daily Deepfake quota cleanly between the Floating Bubble and in-app screens, prevented overlay leaks/focus stealing, and fixed clean-capture gating so the bubble never obstructs face scans.',
          detailTaglish:
              'Pinalakas ang MediaProjection consent sa Android 14–16 partial screen sharing, tugma na ang daily Deepfake quota sa pagitan ng Floating Bubble at app, inalis ang overlay leaks at focus stealing, at tiniyak na hindi nakakasagabal ang bubble sa face scan.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.4.1',
      dateEn: 'December 26, 2026',
      dateTaglish: 'Disyembre 26, 2026',
      headlineEn:
          'Lifetime Entitlement Hardening — Refund Revoke & Purchase Watchdog',
      headlineTaglish:
          'Mas Mahigpit na Lifetime Entitlement — Awtomatikong Revoke at Purchase Watchdog',
      isLatest: false,
      items: [
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Lifetime Access Now Verified with Google Play',
          titleTaglish: 'Binuo nang I-verify ang Lifetime sa Google Play',
          detailEn:
              'Guardia Lifetime is now re-checked against Google Play on every launch and on Restore purchase. If an order was refunded, charged back, or cancelled — or a different Play account is signed in — access is revoked automatically and restored only via Restore purchase on the correct account. Offline or billing errors never revoke a legitimate purchase.',
          detailTaglish:
              'Binuo nang i-double-check ng Guardia Lifetime sa Google Play sa bawat bubukas at sa Restore purchase. Kapag na-refund, na-chargeback, o na-cancel ang order — o ibang Play account ang naka-sign in — awtomatikong mare-revoke ang access at maibabalik lang sa tamang account gamit ang Restore purchase. Hindi nagre-revoke ang offline o billing error sa lehitimong purchase.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Paywall No Longer Stuck on Processing',
          titleTaglish: 'Hindi na Maaipit ang Paywall sa Processing',
          detailEn:
              'If Google Play never returns a purchase result (for example a declined test card), the paywall now resets after 60 seconds with a clear error instead of spinning on "Processing..." forever. A late genuine purchase still unlocks automatically.',
          detailTaglish:
              'Kapag walang purchase result na bumabalik mula sa Google Play (halimbawa declined na test card), ire-reset na ng paywall ang button pagkatapos ng 60 segundo na may malinaw na error sa halip na mas stuck sa "Processing..." habambuhay. Awtomatikong ma-u-unlock pa rin ang totoong purchase kahit huli.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.4.0',
      dateEn: 'December 26, 2026',
      dateTaglish: 'Disyembre 26, 2026',
      headlineEn:
          'Guardia Lifetime & Bug Fixes — One-Time Unlock, Scam Check Sidebar, SMS Alerts & Call History',
      headlineTaglish:
          'Guardia Lifetime at mga Inayos na Bug — Isang Beses na Unlock, Scam Check Sidebar, SMS Alerts at Call History',
      isLatest: false,
      items: [
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Live SMS Alerts Score Parity & Persistent Alert History',
          titleTaglish:
              'Tugmang Score sa Live SMS Alerts at SMS Alert History',
          detailEn:
              'Live SMS warnings and the Inspect result screen now score messages with the same on-device scam analyzer, so the SnackBar score and verdict always match 1:1. Incoming scam alerts are also saved to an on-device alert history (last 60, auto-deduplicated).',
          detailTaglish:
              'Parehong offline scam analyzer na ang ginagamit ng live SMS warning at Inspect screen, kaya tugma laging 1:1 ang score at verdict. Naka-save rin ang huling 60 scam alerts sa phone (auto-deduplicated).',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Web Guard Online Filterlists (Direct Edition)',
          titleTaglish: 'Web Guard Online Filterlists (Direct Edition)',
          detailEn:
              'The Direct APK now unlocks zero-server online filterlists inside Web Guard — toggle, refresh, and add custom blocklist URLs (e.g. HaGeZi Multi LIGHT, AdGuard DNS Filter) alongside the built-in packs. Hidden on the Play edition.',
          detailTaglish:
              'May online filterlists na ang Direct APK sa loob ng Web Guard — puwedeng i-toggle, i-refresh, at magdagdag ng custom blocklist URL (tulad ng HaGeZi Multi LIGHT at AdGuard DNS Filter) kasabay ng built-in packs. Nakatago sa Play edition.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'AI Engine Stability — Load Once, Confirm Destructive Actions',
          titleTaglish:
              'Mas Stable na AI Engine — Isang Beses Lang Mag-load, May Kumpirmasyon sa Pag-delete',
          detailEn:
              'The on-device AI model now loads once on your first message instead of reloading on every follow-up, deleting a downloaded model or clearing your Gemini API key asks for confirmation first, and pressing Back keeps the AI warm instead of fully unloading it.',
          detailTaglish:
              'Isang beses lang naglo-load ang on-device AI model imbes na sa bawat follow-up, may kumpirmasyon bago mag-delete ng model o i-clear ang Gemini API key, at nananatiling warm ang AI kapag pino-Back imbes na tuluyang ma-unload.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Alerts Bell Badge, Filters & Mark All Read',
          titleTaglish: 'Badge, Filter at Mark All Read sa Alerts Bell',
          detailEn:
              'The Home alerts bell now shows an unread badge, opens the Alerts screen directly, and supports filtering plus Mark All Read — verified at 200% font scale.',
          detailTaglish:
              'May unread badge na ang alerts bell sa Home, direkta nang bubukas ang Alerts screen, may filter at Mark All Read — sinusuri sa 200% font scale.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Deepfake Guard — Distinct Frame per Detection',
          titleTaglish: 'Deepfake Guard — Sariling Frame sa Bawat Detection',
          detailEn:
              'Each live deepfake detection now saves its own matched camera frame — no more stale captures reused across detections or duplicate saves when scanning stops.',
          detailTaglish:
              'May sariling na-save na camera frame na ang bawat live deepfake detection — walang reused na lumang capture at walang duplicate saves pag-stop ng scan.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Unified Call History & CallBlock Polish',
          titleTaglish: 'Pinag-isang Call History at CallBlock Polish',
          detailEn:
              'Call history now merges your device\'s incoming, outgoing, and missed calls with screened blocked calls (deduplicated within 15 seconds). Direct edition adds an opt-in Show Full Call History card; the Play edition hides call-log features entirely.',
          detailTaglish:
              'Pinag-isa na ang device call history (incoming, outgoing, missed) at mga na-screen na blocked calls (deduplicated sa loob ng 15 segundo). May opt-in na Show Full Call History sa Direct edition; naka-hide ang call-log features sa Play edition.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Scam Check Sidebar — Saved Chats, RAM Controls & Memory Donut',
          titleTaglish:
              'Sidebar sa Scam Check — Naka-save na Chats, RAM Controls at Memory Donut',
          detailEn:
              'The chat header menu now opens a clean sidebar with a live device-memory donut, New Chat, and up to 30 saved recent conversations you can switch or delete. Load/Unload Model moved inside the engine dropdown and appears only for the On-Device engine.',
          detailTaglish:
              'May clean sidebar na ang chat header menu na may live device-memory donut, New Chat, at hanggang 30 naka-save na recent conversations na puwedeng i-switch o i-delete. Sa loob na ng engine dropdown ang Load/Unload Model at lalabas lang kapag On-Device engine.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Deepfake History Fullscreen Scan Viewer',
          titleTaglish: 'Fullscreen Scan Viewer sa Deepfake History',
          detailEn:
              'Tapping a saved call scan shows the full screenshot with forensic overlays again, and tapping the image opens a fullscreen pinch-zoom viewer.',
          detailTaglish:
              'Pag-tap sa naka-save na call scan, buong screenshot na may forensic overlays, at pag-tap sa image ay fullscreen pinch-zoom viewer na.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'Floating Pill Single Verdict & Call History Enable Fix',
          titleTaglish:
              'Isang Verdict Lamang sa Floating Pill at Ayos na Enable ng Call History',
          detailEn:
              'The floating call-guard pill no longer stacks two percentages — the face badge shows a clean verdict word while the HUD keeps the single score. The Direct edition\'s Show Full Call History enable flow now always completes after granting permission.',
          detailTaglish:
              'Hindi na nagdo-double ang percentage sa floating call-guard pill — verdict word na lang ang face badge habang iisa ang score sa HUD. Tinitiyak na bubukas na ang buong call history sa Direct edition pagkatapos mag-allow.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Guardia Lifetime — One-Time Unlock',
          titleTaglish: 'Guardia Lifetime — Isang Beses na Unlock',
          detailEn:
              'New Guardia Lifetime one-time unlock removes limits on the premium toolkit: unlimited Deepfake Call Guard (10 free scans/day), On-Device AI brain downloads, Adware Cleaner, extended scan history (1,000 scans & 500 call records), plus Web Guard online filterlists on the Direct edition. Core scam protection stays free forever — open Settings → Guardia Lifetime to unlock or restore.',
          detailTaglish:
              'May bagong Guardia Lifetime one-time unlock para sa premium toolkit: unlimited Deepfake Call Guard (10 libreng scan/araw), On-Device AI brain downloads, Adware Cleaner, extended scan history (1,000 scans at 500 call records), at Web Guard online filterlists sa Direct edition. Libre pa rin ang core scam protection — buksan ang Settings → Guardia Lifetime para mag-unlock o mag-restore.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.3.0',
      dateEn: 'December 26, 2026',
      dateTaglish: 'Disyembre 26, 2026',
      headlineEn:
          'Pop-Up Adware & Auto-Installer Shield, Phone Adware Cleaner & Dual-Edition DNS Engine',
      headlineTaglish:
          'Pop-Up Adware at Auto-Installer Shield, Phone Adware Cleaner at Mas Mabilis na DNS Engine',
      isLatest: false,
      items: [
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'OEM Auto-Installer & Pop-Up Malvertising DNS Shields',
          titleTaglish: 'OEM Auto-Installer at Pop-Up Malvertising DNS Shields',
          detailEn:
              'New offline Web Guard packs stop silent carrier/OEM auto-installers (Digital Turbine, ironSource AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo push) and malicious pop-under/fake-virus redirectors while keeping 110 official PH banks, e-wallets & payment gateways protected.',
          detailTaglish:
              'Bagong offline packs sa Web Guard na pumipigil sa kusang nag-i-install na OEM apps (Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo) at malisyosong pop-up/fake-virus redirectors habang ligtas ang 110 opisyal na PH banks at e-wallets.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Phone Adware & Auto-Install Cleaner',
          titleTaglish: 'Phone Adware at Auto-Install Cleaner',
          detailEn:
              'Inspects installed OEM auto-installers & system ad daemons with 1-tap App Info shortcuts, 3-step Display-Over-Other-Apps / Install-Unknown-Apps / Browser Notification Spam audits, and brand-tailored ad-kill guides for Xiaomi/POCO, Tecno/Infinix/itel, Samsung, Oppo/Realme, and Vivo.',
          detailTaglish:
              'Sinusuri ang mga nakakabit na OEM auto-installers at system ad apps na may 1-tap App Info, 3-step audit para sa pop-up ads at browser notification spam, at gabay ayon sa brand ng phone (Xiaomi/POCO, Tecno/Infinix/itel, Samsung, Oppo/Realme, Vivo).',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'O(labels) DNS Engine, 0.0.0.0 Sinkhole, Quick Pause & 1-Tap Log Allow',
          titleTaglish: 'Mas Mabilis na DNS Engine, Quick Pause at 1-Tap Allow sa Log',
          detailEn:
              'Upgraded local DNS matching to O(labels) suffix lookup with 60s 0.0.0.0/:: fail-fast responses, live DNS Self-Test (detects Android Private DNS bypasses), Quick Pause (5m/15m), vendor tags, and 1-tap Allow directly inside the Blocked Log.',
          detailTaglish:
              'Pinalakas ang local DNS lookup gamit ang O(labels) matching at 60s fail-fast response, may live DNS Self-Test (nakikita ang Private DNS bypass), Quick Pause (5m/15m), vendor tags, at 1-tap Allow sa Blocked Log.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Natural Conversational AI & Live Cloud SSE Streaming',
          titleTaglish: 'Mas Natural na AI Chat at Live Cloud Streaming',
          detailEn:
              'Cloud Gemini, On-Device LiteRT-LM, and Offline chat now respond like a real human — matching your Taglish or English naturally, answering follow-ups ("why?", "explain more") and casual replies ("thank you") without forcing rigid Verdict/Red Flags templates, with real-time SSE token streaming on Cloud Gemini.',
          detailTaglish:
              'Mas natural at parang totoong kausap na ang Cloud Gemini, On-Device AI, at Offline chat — sumasabay sa Taglish o English mo, sumasagot nang direkta sa follow-up ("bakit?", "explain more") at "thank you" nang hindi palaging naka-Verdict template, at may live streaming na sa Cloud Gemini.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.2.0',
      dateEn: 'December 25, 2026',
      dateTaglish: 'Disyembre 25, 2026',
      headlineEn:
          'Guardia · Web Guard, Rules v2.1.0, Clean Scam Check AI & Expanded Rescue/Learn',
      headlineTaglish:
          'Guardia · Web Guard, Rules v2.1.0, Malinis na Scam Check AI at Pinalawak na Rescue/Learn',
      isLatest: false,
      items: [
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Web Guard — On-Device Website & URL Blocker',
          titleTaglish: 'Web Guard — On-Device Website at URL Blocker',
          detailEn:
              'Block illegal gambling/scatter sites, phishing domains, or distracting websites right on your device with 1-tap Gambling, Scam, and Focus packs plus a Home shortcut.',
          detailTaglish:
              'I-block ang ilegal na gambling/scatter sites, phishing domains, o nakakaabala na website direkta sa phone mo gamit ang 1-tap Gambling, Scam, at Focus packs at Home shortcut.',
        ),
        ChangelogItem(
          tag: ChangelogTag.security,
          titleEn: 'Rules v2.1.0 — 24 Weighted Rules & 108+ Official Domains',
          titleTaglish:
              'Rules v2.1.0 — 24 Weighted Rules at 108+ Opisyal na Domains',
          detailEn:
              'Expanded offline detection with illegal gambling / "scatter" SMS blasts, h92hk2hek-style random burner domain detection, Easytrip/Autosweep RFID & eTravel smishing, predatory OLA harassment, GCash wrong-send & AFASA (RA 12010) money-mule traps, plus PH banks, utilities, and global threats.',
          detailTaglish:
              'Pinalawak ang offline detection para sa ilegal na gambling / "scatter" blasts, h92hk2hek-style random burner domains, Easytrip/Autosweep RFID at eTravel smishing, predatory OLA harassment, GCash wrong-send at AFASA (RA 12010), pati PH banks at global threats.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: '10 Emergency Rescue Scenarios + NTC 1682 & NBI Cybercrime',
          titleTaglish:
              '10 Emergency Rescue Scenarios + NTC 1682 at NBI Cybercrime',
          detailEn:
              'Expanded the 1-Tap Rescue Kit to 10 PH panic scenarios — adding Remote Access (AnyDesk), Shared Valid ID/KYC, Hacked Facebook/Messenger, OLA Harassment/Sextortion, Wrong-Send AFASA Traps, and Drained Crypto Wallets — with tailored incident reports and quick-dial buttons for CICC 1326, NTC 1682, PNP-ACG, NBI Cybercrime, GCash, and Maya.',
          detailTaglish:
              'Pinalawak ang Emergency Rescue sa 10 PH panic scenarios — kasama na ang AnyDesk Remote Access, Valid ID/KYC, Hacked Facebook/Messenger, OLA Harassment/Sextortion, Wrong-Send AFASA, at Crypto Wallet — may tailored report at quick-dial para sa CICC 1326, NTC 1682, PNP-ACG, NBI Cybercrime, GCash, at Maya.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: '20 Learn Playbooks, 7 Golden Rules & 43 Official PH Directory',
          titleTaglish:
              '20 Gabay sa Scam, 7 Gintong Paalala at 43 Opisyal na PH Directory',
          detailEn:
              'Added 2025–2026 playbooks (IMSI-catcher spoofs, AnyDesk bank calls, crypto seed/airdrop drainer, AI deepfake codewords, FB Marketplace buyer traps, fake eTravel/DFA/LTO portals) with Try in Scam Check samples, 7 Golden Rules, and 43 verified offline PH institutions.',
          detailTaglish:
              'Dinagdagan ng 2025–2026 gabay (IMSI-catcher spoof, AnyDesk bank call, crypto seed phishing, AI deepfake codeword, FB Marketplace fake buyer, pekeng eTravel/DFA/LTO) na may Try in Scam Check samples, 7 Gintong Paalala, at 43 verified PH directory entries.',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: '34 Scam Spotter Drills with Round Picker & Missed Review',
          titleTaglish:
              '34 Scam Spotter Drills na may Round Picker at Missed Review',
          detailEn:
              'Expanded the offline Real-or-Scam trainer to 34 balanced 2026 PH scenarios, added a 10 / 15 / All round-length picker, and built a post-round Missed Questions Review card.',
          detailTaglish:
              'Pinalawak ang offline Real-or-Scam trainer sa 34 PH scenarios, may 10 / 15 / Lahat na round picker, at Review Missed Questions card pagkatapos ng bawat round.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Clean Zero-Asterisk Scam Check AI & 1-Tap Report Scam',
          titleTaglish:
              'Malinis na Scam Check AI (Zero Asterisk) at 1-Tap Report Scam',
          detailEn:
              'Formatted AI replies with clean headings, aligned bullets, monospace Link X-Ray domains, and zero raw Markdown asterisks — paired with a 1-tap Report Scam sheet (CICC 1326, NTC 1682, Full Breakdown, and zero-PII redacted summary) across Offline, On-Device LiteRT-LM, and optional Cloud Gemini.',
          detailTaglish:
              'Maayos na sagot na walang raw Markdown asterisks — may malinis na seksyon, bullets, Link X-Ray, at 1-tap Report Scam sheet (CICC 1326, NTC 1682, Buong Detalye, at zero-PII summary) para sa Offline, On-Device LiteRT-LM, at Cloud Gemini.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Offline CallBlock v2 — Prefix Wildcards & Scam Country Codes',
          titleTaglish:
              'Offline CallBlock v2 — Prefix Wildcards at High-Risk Country Codes',
          detailEn:
              'Upgraded offline Android Call Screening with prefix/wildcard blocking, high-risk scam country code filters, Blocklist, Approved List, Smart Block, and offline PH number lookup inside Guardia\'s Carbon Minimal 5-tab bar.',
          detailTaglish:
              'Pinalakas ang offline Android CallBlock gamit ang prefix/wildcard blocking, high-risk scam country code filter, Blocklist, Approved List, Smart Block, at PH number lookup sa Carbon Minimal 5-tab bar.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.1.0',
      dateEn: 'December 24, 2026',
      dateTaglish: 'Disyembre 24, 2026',
      headlineEn: 'Bulk SMS Management, .apk Protection & Speed Upgrades',
      headlineTaglish: 'Bulk SMS Cleanup, Proteksyon sa .apk at Mas Mabilis',
      items: [
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Messages Multi-Select, Select All & Bulk Delete',
          titleTaglish: 'Multi-Select, Select All at Bulk Delete sa Messages',
          detailEn:
              'Select one, several, or all filtered SMS conversations or individual chat messages to delete or mark as read in one tap — great for wiping scam alerts cleanly.',
          detailTaglish:
              'Pumili ng isa, marami, o lahat ng usapan at mensahe para burahin o markahang nabasa nang sabay-sabay — mabilis maglinis ng scam alerts.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Safe 1-Tap Copy OTP in Clean SMS Bubbles',
          titleTaglish: 'Ligtas na 1-Tap Copy OTP sa Malinis na SMS',
          detailEn:
              'Verified-clean incoming OTP texts now surface a handy Copy OTP pill. Strictly hidden on any flagged or suspicious message.',
          detailTaglish:
              'May mabilis na Copy OTP button sa lehitimo at malinis na OTP text. Hindi kailanman lalabas sa mga kahina-hinalang mensahe.',
        ),
        ChangelogItem(
          tag: ChangelogTag.security,
          titleEn: 'Malicious .apk Sideloading Detection (Rules v1.1.0)',
          titleTaglish: 'Deteksyon ng Delikadong .apk Installer (Rules v1.1.0)',
          detailEn:
              'Offline scam rules and live SMS notifications now catch fake courier/bank .apk download links and Accessibility permission traps.',
          detailTaglish:
              'Nahuhuli na ng offline rules at live SMS alerts ang pekeng .apk download link at panlilinlang sa Accessibility permission.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Unified History Multi-Select, Changelog & Play Store Updates',
          titleTaglish: 'Multi-Select sa History, Changelog at Play Store Updates',
          detailEn:
              'Select and bulk-delete specific text, live call, or photo scans (including local previews), browse release notes in Settings, and check Google Play Store for updates offline-safely (v1.0–1.1 zero-internet builds).',
          detailTaglish:
              'Puwede nang pumili at magbura nang maramihan sa History (kasama ang local previews), tingnan ang Changelog sa Settings, at i-check ang update sa Google Play Store nang walang internet permission (v1.0–1.1).',
        ),
        ChangelogItem(
          tag: ChangelogTag.improved,
          titleEn: 'Zero-Jank Background SMS Loading & Memoized Scanning',
          titleTaglish: 'Mas Mabilis na SMS Loading at Memoized Scanning',
          detailEn:
              'Moved Android SMS and Contacts queries off the UI thread, cached unchanged thread scam analyses, and removed synchronous disk checks from scroll views.',
          detailTaglish:
              'Inilipat sa background thread ang SMS at Contacts loading, naka-cache ang pagsusuri ng hindi nagbagong thread, at inalis ang disk stutter sa pag-scroll.',
        ),
        ChangelogItem(
          tag: ChangelogTag.fixed,
          titleEn: 'SMS Thread Unification, Deep-Links & Dialer Fixes',
          titleTaglish: 'Inayos ang SMS Threads, Deep-Links at Dialer',
          detailEn:
              'Unified +63 and 09xx conversations by Android thread ID, wired Call Guard floating pill taps to open Call Guard directly, fixed GoTyme #468888 dialing, fixed Directory copy icons, and updated Golden Rules to 5.',
          detailTaglish:
              'Pinag-isa ang +63 at 09xx threads, direkta nang bumubukas ang Call Guard mula sa floating pill, inayos ang GoTyme #468888 dialer, copy icons sa Directory, at ang 5 Gintong Paalala.',
        ),
      ],
    ),
    ChangelogRelease(
      version: 'v1.0.0',
      dateEn: 'December 23, 2026',
      dateTaglish: 'Disyembre 23, 2026',
      headlineEn: 'Initial Offline Public Release of Guardia',
      headlineTaglish: 'Unang 100% Offline na Release ng Guardia',
      items: [
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Offline PH Scam Checker & Link X-Ray',
          titleTaglish: 'Offline PH Scam Checker at Link X-Ray',
          detailEn:
              'Inspect SMS and chat messages for GCash, bank, parcel, ayuda, task-job, and family-impersonation scams with domain owner dissection and zero-PII Family Warning Cards.',
          detailTaglish:
              'Suriin ang SMS at chat para sa pekeng GCash, bangko, parcel, ayuda, at bagong-number scam — may Link X-Ray at zero-PII Warning Card para sa pamilya.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Protected Default SMS App (ROLE_SMS)',
          titleTaglish: 'Protektadong Default SMS App (ROLE_SMS)',
          detailEn:
              'Optional standalone SMS inbox with live offline scam warnings, prominent privacy disclosure, and strict zero-INTERNET permission builds (v1.0–1.1; optional AI downloads & BYOK Cloud Gemini added in v1.2.0).',
          detailTaglish:
              'Opsyonal na SMS inbox na may agarang offline scam alerts, malinaw na privacy disclosure, at walang internet permission (v1.0–1.1; opsyonal na AI downloads at BYOK Cloud Gemini idinagdag sa v1.2.0).',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'On-Device Video Call & Photo Deepfake Guard',
          titleTaglish: 'On-Device Video Call at Photo Deepfake Guard',
          detailEn:
              'Live screen deepfake monitoring with a draggable floating HUD pill plus screenshot/photo scanning with face bounding-box region markers.',
          detailTaglish:
              'Live na bantay sa video call na may draggable floating pill at photo scanner na may face bounding-box markers.',
        ),
        ChangelogItem(
          tag: ChangelogTag.added,
          titleEn: 'Learn Hub, Emergency Rescue & Senior Accessibility',
          titleTaglish: 'Learn Hub, Agarang Tulong at Senior Accessibility',
          detailEn:
              'Includes 10 PH scam playbooks, 60-second Real-or-Scam quiz, 16-entry Verified PH Directory, 4 live themes, English/Taglish switching, and 200% font-scale support.',
          detailTaglish:
              'May 10 gabay sa PH scam, 60s Real-or-Scam quiz, 16 opisyal na PH directory entries, 4 live na tema, English/Taglish, at 200% font scaling.',
        ),
      ],
    ),
  ];
}
