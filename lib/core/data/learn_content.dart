import 'package:flutter/foundation.dart';

import '../models/scam_models.dart';

/// Filter categories for Salag's modern PH Scam Guides hub.
enum ScamTopicCategory {
  all,
  textsAndLinks,
  callsAndDeepfakes,
  paymentsAndApks;

  String label({required bool isTaglish}) {
    if (isTaglish) {
      return switch (this) {
        ScamTopicCategory.all => 'Lahat',
        ScamTopicCategory.callsAndDeepfakes => 'Call at Deepfake',
        ScamTopicCategory.paymentsAndApks => 'Bayad at APK',
        ScamTopicCategory.textsAndLinks => 'Text at Link',
      };
    }
    return switch (this) {
      ScamTopicCategory.all => 'All',
      ScamTopicCategory.callsAndDeepfakes => 'Calls & Deepfakes',
      ScamTopicCategory.paymentsAndApks => 'Payments & APKs',
      ScamTopicCategory.textsAndLinks => 'Texts & Links',
    };
  }

  String? get iconName {
    return switch (this) {
      ScamTopicCategory.all => null,
      ScamTopicCategory.callsAndDeepfakes => 'video',
      ScamTopicCategory.paymentsAndApks => 'wallet',
      ScamTopicCategory.textsAndLinks => 'message-square',
    };
  }
}

/// Concise, bilingual PH scam playbook card covering texts, links, fake
/// receipts, malicious `.apk` files, voice cloning, and video-call deepfakes.
@immutable
class ScamGuideCard {
  const ScamGuideCard({
    required this.id,
    required this.category,
    required this.iconName,
    required this.titleEn,
    required this.titleTaglish,
    required this.summaryEn,
    required this.summaryTaglish,
    required this.howToSpotEn,
    required this.howToSpotTaglish,
    required this.whatToDoEn,
    required this.whatToDoTaglish,
    this.sampleScam,
    this.opensCallGuard = false,
  });

  final String id;
  final ScamTopicCategory category;
  final String iconName;
  final String titleEn;
  final String titleTaglish;
  final String summaryEn;
  final String summaryTaglish;
  final String howToSpotEn;
  final String howToSpotTaglish;
  final String whatToDoEn;
  final String whatToDoTaglish;
  final SampleScamItem? sampleScam;
  final bool opensCallGuard;

  String title({required bool isTaglish}) => isTaglish ? titleTaglish : titleEn;

  String summary({required bool isTaglish}) =>
      isTaglish ? summaryTaglish : summaryEn;

  String howToSpot({required bool isTaglish}) =>
      isTaglish ? howToSpotTaglish : howToSpotEn;

  String whatToDo({required bool isTaglish}) =>
      isTaglish ? whatToDoTaglish : whatToDoEn;
}

/// Curated offline PH scam examples, modern multi-channel playbooks, golden
/// safety rules, and official verification hotlines.
class LearnContent {
  LearnContent._();

  static const SampleScamItem _sampleFakeGcash = SampleScamItem(
    id: 'sample_fake_gcash',
    chipLabel: 'Fake GCash',
    title: 'Pekeng GCash Account Suspended',
    category: 'E-Wallet Phishing',
    message:
        'GCash: Your account will be suspended within 24 hours. Verify now: gcash-verify.xyz',
    lessonTaglish:
        'Hindi nagpapadala ng clickable link ang GCash o bangko para mag-verify ng account. Laging i-check ang domain — ang opisyal ay gcash.com lamang.',
    iconName: 'wallet',
    isQuickChip: true,
  );

  static const SampleScamItem _sampleParcelFee = SampleScamItem(
    id: 'sample_parcel_fee',
    chipLabel: 'Parcel',
    title: 'Pekeng Parcel / Delivery Fee',
    category: 'Courier Phishing',
    message:
        'PHLPost/J&T: Your parcel cannot be delivered due to incomplete address. Pay P49 redelivery fee within 24 hours: https://phlpost-track.top/pay',
    lessonTaglish:
        'Kung wala kang inaasahang padala, huwag magbayad sa link. I-track ang parcel sa mismong app ng Shopee, Lazada, J&T, o LBC.',
    iconName: 'package',
    isQuickChip: true,
  );

  static const SampleScamItem _samplePrizeBait = SampleScamItem(
    id: 'sample_prize_bait',
    chipLabel: 'Prize',
    title: 'Nanalo sa Raffle / Ayuda Bait',
    category: 'Prize & Ayuda Scam',
    message:
        'CONGRATULATIONS! Napili ang number mo na nanalo ng P50,000 cash ayuda! I-claim now sa bit.ly/claim-ayuda-ph at isend ang OTP mo.',
    lessonTaglish:
        'Walang lehitimong raffle o ayuda na hihingi ng OTP, bayad, o pag-click sa shortened link para makuha ang premyo.',
    iconName: 'gift',
    isQuickChip: true,
  );

  static const SampleScamItem _sampleNewNumber = SampleScamItem(
    id: 'sample_new_number',
    chipLabel: 'Bagong Number',
    title: '"Bagong Number Ko \'To" + Hingi ng Pera',
    category: 'Family Impersonation',
    message:
        'Ma, bagong number ko to nasira phone ko. Pwede pahiram muna 3,500 sa GCash emergency lang nasa ospital ako bayaran ko bukas.',
    lessonTaglish:
        'Huwag magpadala agad kahit nakaka-kaba. Tawagan muna ang kamag-anak sa lumang number niya o i-confirm sa ibang kapamilya.',
    iconName: 'user-x',
  );

  static const SampleScamItem _sampleTaskJob = SampleScamItem(
    id: 'sample_task_job',
    chipLabel: 'Like & Earn',
    title: 'Like-and-Earn / Telegram Task Scam',
    category: 'Job & Task Scam',
    message:
        'Hiring part-time WFH! Kumita ng P1,500-P3,500 araw-araw sa pag-like ng videos. Easy task lang! Message our HR manager on Telegram: t.me/ph_task_hr',
    lessonTaglish:
        'Sa una magbibigay sila ng maliit na bayad para makuha ang tiwala mo, tapos hihingan ka na ng malaking "recharge" o deposit.',
    iconName: 'briefcase',
  );

  static const SampleScamItem _sampleInvestment = SampleScamItem(
    id: 'sample_investment',
    chipLabel: 'Doble Pera',
    title: 'Guaranteed Profit / Doble Puhunan',
    category: 'Investment Scam',
    message:
        'Guaranteed profit! Doble ang pera mo sa loob ng 48 hours. Invest P5,000 balik P10,000 siguradong kita walang talo. Limited slots, GCash payout agad!',
    lessonTaglish:
        'Walang legal na investment na nakakagarantiya ng dobleng kita sa loob ng ilang oras o araw. I-verify muna sa SEC bago maglabas ng pera.',
    iconName: 'trending-up',
  );

  static const List<SampleScamItem> sampleScams = [
    _sampleFakeGcash,
    _sampleParcelFee,
    _samplePrizeBait,
    _sampleNewNumber,
    _sampleTaskJob,
    _sampleInvestment,
  ];

  static List<SampleScamItem> get quickChips =>
      sampleScams.where((s) => s.isQuickChip).toList(growable: false);

  /// 10 concise PH playbooks across Calls & Deepfakes, Payments & APKs, and
  /// Texts & Links.
  static const List<ScamGuideCard> scamGuides = [
    // Calls & Deepfakes (3)
    ScamGuideCard(
      id: 'guide_video_deepfake',
      category: ScamTopicCategory.callsAndDeepfakes,
      iconName: 'video',
      titleEn: 'AI Video Call Face-Swaps',
      titleTaglish: 'AI Video Call Face-Swap',
      summaryEn:
          'Fake relative or boss on Messenger, WhatsApp, Viber, or Zoom asking for urgent cash.',
      summaryTaglish:
          'Nagpapanggap na kamag-anak o boss sa Messenger, WhatsApp, Viber, o Zoom para humingi agad ng pera.',
      howToSpotEn:
          'Watch for edge flicker around the jaw or hairline, unnatural blinking, stiff neck movement, or blurry video whenever they rush a transfer.',
      howToSpotTaglish:
          'Pansinin ang kumukurap na gilid ng panga o buhok, kakaibang pagkurap, matigas na ulo, o malabong video habang nagmamadali sa padala.',
      whatToDoEn:
          'Ask them to wave a hand across their face and turn 90° to the side — live face-swaps distort or break. Run Video Call Guard, then hang up and call their saved number.',
      whatToDoTaglish:
          'Ipawagayway ang kamay sa harap ng mukha at ipaling 90° sa gilid — nasisira ang face-swap. Buksan ang Video Call Guard, ibaba ang tawag, at tumawag sa naka-save nilang number.',
      opensCallGuard: true,
    ),
    ScamGuideCard(
      id: 'guide_voice_cloning',
      category: ScamTopicCategory.callsAndDeepfakes,
      iconName: 'volume-2',
      titleEn: 'AI Voice Cloning Emergencies',
      titleTaglish: 'AI Voice Cloning na Emergency',
      summaryEn:
          'A relative\'s voice cloned from TikTok or Facebook clips begging for emergency cash.',
      summaryTaglish:
          'Boses ng kamag-anak na ginaya ng AI mula sa social media video para humingi ng emergency cash.',
      howToSpotEn:
          'An unfamiliar number calls with panic, crying, or a "hospital/police" crisis, pushing you to send GCash right away without calling anyone else.',
      howToSpotTaglish:
          'Tumatawag mula sa hindi kilalang number, nagpa-panic o umiiyak ("ospital/pulis"), at nagmamadaling magpa-GCash nang walang ibang nakakaalam.',
      whatToDoEn:
          'Hang up calmly. Call your relative back on their old saved number, or ask a secret family question no stranger or social post could know.',
      whatToDoTaglish:
          'Ibaba muna ang tawag. Tawagan ang kamag-anak sa lumang naka-save na number, o magtanong ng sikretong detalye ng pamilya na wala sa social media.',
    ),
    ScamGuideCard(
      id: 'guide_ai_romance_crypto',
      category: ScamTopicCategory.callsAndDeepfakes,
      iconName: 'scan-face',
      titleEn: 'AI Profiles & Crypto Romance',
      titleTaglish: 'AI Profile at Crypto Romance Scam',
      summaryEn:
          'AI-generated photos move you to Telegram or WhatsApp, then push fake crypto profit apps.',
      summaryTaglish:
          'AI-generated na litrato ang pang-akit papuntang Telegram o WhatsApp para sa pekeng crypto investment.',
      howToSpotEn:
          'Too-perfect profile photos, fast romance or mentorship, excuses to avoid real meetups, and screenshots of fake daily crypto gains.',
      howToSpotTaglish:
          'Sobrang perpektong profile photo, mabilis na sweet talk, laging umiiwas sa totoong kitaan, at pekeng crypto profit dashboard.',
      whatToDoEn:
          'Scan their profile photo with Salag\'s Photo Deepfake Scanner. Never deposit into unknown trading sites or pay "tax/unlock" fees to withdraw.',
      whatToDoTaglish:
          'I-scan ang profile photo nila sa Photo Deepfake Scanner ng Salag. Huwag mag-deposit sa hindi kilalang trading app o magbayad ng "unlock fee".',
      opensCallGuard: true,
    ),

    // Payments & APKs (3)
    ScamGuideCard(
      id: 'guide_fake_receipts',
      category: ScamTopicCategory.paymentsAndApks,
      iconName: 'wallet',
      titleEn: 'Fake GCash & Bank Receipts',
      titleTaglish: 'Pekeng GCash at Bank Receipt',
      summaryEn:
          'Edited Express Send or InstaPay screenshots used to rush item pickup or cash-out.',
      summaryTaglish:
          'In-edit na Express Send o InstaPay screenshot para madaliin ang pag-release ng item o cash-out.',
      howToSpotEn:
          'Slightly off fonts, cropped timestamps, "You received" SMS sent from a regular mobile number, or a buyer pressuring your rider to leave immediately.',
      howToSpotTaglish:
          'Iba ang font, putol ang oras, pekeng "You received" text mula sa personal na number, o buyer na nagmamadaling paalisin ang rider.',
      whatToDoEn:
          'Never release items based on a screenshot. Open your actual GCash, Maya, or bank app and confirm your real balance increased first.',
      whatToDoTaglish:
          'Huwag mag-release base sa screenshot lang. Buksan mismo ang iyong GCash, Maya, o bank app at siguraduhing pumasok na sa totoong balance.',
    ),
    ScamGuideCard(
      id: 'guide_malicious_apk',
      category: ScamTopicCategory.paymentsAndApks,
      iconName: 'shield-ban',
      titleEn: 'Malicious .apk Sideloading',
      titleTaglish: 'Pekeng .apk ("Parcel" / "Bank Update")',
      summaryEn:
          'APK files sent in SMS or chat ask for Accessibility permission to steal your OTPs silently.',
      summaryTaglish:
          'Mga .apk file sa SMS o chat na humihingi ng Accessibility permission para manakaw ang OTP mo.',
      howToSpotEn:
          'A text or chat sends a direct `.apk` file (like `LBC_Track.apk` or `BankUpdate.apk`) and tells you to allow "Install unknown apps" or Accessibility access.',
      howToSpotTaglish:
          'May ipinapasang `.apk` file (tulad ng `LBC_Track.apk` o `BankUpdate.apk`) at pinapa-allow ang "Install unknown apps" o Accessibility permission.',
      whatToDoEn:
          'Install bank and courier apps ONLY from Google Play Store. If installed, turn on Airplane Mode immediately, uninstall it, and reset passwords on a clean device.',
      whatToDoTaglish:
          'Sa Google Play Store lang mag-install ng app. Kung na-install na, i-on agad ang Airplane Mode, i-uninstall ito, at magpalit ng password sa ibang phone.',
    ),
    ScamGuideCard(
      id: 'guide_fake_qr_wrong_send',
      category: ScamTopicCategory.paymentsAndApks,
      iconName: 'smartphone-otp',
      titleEn: 'Fake QR Ph & "Wrong Send" Traps',
      titleTaglish: 'Pekeng QR Ph at "Wrong Send" Trap',
      summaryEn:
          'Swapped QR stickers at counters or "accidental" transfers requesting a refund to another number.',
      summaryTaglish:
          'Pinatungang QR sticker sa tindahan o pekeng "wrong send" na pinapabalik ang pera sa ibang number.',
      howToSpotEn:
          'Scanning a store QR shows a random personal name instead of the merchant, or a stranger asks you to "refund" an accidental transfer to a different account.',
      howToSpotTaglish:
          'Ibang personal na pangalan ang lumalabas sa QR ng tindahan, o may nagpapabalik ng "maling padala" pero sa ibang number gustong isend.',
      whatToDoEn:
          'Always verify the merchant name before tapping Pay on QR Ph. Never refund a claimed wrong send to a third-party number — check your real balance and use official app support.',
      whatToDoTaglish:
          'Laging i-check ang pangalan ng merchant bago magbayad sa QR Ph. Huwag mag-refund ng "wrong send" sa ibang number — i-check ang totoong balance at ipa-handle sa official support.',
    ),

    // Texts & Links (4)
    ScamGuideCard(
      id: 'guide_fake_gcash_links',
      category: ScamTopicCategory.textsAndLinks,
      iconName: 'link',
      titleEn: 'Fake GCash & Bank Suspension Links',
      titleTaglish: 'Pekeng GCash / Bank Suspension Link',
      summaryEn:
          '24-hour account suspension threats pushing lookalike sites to steal your MPIN and OTP.',
      summaryTaglish:
          '24-oras na pananakot na masu-suspend ang account para i-click ang pekeng link at kunin ang OTP.',
      howToSpotEn:
          'Urgent lockout countdowns paired with fake domains (`.xyz`, `.top`, `.click`) — even when spoofed inside a legit bank or GCash SMS thread.',
      howToSpotTaglish:
          'May pananakot na masu-suspend at pekeng domain (`.xyz`, `.top`, `.click`) — kahit lumabas pa ito sa thread ng totoong bangko o GCash.',
      whatToDoEn:
          'Never tap links in financial SMS. Close the message and open your official GCash, Maya, or bank app directly to verify your account status.',
      whatToDoTaglish:
          'Huwag mag-click ng link sa financial SMS. Isara ang text at buksan mismo ang official GCash, Maya, o bank app para mag-verify.',
      sampleScam: _sampleFakeGcash,
    ),
    ScamGuideCard(
      id: 'guide_parcel_redelivery',
      category: ScamTopicCategory.textsAndLinks,
      iconName: 'package',
      titleEn: 'Parcel Redelivery Fee Bait',
      titleTaglish: 'Pekeng Parcel Redelivery Fee',
      summaryEn:
          'Fake PHLPost, J&T, or LBC texts demanding a P49 redelivery fee on a lookalike site.',
      summaryTaglish:
          'Pekeng PHLPost, J&T, o LBC text na humihingi ng P49 redelivery fee sa kahina-hinalang link.',
      howToSpotEn:
          'Vague "incomplete address" warning with a non-official link asking for card or e-wallet details to pay a tiny redelivery fee.',
      howToSpotTaglish:
          'Babala na "incomplete address" daw at may hindi opisyal na link na humihingi ng card o e-wallet para sa maliit na bayad.',
      whatToDoEn:
          'Track orders strictly inside Shopee, Lazada, J&T, LBC, or PHLPost\'s official channels — never pay courier fees from an SMS link.',
      whatToDoTaglish:
          'I-track ang padala sa mismong app ng Shopee, Lazada, J&T, o LBC — huwag magbayad ng redelivery fee sa link ng SMS.',
      sampleScam: _sampleParcelFee,
    ),
    ScamGuideCard(
      id: 'guide_raffle_ayuda_gov',
      category: ScamTopicCategory.textsAndLinks,
      iconName: 'gift',
      titleEn: 'Raffle, Ayuda & Gov Impersonation',
      titleTaglish: 'Pekeng Raffle, Ayuda at LTO / SSS / DSWD',
      summaryEn:
          'Fake cash grants, raffle wins, or LTO/SSS violation threats using shortened links and OTPs.',
      summaryTaglish:
          'Pekeng ayuda, raffle win, o pananakot mula sa pekeng LTO, SSS, o DSWD gamit ang shortened link.',
      howToSpotEn:
          'Surprise P15K–P50K ayuda claims or warrant threats using `bit.ly` links, non-`.gov.ph` domains, or asking for your OTP to claim.',
      howToSpotTaglish:
          'Biglaang P15K–P50K ayuda o pananakot ng warrant na may `bit.ly` link, hindi `.gov.ph` na site, o humihingi ng OTP.',
      whatToDoEn:
          'Real PH government agencies use `.gov.ph` sites and never distribute ayuda or settle traffic violations via random links or OTPs.',
      whatToDoTaglish:
          'Ang opisyal na site ng gobyerno ay `.gov.ph` at hindi kailanman humihingi ng OTP o bayad sa random na link.',
      sampleScam: _samplePrizeBait,
    ),
    ScamGuideCard(
      id: 'guide_jobs_family_invest',
      category: ScamTopicCategory.textsAndLinks,
      iconName: 'briefcase',
      titleEn: 'Task Jobs, "New Number" & Investment',
      titleTaglish: 'Task Job, "Bagong Number" at Doble Pera',
      summaryEn:
          'Telegram "like & earn" recharge traps, fake relative emergencies, and 48-hour profit doubling.',
      summaryTaglish:
          'Telegram "like & earn" deposit trap, "bagong number" na kamag-anak, at 48-hour dobleng kita.',
      howToSpotEn:
          'Tiny starter payouts before demanding big "recharge" deposits, unknown numbers claiming a broken phone crisis, or "guaranteed" double-your-money offers.',
      howToSpotTaglish:
          'Maliit na bayad sa una tapos malaking "recharge" deposit, bagong number na nagpapa-GCash agad, o "siguradong" doble ang puhunan.',
      whatToDoEn:
          'Never pay upfront to earn or claim money. Call relatives on their old saved number first, and verify investments with the SEC.',
      whatToDoTaglish:
          'Huwag maglabas ng deposit para kumita. Tawagan muna sa lumang number ang kamag-anak, at i-verify sa SEC ang anumang investment.',
      sampleScam: _sampleTaskJob,
    ),
  ];

  static List<ScamGuideCard> guidesForCategory(ScamTopicCategory category) {
    if (category == ScamTopicCategory.all) return scamGuides;
    return scamGuides
        .where((g) => g.category == category)
        .toList(growable: false);
  }

  static const List<OfficialHotline> officialHotlines = [
    OfficialHotline(
      id: 'cicc',
      agency: 'CICC Inter-Agency Response Center',
      role: '24/7 report hotline para sa cybercrime at online scams sa Pilipinas',
      contactDisplay: 'Hotline 1326',
      dialNumber: '1326',
      officialWebsite: 'https://cicc.gov.ph',
    ),
    OfficialHotline(
      id: 'pnp_acg',
      agency: 'PNP Anti-Cybercrime Group (ACG)',
      role: 'Pulisya para sa text scam, phishing, at online estafa',
      contactDisplay: '(02) 8414-1560',
      dialNumber: '0284141560',
      officialWebsite: 'https://acg.pnp.gov.ph',
    ),
    OfficialHotline(
      id: 'nbi_ccd',
      agency: 'NBI Cybercrime Division',
      role: 'Imbestigasyon ng online fraud at identity theft',
      contactDisplay: '(02) 8523-8231',
      dialNumber: '0285238231',
      officialWebsite: 'https://nbi.gov.ph',
    ),
    OfficialHotline(
      id: 'ntc',
      agency: 'NTC Scam Text Reporting',
      role: 'I-report ang scam SMS at spoofed numbers',
      contactDisplay: '1682 / kontrascam@ntc.gov.ph',
      dialNumber: '1682',
      officialWebsite: 'https://ntc.gov.ph',
    ),
    OfficialHotline(
      id: 'gcash',
      agency: 'GCash Official Help',
      role: 'Buksan mismo ang GCash app o tumawag sa official hotline',
      contactDisplay: '2882 (Globe/TM) · gcash.com',
      dialNumber: '2882',
      officialWebsite: 'https://help.gcash.com',
    ),
    OfficialHotline(
      id: 'maya',
      agency: 'Maya Official Support',
      role: 'Buksan mismo ang Maya app o official support hotline',
      contactDisplay: '(02) 8845-7788 · maya.ph',
      dialNumber: '0288457788',
      officialWebsite: 'https://www.maya.ph',
    ),
  ];

  static const List<String> goldenRulesEn = [
    'Never share your 6-digit OTP, MPIN, or password — not even with someone claiming to be GCash, bank, or government staff.',
    'Never tap links in SMS or install `.apk` files sent via text or chat. Open the official app or Google Play Store directly.',
    'Verify urgent video or voice calls by asking for a hand-wave and side-turn, or hang up and call their old saved number.',
    'Never trust payment screenshots alone — always check your real in-app GCash, Maya, or bank balance before releasing items.',
    'No real job, raffle, ayuda, or investment asks for an upfront "processing", "recharge", or "unlock" fee.',
  ];

  static const List<String> goldenRulesTaglish = [
    'Huwag kailanman ibigay ang 6-digit OTP, MPIN, o password — kahit "staff" daw ng GCash, bangko, o gobyerno ang kausap.',
    'Huwag mag-click ng link sa SMS at huwag mag-install ng `.apk` mula sa text o chat. Buksan mismo ang official app o Google Play Store.',
    'Sa biglaang video o voice call na humihingi ng pera, ipawagayway ang kamay at ipaling ang mukha, o tumawag muna sa lumang naka-save na number.',
    'Huwag maniwala sa screenshot ng resibo lang — i-check mismo ang totoong balance sa GCash, Maya, o bank app bago mag-release ng item.',
    'Walang lehitimong trabaho, premyo, ayuda, o investment na hihingi muna ng "processing", "recharge", o "unlock" fee.',
  ];

  static List<String> goldenRulesFor({required bool isTaglish}) =>
      isTaglish ? goldenRulesTaglish : goldenRulesEn;

  /// Backward-compatible alias returning Taglish golden rules.
  static const List<String> goldenRules = goldenRulesTaglish;
}
