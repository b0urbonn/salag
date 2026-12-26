import 'package:flutter/foundation.dart';

/// Single source of truth for Guardia's app version, bundled rules version,
/// and release metadata referenced across Settings, Changelog, and legal docs.
class AppReleaseInfo {
  AppReleaseInfo._();

  static const String appVersion = '1.3.0';
  static const String appVersionLabel = 'v$appVersion';
  static const int buildNumber = 13;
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
      version: 'v1.3.0',
      dateEn: 'December 26, 2026',
      dateTaglish: 'Disyembre 26, 2026',
      headlineEn:
          'Pop-Up Adware & Auto-Installer Shield, Phone Adware Cleaner & Dual-Edition DNS Engine',
      headlineTaglish:
          'Pop-Up Adware at Auto-Installer Shield, Phone Adware Cleaner at Mas Mabilis na DNS Engine',
      isLatest: true,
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
