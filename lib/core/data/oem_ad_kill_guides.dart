import 'package:flutter/foundation.dart';

/// Step-by-step OEM system-ad & silent auto-installer removal playbook.
@immutable
class OemAdKillStep {
  const OemAdKillStep({
    required this.titleEn,
    required this.titleTaglish,
    required this.detailEn,
    required this.detailTaglish,
  });

  final String titleEn;
  final String titleTaglish;
  final String detailEn;
  final String detailTaglish;

  String title(bool isTaglish) => isTaglish ? titleTaglish : titleEn;
  String detail(bool isTaglish) => isTaglish ? detailTaglish : detailEn;
}

@immutable
class OemAdKillGuide {
  const OemAdKillGuide({
    required this.brandFamily,
    required this.brandLabel,
    required this.summaryEn,
    required this.summaryTaglish,
    required this.steps,
    this.adbCommands = const <String>[],
  });

  final String brandFamily;
  final String brandLabel;
  final String summaryEn;
  final String summaryTaglish;
  final List<OemAdKillStep> steps;
  final List<String> adbCommands;

  String summary(bool isTaglish) => isTaglish ? summaryTaglish : summaryEn;
}

/// Curated offline EN & Taglish ad-kill & auto-installer removal playbooks
/// covering the most common Android brands in the Philippines.
const List<OemAdKillGuide> kOemAdKillGuides = [
  OemAdKillGuide(
    brandFamily: 'xiaomi',
    brandLabel: 'Xiaomi / Redmi / POCO',
    summaryEn:
        'Turn off MIUI/HyperOS system ads (MSA), Wallpaper Carousel lock-screen ads, and GetApps promo installs.',
    summaryTaglish:
        'Patayin ang MIUI/HyperOS system ads (MSA), lock-screen ads ng Wallpaper Carousel, at auto-install ng GetApps.',
    steps: [
      OemAdKillStep(
        titleEn: 'Revoke MSA (MIUI System Ads) & Daemon',
        titleTaglish: 'I-revoke ang MSA at System Daemon',
        detailEn:
            'Settings → Fingerprints, face data & screen lock → Authorization & revocation → toggle OFF "msa" and "miui daemon" (wait 10s to confirm).',
        detailTaglish:
            'Settings → Fingerprints, face data & screen lock → Authorization & revocation → i-OFF ang "msa" at "miui daemon" (hintayin ang 10s para kumpirmahin).',
      ),
      OemAdKillStep(
        titleEn: 'Disable Personalized Ad Recommendations',
        titleTaglish: 'I-off ang Personalized Ad Recommendations',
        detailEn:
            'Settings → Passwords & security → Privacy → Ad services → turn OFF "Personalized ad recommendations".',
        detailTaglish:
            'Settings → Passwords & security → Privacy → Ad services → i-OFF ang "Personalized ad recommendations".',
      ),
      OemAdKillStep(
        titleEn: 'Turn off Lock-Screen & Built-In App Ads',
        titleTaglish: 'Patayin ang ads sa Lock Screen at built-in apps',
        detailEn:
            'Turn off "Wallpaper Carousel" under Always-on display & Lock screen. Inside File Manager, Security, Music & Downloads → Settings → turn OFF "Receive recommendations".',
        detailTaglish:
            'I-off ang "Wallpaper Carousel" sa Lock screen settings. Sa loob ng File Manager, Security, Music at Downloads → Settings → i-OFF ang "Receive recommendations".',
      ),
    ],
    adbCommands: [
      'adb shell pm uninstall -k --user 0 com.miui.msa.global',
      'adb shell pm uninstall -k --user 0 com.miui.systemAdSolution',
      'adb shell pm uninstall -k --user 0 com.miui.analytics',
      'adb shell pm uninstall -k --user 0 com.miui.android.fashiongallery',
    ],
  ),
  OemAdKillGuide(
    brandFamily: 'transsion',
    brandLabel: 'Tecno / Infinix / itel',
    summaryEn:
        'Stop Palm Store auto-installs, AHA Games spam, Phoenix Browser pop-ups, and HiOS/XOS Magazine lock-screen ads.',
    summaryTaglish:
        'Pigilan ang auto-install ng Palm Store, spam ng AHA Games, pop-up ng Phoenix Browser, at lock-screen ads ng HiOS/XOS.',
    steps: [
      OemAdKillStep(
        titleEn: 'Stop Palm Store & AHA Games Auto-Install',
        titleTaglish: 'Pigilan ang auto-install ng Palm Store at AHA Games',
        detailEn:
            'Open Palm Store → Settings → turn OFF "Auto-update apps", "App recommendations", and "Push notifications". Then open App Info above to disable notifications & revoke Install Unknown Apps.',
        detailTaglish:
            'Buksan ang Palm Store → Settings → i-OFF ang "Auto-update apps", "App recommendations", at "Push notifications". I-tap din ang App Info sa itaas para i-off ang notifications at unknown installs.',
      ),
      OemAdKillStep(
        titleEn: 'Disable HiOS / XOS Magazine Lockscreen',
        titleTaglish: 'I-off ang HiOS / XOS Magazine Lockscreen',
        detailEn:
            'Settings → Personalization (or Display) → Magazine Lockscreen → toggle OFF to remove sponsored lock-screen ads.',
        detailTaglish:
            'Settings → Personalization (o Display) → Magazine Lockscreen → i-OFF para mawala ang ads sa lock screen.',
      ),
      OemAdKillStep(
        titleEn: 'Disable Home-Screen Zero Screen & Instant Apps',
        titleTaglish: 'I-off ang Zero Screen at Instant Apps sa Home',
        detailEn:
            'Long-press Home screen → Desktop Settings → Other Settings → turn OFF "Instant Apps", "Zero Screen", and "App recommendations".',
        detailTaglish:
            'I-long-press ang Home screen → Desktop Settings → Other Settings → i-OFF ang "Instant Apps", "Zero Screen", at "App recommendations".',
      ),
    ],
    adbCommands: [
      'adb shell pm uninstall -k --user 0 com.transsion.palmstore',
      'adb shell pm uninstall -k --user 0 com.transsion.ahagames',
      'adb shell pm uninstall -k --user 0 com.transsion.phoenix',
      'adb shell pm uninstall -k --user 0 com.transsion.magazineservice.hios',
      'adb shell pm uninstall -k --user 0 com.transsion.magazineservice.xos',
    ],
  ),
  OemAdKillGuide(
    brandFamily: 'samsung',
    brandLabel: 'Samsung Galaxy',
    summaryEn:
        'Disable ironSource AppCloud / Digital Turbine silent installers, Customization Service promos, and Glance lock-screen ads.',
    summaryTaglish:
        'I-disable ang ironSource AppCloud / Digital Turbine auto-installers, promo ng Customization Service, at Glance lock-screen ads.',
    steps: [
      OemAdKillStep(
        titleEn: 'Disable AppCloud & Digital Turbine',
        titleTaglish: 'I-disable ang AppCloud at Digital Turbine',
        detailEn:
            'Settings → Apps → tap the Filter icon → turn ON "Show system apps" → search "AppCloud" or "Mobile Services Manager" → tap Disable & Force Stop.',
        detailTaglish:
            'Settings → Apps → pindutin ang Filter icon → i-ON ang "Show system apps" → hanapin ang "AppCloud" o "Mobile Services Manager" → pindutin ang Disable at Force Stop.',
      ),
      OemAdKillStep(
        titleEn: 'Turn off Samsung Marketing & Glance Ads',
        titleTaglish: 'Patayin ang Samsung Marketing at Glance Ads',
        detailEn:
            'Settings → Samsung Account → Security & privacy → toggle OFF "Receive marketing information". Under Wallpaper and style → Wallpaper services → select "None" (turns off Glance).',
        detailTaglish:
            'Settings → Samsung Account → Security & privacy → i-OFF ang "Receive marketing information". Sa Wallpaper and style → Wallpaper services → piliin ang "None" para mawala ang Glance.',
      ),
    ],
    adbCommands: [
      'adb shell pm uninstall -k --user 0 com.aura.oobe.samsung',
      'adb shell pm uninstall -k --user 0 com.dti.samsung',
      'adb shell pm uninstall -k --user 0 com.ironsource.appcloud.oobe',
    ],
  ),
  OemAdKillGuide(
    brandFamily: 'oppo_realme',
    brandLabel: 'Oppo / Realme / OnePlus',
    summaryEn:
        'Remove Hot Apps / Hot Games folders, HeyTap App Market promos, Lock Screen Magazine, and system recommendations.',
    summaryTaglish:
        'Alisin ang Hot Apps / Hot Games folder, promo ng HeyTap App Market, Lock Screen Magazine, at system recommendations.',
    steps: [
      OemAdKillStep(
        titleEn: 'Disable Get Recommendations & Lock Screen Magazine',
        titleTaglish: 'I-off ang Get Recommendations at Lock Screen Magazine',
        detailEn:
            'Settings → Additional settings → Get recommendations → toggle OFF. Then Settings → Home screen & Lock screen → Lock Screen Magazine → toggle OFF.',
        detailTaglish:
            'Settings → Additional settings → Get recommendations → i-OFF. Sunod, Settings → Home screen & Lock screen → Lock Screen Magazine → i-OFF.',
      ),
      OemAdKillStep(
        titleEn: 'Remove Hot Apps / Hot Games & App Market Promos',
        titleTaglish: 'Alisin ang Hot Apps / Hot Games at App Market promos',
        detailEn:
            'Open App Market → Me → Settings → turn OFF "Hot Apps", "Hot Games", "Notifications", and "Auto-update over Wi-Fi".',
        detailTaglish:
            'Buksan ang App Market → Me → Settings → i-OFF ang "Hot Apps", "Hot Games", "Notifications", at "Auto-update over Wi-Fi".',
      ),
    ],
    adbCommands: [
      'adb shell pm uninstall -k --user 0 com.heytap.market',
      'adb shell pm uninstall -k --user 0 com.heytap.pictorial',
      'adb shell pm uninstall -k --user 0 com.nearme.gamecenter',
      'adb shell pm uninstall -k --user 0 com.finshell.fin',
    ],
  ),
  OemAdKillGuide(
    brandFamily: 'vivo',
    brandLabel: 'Vivo / iQOO',
    summaryEn:
        'Stop V-Appstore Hot Apps auto-promos, Lockscreen Poster ads, and Global Search recommendations.',
    summaryTaglish:
        'Pigilan ang Hot Apps ng V-Appstore, Lockscreen Poster ads, at recommendations sa Global Search.',
    steps: [
      OemAdKillStep(
        titleEn: 'Disable Lockscreen Poster & Hot Apps',
        titleTaglish: 'I-off ang Lockscreen Poster at Hot Apps',
        detailEn:
            'Settings → Lock screen & wallpaper → Lock screen settings → Lock screen poster → toggle OFF. Open V-Appstore → Settings → turn OFF "Hot Apps / Hot Games" and notifications.',
        detailTaglish:
            'Settings → Lock screen & wallpaper → Lock screen settings → Lock screen poster → i-OFF. Buksan ang V-Appstore → Settings → i-OFF ang "Hot Apps / Hot Games" at notifications.',
      ),
      OemAdKillStep(
        titleEn: 'Turn off Global Search Ad Suggestions',
        titleTaglish: 'Patayin ang ads sa Global Search',
        detailEn:
            'Swipe down on Home screen → tap Settings inside Global Search → turn OFF "Hot searches" and "Recommended apps".',
        detailTaglish:
            'Mag-swipe pababa sa Home screen → buksan ang Settings sa Global Search → i-OFF ang "Hot searches" at "Recommended apps".',
      ),
    ],
    adbCommands: [
      'adb shell pm uninstall -k --user 0 com.vivo.appstore',
      'adb shell pm uninstall -k --user 0 com.vivo.magazine',
      'adb shell pm uninstall -k --user 0 com.vivo.global.search',
    ],
  ),
  OemAdKillGuide(
    brandFamily: 'generic',
    brandLabel: 'Any Android Phone',
    summaryEn:
        'Universal 3-minute checklist that eliminates 95% of mysterious full-screen phone pop-up ads and unsolicited installs.',
    summaryTaglish:
        'Universal 3-minute checklist na nag-aalis ng 95% ng biglaang full-screen pop-up ads at kusang nag-i-install na apps.',
    steps: [
      OemAdKillStep(
        titleEn: 'Audit "Display over other apps"',
        titleTaglish: 'Suriin ang "Display over other apps"',
        detailEn:
            'Use the shortcut above. Look for unfamiliar "Cleaner", "Booster", "Flashlight", "PDF", or blank-icon apps and switch them OFF — then uninstall them.',
        detailTaglish:
            'Gamitin ang shortcut sa itaas. Hanapin ang kahina-hinalang "Cleaner", "Booster", "Flashlight", "PDF", o blankong icon na app, i-OFF ito, at i-uninstall.',
      ),
      OemAdKillStep(
        titleEn: 'Revoke "Install unknown apps"',
        titleTaglish: 'I-off ang "Install unknown apps"',
        detailEn:
            'Turn OFF "Allow from this source" for Chrome, Facebook, Messenger, and File Managers so websites and chat links cannot auto-drop APKs.',
        detailTaglish:
            'I-OFF ang "Allow from this source" para sa Chrome, Facebook, Messenger, at File Manager para hindi makapag-install ng APK ang scam links.',
      ),
      OemAdKillStep(
        titleEn: 'Clear Fake "Virus / Prize" Browser Notifications',
        titleTaglish: 'Linisin ang pekeng "Virus / Prize" notifications ng browser',
        detailEn:
            'Tap your browser under "Browser Notification Spam" above → turn OFF spam site channels (or in Chrome: Settings → Site settings → Notifications → block unfamiliar sites).',
        detailTaglish:
            'I-tap ang browser mo sa "Browser Notification Spam" sa itaas → i-OFF ang spam sites (o sa Chrome: Settings → Site settings → Notifications → i-block ang hindi kilalang site).',
      ),
    ],
  ),
];

/// Returns all guides ordered with the user's detected [brandFamily] first.
List<OemAdKillGuide> orderedOemGuidesForBrand(String brandFamily) {
  final norm = brandFamily.trim().toLowerCase();
  final primary = <OemAdKillGuide>[];
  final others = <OemAdKillGuide>[];
  for (final guide in kOemAdKillGuides) {
    if (guide.brandFamily == norm) {
      primary.add(guide);
    } else {
      others.add(guide);
    }
  }
  return List<OemAdKillGuide>.unmodifiable([...primary, ...others]);
}
