import '../models/scam_models.dart';

/// Clean, natural UI copy supporting English (default, like modern PH fintech
/// apps) and optional Taglish (for seniors/family members who prefer Taglish).
class AppStrings {
  const AppStrings._(this.isTaglish);

  final bool isTaglish;

  factory AppStrings.of(AppLanguage language) =>
      AppStrings._(language == AppLanguage.taglish);

  // Navigation tabs (always crisp & short)
  String get tabCheck => 'Check';
  String get tabChat => 'Chat';
  String get tabMessages => isTaglish ? 'SMS' : 'Messages';
  String get tabHistory => 'History';
  String get tabLearn => isTaglish ? 'Matuto' : 'Learn';
  String get tabSettings => 'Settings';

  // Brand identity
  String get brandName => 'Guardia';
  String get brandTagline => isTaglish
      ? 'Offline-first na proteksyon at AI guard laban sa scam.'
      : 'Offline-first PH scam shield & AI guard.';

  // Check Screen
  String get checkHeroTitle =>
      isTaglish ? 'Bantayan ang bawat text.' : 'Deflect scams before they land.';
  String get checkHeroSubtitle => isTaglish
      ? 'I-paste o i-share ang kahina-hinalang text o link — offline-first.'
      : 'Paste or share a suspicious text or link to inspect red flags.';
  String get pasteHint => isTaglish
      ? 'I-paste dito ang kahina-hinalang text o chat...'
      : 'Paste a suspicious text or chat message...';
  String get pasteButton => isTaglish ? 'I-paste' : 'Paste';
  String get clearButton => isTaglish ? 'Burahin' : 'Clear';
  String get scanButton => isTaglish ? 'Suriin ang Text' : 'Scan Message';
  String get clipboardEmpty => isTaglish
      ? 'Walang naka-copy na text sa clipboard mo.'
      : 'Nothing copied to your clipboard yet.';
  String get spoofedSenderTitle =>
      isTaglish ? 'Hindi tugma ang sender' : 'Suspicious or unknown sender';
  String get spoofedSenderSubtitle => isTaglish
      ? 'Nagpapanggap na GCash, bangko, o kamag-anak gamit ang random number'
      : 'Claims to be GCash, a bank, or family from a random number';
  String get recentChecksLabel =>
      isTaglish ? 'Mga huling na-check' : 'Recent checks';
  String get viewAll => isTaglish ? 'Tingnan lahat' : 'See all';
  String get scanningLabel =>
      isTaglish ? 'Sinusuri ang mensahe...' : 'Scanning message...';

  List<String> get mascotTips => isTaglish
      ? const [
          'Hindi kailanman humihingi ng OTP o MPIN ang GCash o bangko.',
          'Huwag i-click ang link sa SMS — buksan mismo ang official app.',
          'Tawagan muna sa lumang number ang "bagong number" na kamag-anak.',
          'Mag-ingat sa pekeng bayad sa parcel o pananakot na masu-suspend ang account.',
        ]
      : const [
          'Banks and GCash will never ask for your 6-digit OTP or MPIN.',
          'Never tap SMS links — open the official app directly instead.',
          'Verify "new number" family money requests by calling their old number.',
          'Watch out for fake parcel fees or urgent account-suspension threats.',
        ];

  // Result Screen
  String get resultTitle => isTaglish ? 'Resulta' : 'Scan Result';
  String get back => isTaglish ? 'Bumalik' : 'Back';
  String get secondOpinionNotice => isTaglish
      ? 'Second opinion lang ito — i-verify pa rin sa official app.'
      : 'Second opinion only — verify in the official app.';
  String get checkedTextLabel =>
      isTaglish ? 'Sinuring mensahe' : 'Checked message';
  String get fromShareChip => isTaglish ? 'Galing sa Share' : 'Shared';
  String get detectedLinksLabel => isTaglish
      ? 'Mga link sa mensahe (huwag i-click)'
      : 'Detected links (do not tap)';
  String get redFlagsHeading =>
      isTaglish ? 'Mga Nakitang Red Flag' : 'Red Flags Found';
  String get noFlagsTitle =>
      isTaglish ? 'Walang tugmang scam pattern' : 'No obvious red flags found';
  String get noFlagsBody => isTaglish
      ? 'Walang tumamang kilalang scam rule, pero nagbabago rin ang estilo ng scammer. Mag-ingat pa rin sa links at OTP.'
      : 'No known PH scam rules triggered, but scammers evolve quickly. Still double-check the sender and never share OTPs.';
  String get whatToDoHeading =>
      isTaglish ? 'Ano ang dapat gawin' : 'What to do next';
  String get shareCardHeading =>
      isTaglish ? 'I-share sa Family GC' : 'Warn your Family GC';
  String get shareCardSub => isTaglish
      ? 'Malinis na warning image na walang personal na detalye o orihinal na text.'
      : 'Creates a warning image without your personal details.';
  String get shareCardButton =>
      isTaglish ? 'I-share ang Warning Card' : 'Share Warning Card';
  String get sharingCardButton =>
      isTaglish ? 'Ginagawa ang card...' : 'Creating card...';
  String get checkAnotherButton =>
      isTaglish ? 'Mag-check ng Iba' : 'Check Another Message';

  String riskTitle(RiskLevel level) {
    if (isTaglish) return level.labelTaglish;
    return switch (level) {
      RiskLevel.high => 'High scam risk',
      RiskLevel.medium => 'Looks suspicious',
      RiskLevel.low => 'No obvious red flags',
    };
  }

  String riskEyebrow(RiskLevel level) {
    if (isTaglish) {
      return switch (level) {
        RiskLevel.high => 'MATAAS ANG PANGANIB',
        RiskLevel.medium => 'MAG-INGAT',
        RiskLevel.low => 'MABABA ANG SENYALES',
      };
    }
    return switch (level) {
      RiskLevel.high => 'HIGH RISK',
      RiskLevel.medium => 'SUSPICIOUS',
      RiskLevel.low => 'LOW SIGNAL',
    };
  }

  String riskSummary(RiskLevel level) {
    if (isTaglish) return level.secondOpinionSummary;
    return switch (level) {
      RiskLevel.high =>
          'Strong scam indicators detected. Do not tap links, share OTPs, or send money.',
      RiskLevel.medium =>
          'Contains patterns often seen in PH text scams. Verify directly in the official app first.',
      RiskLevel.low =>
          'Nothing obvious matched our rules, but always treat this as a second opinion.',
    };
  }

  // Alerts Screen
  String get alertsTitle => isTaglish ? 'Mga Alerto' : 'Alerts';
  String get alertsTooltip =>
      isTaglish ? 'Mga alerto sa seguridad' : 'Security alerts';
  String get markAllRead =>
      isTaglish ? 'Markahang nabasa' : 'Mark all read';
  String get noAlertsTitle =>
      isTaglish ? 'Walang bagong alerto' : 'All clear — no alerts';
  String get noAlertsBody => isTaglish
      ? 'Lahat ng na-flag na scam SMS, na-block na tawag, deepfake warning, at Web Guard threat ay lalabas dito.'
      : 'Flagged scam texts, blocked calls, deepfake warnings, and Web Guard threats will appear here.';

  // History Screen
  String get historyTitle => 'History';
  String get historySubtitle => isTaglish
      ? 'Lahat ay naka-save lang sa phone mo.'
      : 'Stored privately on this device only.';
  String get historyEmptyTitle =>
      isTaglish ? 'Wala pang na-check' : 'No checks yet';
  String get historyEmptyBody => isTaglish
      ? 'Lahat ng susuriin mong text ay lalabas dito para madaling balikan o burahin.'
      : 'Messages you scan stay locally on your phone so you can revisit or clear them anytime.';
  String get historyEmptyCta =>
      isTaglish ? 'Mag-check ng Text' : 'Scan a Message';
  String get clearAll => isTaglish ? 'Burahin Lahat' : 'Clear all';
  String get filterAll => isTaglish ? 'Lahat' : 'All';
  String get filterHigh => isTaglish ? 'Mataas' : 'High Risk';
  String get filterMedium => isTaglish ? 'Kahina-hinala' : 'Suspicious';
  String get filterLow => isTaglish ? 'Mababa' : 'Low';

  // Learn Screen
  String get learnTitle => isTaglish ? 'Matuto' : 'Learn';
  String get learnSubtitle => isTaglish
      ? 'Karaniwang modus sa Pilipinas at mga opisyal na hotline.'
      : 'Common PH scam playbooks and verified official hotlines.';
  String get commonScamsHeading =>
      isTaglish ? 'Karaniwang Scam sa Pilipinas' : 'Common PH Scams';
  String get tryInChecker =>
      isTaglish ? 'Subukan sa Checker' : 'Try in scanner';
  String get goldenRulesHeading =>
      isTaglish ? '7 Gintong Paalala' : '7 Golden Rules';
  String get hotlinesHeading =>
      isTaglish ? 'Mga Opisyal na Hotline' : 'Official PH Hotlines';

  // Settings Screen
  String get settingsTitle => 'Settings';
  String get sectionAppearance => 'APPEARANCE';
  String get sectionLanguage => 'LANGUAGE';
  String get sectionScanner => 'SCANNER & FEEDBACK';
  String get sectionPrivacy => 'PRIVACY & DATA';
  String get sectionAbout => 'ABOUT';
  String get largeTextTitle =>
      isTaglish ? 'Malaking Letra (Aa+)' : 'Large Text';
  String get largeTextSubtitle => isTaglish
      ? 'Mas malalaking text para madaling basahin ng senior'
      : 'Bigger, easier-to-read text for parents & seniors';
  String get scanAnimTitle =>
      isTaglish ? 'Scan Animation' : 'Scan Animation';
  String get scanAnimSubtitle => isTaglish
      ? 'Maikling radar pulse bago lumabas ang resulta'
      : 'Brief radar pulse before showing results';
  String get hapticsTitle => 'Haptic Feedback';
  String get hapticsSubtitle => isTaglish
      ? 'Mahinang vibration sa bawat tap'
      : 'Subtle tactile vibration on taps';
  String get mascotTitle => 'Bantay Mascot';
  String get mascotSubtitle => isTaglish
      ? 'Ipakita si Bantay sa home at resulta'
      : 'Show Bantay on home and scan results';
  String get onDeviceProcessingTitle =>
      isTaglish ? 'Lokal sa Device' : 'On-Device Processing';
  String get onDeviceProcessingSubtitle => isTaglish
      ? 'Offline-first · nananatili sa phone ang core scam scanning'
      : 'Offline-first · core scam & deepfake scans stay on your phone';
  String get rulesEngineTitle => 'Rules Engine';
  String get clearHistoryRow =>
      isTaglish ? 'Burahin ang History' : 'Clear Scan History';
  String get replayOnboardingRow =>
      isTaglish ? 'Ulitin ang Intro Guide' : 'Replay Onboarding';

  // Onboarding
  String get skip => isTaglish ? 'Laktawan' : 'Skip';
  String get next => isTaglish ? 'Susunod' : 'Continue';
  String get getStarted => isTaglish ? 'Simulan' : 'Get Started';
  String get onboard1Title => isTaglish
      ? 'Bantayan ang scam\nbago mag-click.'
      : 'Deflect scams\nbefore they land.';
  String get onboard1Sub => isTaglish
      ? 'Offline-first na Scam Check, SMS Guard, CallBlock, Deepfake Scan, Web Guard, Adware Cleaner, at natural na AI Chat sa phone mo.'
      : 'Offline-first Scam Check, SMS Guard, CallBlock, Deepfake Scan, Web Guard, Adware Cleaner, and natural AI Chat.';
  String get onboard2Title =>
      isTaglish ? 'Ayusin ayon sa gusto mo' : 'Make it comfortable';
  String get onboard2Sub => isTaglish
      ? 'Piliin ang tema, wika, at laki ng letra. Puwede itong palitan sa Settings anumang oras.'
      : 'Pick your theme, language, and reading size. Change anytime in Settings.';
  String get onboard3Title =>
      isTaglish ? 'Subukan sa 1 tap' : 'Try a live scan';
  String get onboard3Sub => isTaglish
      ? 'Ganito nahuhuli ng Guardia ang pekeng GCash text sa isang tap.'
      : 'See how Guardia flags a fake GCash text in a single tap.';
  String get onboardCatchCta =>
      isTaglish ? 'Suriin ang Sample' : 'Scan Sample Text';
  String get onboardFinishCta =>
      isTaglish ? 'Gamitin ang Guardia' : 'Start Using Guardia';
}
