import 'package:flutter/foundation.dart';

import '../models/scam_models.dart';

/// Filter categories for Guardia's modern PH Scam Guides hub.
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

/// Learning level grouping for the Learn path: everyday basics first,
/// advanced anti-deepfake/APK tactics second.
enum ScamGuideTrack {
  fundamentals,
  advanced;

  String label({required bool isTaglish}) {
    return switch (this) {
      ScamGuideTrack.fundamentals => isTaglish ? 'Pundasyon' : 'Fundamentals',
      ScamGuideTrack.advanced => 'Advanced',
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
    required this.track,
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
  final ScamGuideTrack track;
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

  static const SampleScamItem _sampleScatterGambling = SampleScamItem(
    id: 'sample_scatter_gambling',
    chipLabel: 'Scatter Spam',
    title: 'Illegal Gambling & "Scatter" SMS Blast',
    category: 'Gambling & Burner Link',
    message:
        'CONGRATULATIONS! FREE 100 Unli Scatter Jili slots via GCash! Claim now: https://h92hk2hek.com/vip',
    lessonTaglish:
        'Ilegal na online gambling spam at random burner domain (h92hk2hek.com) ang gamit para mang-phish ng GCash/Maya OTP. I-report sa NTC 1682, CICC 1326, o PAGCOR (online@pagcor.ph).',
    iconName: 'flame',
  );

  static const SampleScamItem _sampleRfidToll = SampleScamItem(
    id: 'sample_rfid_toll',
    chipLabel: 'RFID Toll',
    title: 'Pekeng Easytrip / Autosweep RFID Deactivation',
    category: 'RFID & Toll Smishing',
    message:
        'Easytrip RFID Alert: Your RFID has an unpaid P65 toll balance and will be deactivated in 12 hrs. Settle now: https://easytrip-rfid-pay.top/settle',
    lessonTaglish:
        'Gumagamit ng maliit na toll balance para kunin ang credit/debit card details mo. Ang opisyal na domain ay easytrip.ph at autosweeprfid.com lang.',
    iconName: 'link',
  );

  static const SampleScamItem _sampleOlaHarassment = SampleScamItem(
    id: 'sample_ola_harassment',
    chipLabel: 'OLA Loan',
    title: 'Predatory OLA Loan & Phonebook Shaming',
    category: 'Predatory OLA',
    message:
        'FINAL NOTICE: Bayaran agad ang loan mo sa FastCash PH o ipapahiya namin ikaw at ite-text lahat ng contacts at katrabaho mo ngayon din!',
    lessonTaglish:
        'Ilegal sa ilalim ng Data Privacy Act (RA 10173) at SEC MC 18 ang debt-shaming harassment. I-revoke ang Contacts access at i-report sa NPC, SEC, PNP-ACG, at CICC 1326.',
    iconName: 'alert-triangle',
  );

  static const SampleScamItem _sampleWrongSendAfasa = SampleScamItem(
    id: 'sample_wrong_send_afasa',
    chipLabel: 'Wrong Send',
    title: 'GCash "Wrong Send" & Money Mule Trap (AFASA)',
    category: 'Wrong Send & AFASA',
    message:
        'Sir pasensya na, na-wrong send ako ng P4,500 sa GCash mo! Emergency pambili gamot, paki-balik po sa isa kong number 0917-881-4022.',
    lessonTaglish:
        'Huwag mag-refund sa ibang number — i-check ang totoong balance at ipa-handle sa official GCash support. Krimen din sa ilalim ng AFASA (RA 12010) ang pagpapaupa ng account.',
    iconName: 'wallet',
  );

  static const SampleScamItem _sampleImsiSpoofed = SampleScamItem(
    id: 'sample_imsi_spoofed',
    chipLabel: 'IMSI Spoof',
    title: 'IMSI-Catcher Spoofed Official SMS Thread',
    category: 'IMSI-Catcher Smishing',
    message:
        'BDO Rewards: Your 9,850 credit card points will expire tonight! Redeem cash voucher now at https://bdo-points-ph.top/redeem',
    lessonTaglish:
        'Kahit lumabas sa totoong SMS thread ng GCash, BDO, o Globe, kaya ng fake cell tower (IMSI-catcher) magpasok ng pekeng link. Hindi nagpapadala ng clickable login/claim link ang mga bangko.',
    iconName: 'smartphone-otp',
  );

  static const SampleScamItem _sampleAnydeskTrap = SampleScamItem(
    id: 'sample_anydesk_trap',
    chipLabel: 'AnyDesk',
    title: 'AnyDesk / Screen-Share "Bank Verification" Trap',
    category: 'Remote Access Fraud',
    message:
        'BPI Fraud Dept: To cancel the unauthorized transfer on your account, download AnyDesk immediately and share your 9-digit AnyDesk code with our agent.',
    lessonTaglish:
        'Walang lehitimong bangko o e-wallet na magpapa-install ng AnyDesk, TeamViewer, o screen-share. Kapag na-connect sila, nakikita nila ang OTP at kinokontrol ang app mo.',
    iconName: 'wifi-off',
  );

  static const SampleScamItem _sampleCryptoSeed = SampleScamItem(
    id: 'sample_crypto_seed',
    chipLabel: 'Seed Phrase',
    title: 'Crypto Seed-Phrase & Fake Airdrop Drainer',
    category: 'Crypto Wallet Phishing',
    message:
        'MetaMask Security: Your wallet is suspended. Enter your 12-word secret recovery phrase at https://metamask-restore.vip immediately to prevent permanent loss.',
    lessonTaglish:
        'Ang 12/24-word seed phrase mo ay susi sa buong wallet mo — walang support ang hihingi nito. Kapag naibigay, simot agad ang pondo.',
    iconName: 'key',
  );

  static const SampleScamItem _sampleDeepfakeEmergency = SampleScamItem(
    id: 'sample_deepfake_emergency',
    chipLabel: 'AI Call',
    title: 'AI Deepfake & Voice-Cloning Emergency Call',
    category: 'Deepfake & Voice Cloning',
    message:
        'Ma, bagong number ko to! Emergency nasa ospital ako kailangan ng P15,000 sa GCash ngayon din — huwag mo nang sabihin kay Papa, bayaran ko mamaya.',
    lessonTaglish:
        'Kayang gayahin ng AI ang mukha at boses mula sa social media videos. Ibaba ang tawag, gumamit ng secret family codeword, at tumawag sa lumang naka-save na number.',
    iconName: 'scan-face',
  );

  static const SampleScamItem _sampleMarketplaceBuyer = SampleScamItem(
    id: 'sample_marketplace_buyer',
    chipLabel: 'Marketplace',
    title: 'FB Marketplace Fake Buyer, Receipt & Rider Switch',
    category: 'Marketplace Fraud',
    message:
        'FB Marketplace Buyer: Paid na ako P8,500 via GCash! Claim payment & book Lalamove pickup deposit within 1 hour: https://gcash-marketplace-pay.top/claim',
    lessonTaglish:
        'Huwag mag-release ng item base sa screenshot lang at huwag magbayad ng "rider insurance" sa link. I-check ang totoong balance sa sarili mong GCash o bank app.',
    iconName: 'package',
  );

  static const SampleScamItem _sampleEtravelDfaLto = SampleScamItem(
    id: 'sample_etravel_dfa_lto',
    chipLabel: 'eTravel/LTO',
    title: 'Fake Paid eTravel, DFA Passport & LTO Portals',
    category: 'Government Portal Spoof',
    message:
        'eTravel PH Final Notice: Your travel QR is incomplete and boarding will be denied. Pay P3,500 rush fee within 12 hours at https://etravel-ph-fee.vip/pay',
    lessonTaglish:
        '100% LIBRE ang eTravel QR sa opisyal na etravel.gov.ph at eGovPH app. Ang DFA (dfa.gov.ph) at LTO (lto.gov.ph) ay hindi naniningil sa .vip/.xyz/.top links.',
    iconName: 'globe',
  );

  static const List<SampleScamItem> sampleScams = [
    _sampleFakeGcash,
    _sampleParcelFee,
    _samplePrizeBait,
    _sampleNewNumber,
    _sampleTaskJob,
    _sampleInvestment,
    _sampleScatterGambling,
    _sampleRfidToll,
    _sampleOlaHarassment,
    _sampleWrongSendAfasa,
    _sampleImsiSpoofed,
    _sampleAnydeskTrap,
    _sampleCryptoSeed,
    _sampleDeepfakeEmergency,
    _sampleMarketplaceBuyer,
    _sampleEtravelDfaLto,
  ];

  /// 20 concise PH playbooks across Calls & Deepfakes, Payments & APKs, and
  /// Texts & Links (including 2025–2026 PH threat playbooks).
  static const List<ScamGuideCard> scamGuides = [
    // Calls & Deepfakes (3)
    ScamGuideCard(
      id: 'guide_video_deepfake',
      category: ScamTopicCategory.callsAndDeepfakes,
      track: ScamGuideTrack.advanced,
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
      track: ScamGuideTrack.advanced,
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
      track: ScamGuideTrack.advanced,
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
          'Scan their profile photo with Guardia\'s Photo Deepfake Scanner. Never deposit into unknown trading sites or pay "tax/unlock" fees to withdraw.',
      whatToDoTaglish:
          'I-scan ang profile photo nila sa Photo Deepfake Scanner ng Guardia. Huwag mag-deposit sa hindi kilalang trading app o magbayad ng "unlock fee".',
      opensCallGuard: true,
    ),

    // Payments & APKs (3)
    ScamGuideCard(
      id: 'guide_fake_receipts',
      category: ScamTopicCategory.paymentsAndApks,
      track: ScamGuideTrack.fundamentals,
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
      track: ScamGuideTrack.advanced,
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
      track: ScamGuideTrack.fundamentals,
      iconName: 'smartphone-otp',
      titleEn: 'Swapped QR Ph Counter Stickers',
      titleTaglish: 'Pinatungang QR Ph Sticker sa Tindahan',
      summaryEn:
          'Fraudsters paste their own personal QR Ph sticker on top of a store\'s real counter standee.',
      summaryTaglish:
          'Pinapatungan ng scammer ng sariling personal QR Ph sticker ang totoong standee ng tindahan.',
      howToSpotEn:
          'Scanning a store or cafe QR displays an unrelated personal name instead of the business name, or the sticker edge looks freshly peeled or layered.',
      howToSpotTaglish:
          'Ibang personal na pangalan ang lumalabas sa halip na pangalan ng tindahan, o halatang bagong dikit at patong lang ang QR sticker.',
      whatToDoEn:
          'Always read the exact merchant name on screen before tapping Pay on QR Ph, and alert the cashier immediately if the recipient name does not match.',
      whatToDoTaglish:
          'Laging basahin ang eksaktong pangalan ng merchant bago mag-Pay sa QR Ph, at sabihan agad ang kahera kung hindi tugma ang pangalan.',
    ),
    ScamGuideCard(
      id: 'guide_wrong_send_afasa',
      category: ScamTopicCategory.paymentsAndApks,
      track: ScamGuideTrack.advanced,
      iconName: 'wallet',
      titleEn: 'GCash "Wrong Send" & Money Mule Traps (AFASA RA 12010)',
      titleTaglish: 'GCash "Wrong Send" at Money Mule Trap (AFASA RA 12010)',
      summaryEn:
          'Fake "accidental" transfers ask for refunds to another number — or offer cash to rent your e-wallet as a money mule.',
      summaryTaglish:
          'Pekeng "maling padala" na pinapabalik sa ibang number — o alok na "paupa ng GCash/bank account" na mabigat na krimen sa AFASA.',
      howToSpotEn:
          'A stranger claims an emergency "wrong send" and pressures you to refund to a different mobile number, or offers easy weekly cash to borrow or rent your verified GCash, Maya, or bank account.',
      howToSpotTaglish:
          'May nagmamakaawang ibalik ang "wrong send" sa ibang number gamit ang screenshot, o nag-aalok ng bayad para hiramin o "paupahan" ang verified GCash, Maya, o bank account mo.',
      whatToDoEn:
          'Never refund to a third-party number — check your real in-app balance and let official GCash/Maya support reverse real errors. Never sell or lend your account: acting as a money mule is punishable by prison and heavy fines under AFASA (RA 12010).',
      whatToDoTaglish:
          'Huwag mag-refund sa ibang number — i-check ang totoong balance at ipa-handle sa official support. Huwag ibenta o ipahiram ang account mo: may kulong at mabigat na multa ang money mule sa ilalim ng AFASA (RA 12010).',
      sampleScam: _sampleWrongSendAfasa,
    ),
    ScamGuideCard(
      id: 'guide_online_lending',
      category: ScamTopicCategory.paymentsAndApks,
      track: ScamGuideTrack.advanced,
      iconName: 'alert-triangle',
      titleEn: 'Predatory OLA Loans & Phonebook Harassment',
      titleTaglish: 'Predatory OLA Loans at Phonebook Harassment',
      summaryEn:
          'Unregistered lending apps hide steep deductions, harvest your contacts, and blast debt-shaming texts to family and coworkers.',
      summaryTaglish:
          'Mga hindi rehistradong OLA na may nakatagong kaltas, kumukuha ng phonebook mo, at nanghaharass sa pamilya at katrabaho.',
      howToSpotEn:
          'Instant "5-minute approval" loans with no SEC registration, sideloaded `.apk` installers asking for Contacts/Gallery permissions, and threats to blast humiliating messages to your phonebook.',
      howToSpotTaglish:
          '"5-minute approval" loan na walang SEC registration, `.apk` installer na humihingi ng Contacts/Gallery access, at pananakot na ipapahiya ka sa lahat ng contacts mo.',
      whatToDoEn:
          'Borrow only from SEC-registered lenders (`sec.gov.ph`). If harassed, revoke Contacts/Storage permissions in Android Settings, screenshot every threat, and report to NPC (`privacy.gov.ph`), SEC, PNP-ACG, and CICC 1326.',
      whatToDoTaglish:
          'Sa SEC-registered lender (`sec.gov.ph`) lang humiram. Kung hina-harass ka, tanggalin ang Contacts/Storage access sa Settings, i-screenshot ang mga banta, at i-report sa NPC, SEC, PNP-ACG, at CICC 1326.',
      sampleScam: _sampleOlaHarassment,
    ),

    // Texts & Links (6)
    ScamGuideCard(
      id: 'guide_illegal_gambling_scatter',
      category: ScamTopicCategory.textsAndLinks,
      track: ScamGuideTrack.fundamentals,
      iconName: 'flame',
      titleEn: 'Illegal Gambling & "Scatter" SMS Blasts',
      titleTaglish: 'Ilegal na Gambling at "Scatter" SMS Blasts',
      summaryEn:
          '"Free 100 Unli Scatter / JILI VIP" texts using random burner domains (like `h92hk2hek.com`) to phish GCash wallets.',
      summaryTaglish:
          'Mga text na "Free 100 Unli Scatter / JILI VIP" na gumagamit ng random burner domain (tulad ng `h92hk2hek.com`) para manakaw ang GCash mo.',
      howToSpotEn:
          'Unsolicited casino/JILI/PG Soft/Super Ace cashout promises paired with gibberish alphanumeric burner domains (`h92hk2hek.com`, `.vip`, `.cc`) or spoofed VIP sender names.',
      howToSpotTaglish:
          'Biglaang alok ng JILI/Scatter/Super Ace bonus na may random gibberish na link (`h92hk2hek.com`, `.vip`, `.cc`) at mabilisang GCash cashout daw.',
      whatToDoEn:
          'Never tap gambling links or connect your GCash/Maya account. Block the sender or number prefix in Guardia, and report spam SMS to NTC Anti-Spam (1682), CICC (1326), and PAGCOR (`online@pagcor.ph`).',
      whatToDoTaglish:
          'Huwag i-click ang link at huwag ikonekta ang GCash o Maya mo. I-block ang sender sa Guardia at i-report sa NTC Anti-Spam (1682), CICC (1326), at PAGCOR (`online@pagcor.ph`).',
      sampleScam: _sampleScatterGambling,
    ),
    ScamGuideCard(
      id: 'guide_rfid_toll_smishing',
      category: ScamTopicCategory.textsAndLinks,
      track: ScamGuideTrack.fundamentals,
      iconName: 'link',
      titleEn: 'Easytrip / Autosweep RFID & Fake Toll Smishing',
      titleTaglish: 'Pekeng Easytrip / Autosweep RFID at Toll Smishing',
      summaryEn:
          'Fake unpaid toll or RFID deactivation alerts push lookalike payment pages to steal your card and OTP.',
      summaryTaglish:
          'Pekeng babala ng unpaid toll o RFID deactivation na may kahina-hinalang link para nakawin ang card at OTP mo.',
      howToSpotEn:
          'Urgent "RFID tag suspended" or "P65 unpaid toll" SMS using `.top`/`.xyz`/`.click` links — plus fake paid eTravel QR sites (official `etravel.gov.ph` is always 100% free).',
      howToSpotTaglish:
          'Pananakot na "deactivated ang RFID" o "P65 unpaid toll" gamit ang `.top`/`.xyz`/`.click` link — pati pekeng eTravel site na naniningil (100% libre ang opisyal na `etravel.gov.ph`).',
      whatToDoEn:
          'Never pay toll or travel fees via SMS links. Check balances strictly inside MPT DriveHub (`easytrip.ph`), `autosweeprfid.com`, or official `.gov.ph` sites.',
      whatToDoTaglish:
          'Huwag magbayad ng toll o eTravel sa link ng SMS. Sa opisyal na app o site lang mag-check: `easytrip.ph`, `autosweeprfid.com`, at `etravel.gov.ph`.',
      sampleScam: _sampleRfidToll,
    ),
    ScamGuideCard(
      id: 'guide_fake_gcash_links',
      category: ScamTopicCategory.textsAndLinks,
      track: ScamGuideTrack.fundamentals,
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
      track: ScamGuideTrack.fundamentals,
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
      track: ScamGuideTrack.fundamentals,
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
      track: ScamGuideTrack.fundamentals,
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

    // 2025–2026 High-Impact PH Playbooks (+6 -> 20 total)
    ScamGuideCard(
      id: 'guide_imsi_spoofed_thread',
      category: ScamTopicCategory.textsAndLinks,
      track: ScamGuideTrack.advanced,
      iconName: 'smartphone-otp',
      titleEn: 'IMSI-Catcher / Spoofed Official SMS Threads',
      titleTaglish: 'IMSI-Catcher / Pekeng Text sa Totoong GCash o Bank Thread',
      summaryEn:
          'Fake cell towers inject phishing links directly inside your real GCash, Maya, BDO, or Globe SMS thread.',
      summaryTaglish:
          'Nagpapasok ang fake cell tower ng phishing link sa loob mismo ng totoong SMS thread ng GCash, Maya, BDO, o Globe.',
      howToSpotEn:
          'The sender name genuinely says "GCash", "BDO", or "Globe" right under past real alerts — yet the message pushes a clickable `.top`/`.xyz` link for expiring points or account verification.',
      howToSpotTaglish:
          'Totoong "GCash", "BDO", o "Globe" ang pangalan ng sender kasama ng mga lumang legit na text — pero may clickable `.top`/`.xyz` link para sa expiring points o verification.',
      whatToDoEn:
          'Never trust a sender name alone when a clickable link is inside. Close the SMS, open the official bank/e-wallet app directly, and report the spoofed link to NTC 1682.',
      whatToDoTaglish:
          'Huwag magtiwala sa sender name lang kapag may clickable link. Isara ang SMS, buksan mismo ang official app, at i-report ang link sa NTC 1682.',
      sampleScam: _sampleImsiSpoofed,
    ),
    ScamGuideCard(
      id: 'guide_anydesk_screenshare',
      category: ScamTopicCategory.callsAndDeepfakes,
      track: ScamGuideTrack.advanced,
      iconName: 'wifi-off',
      titleEn: 'AnyDesk / Screen-Share "Bank Verification" Traps',
      titleTaglish: 'AnyDesk / Screen-Share "Bank Verification" Scam',
      summaryEn:
          'A fake bank fraud officer calls and tells you to install AnyDesk or share your screen to "cancel an unauthorized charge".',
      summaryTaglish:
          'Tumatawag ang pekeng fraud officer at pinapa-install ang AnyDesk o screen-share para daw "i-cancel ang unauthorized charge".',
      howToSpotEn:
          'Urgent call claiming a ₱20K–₱80K transfer is in progress, followed by instructions to install AnyDesk/TeamViewer, read out a 9-digit address, or screen-share your banking app.',
      howToSpotTaglish:
          'Nagmamadaling tawag tungkol sa pekeng ₱20K–₱80K charge, tapos pinapa-download ang AnyDesk/TeamViewer, pinapabasa ang 9-digit code, o pinapa-share ang screen ng banking app mo.',
      whatToDoEn:
          'Hang up immediately. No real bank, e-wallet, or telco will EVER ask for AnyDesk, TeamViewer, or screen-sharing. If you already connected, turn ON Airplane Mode and uninstall it right away.',
      whatToDoTaglish:
          'Ibaba agad ang tawag. Walang totoong bangko, e-wallet, o telco na hihingi ng AnyDesk, TeamViewer, o screen-share. Kung naka-connect na, i-on AGAD ang Airplane Mode at i-uninstall ito.',
      sampleScam: _sampleAnydeskTrap,
    ),
    ScamGuideCard(
      id: 'guide_crypto_seed_airdrop',
      category: ScamTopicCategory.paymentsAndApks,
      track: ScamGuideTrack.advanced,
      iconName: 'key',
      titleEn: 'Crypto Seed-Phrase, Fake Airdrop & "Pig Butchering"',
      titleTaglish: 'Crypto Seed-Phrase, Pekeng Airdrop at "Pig Butchering"',
      summaryEn:
          'Fake MetaMask/Binance support steals 12-word recovery phrases, while fake USDT/GCash trading apps lock your deposits.',
      summaryTaglish:
          'Pekeng MetaMask/Binance support na kumukuha ng 12-word recovery phrase, at pekeng USDT/GCash trading apps na humihingi ng "tax/unlock fee".',
      howToSpotEn:
          'Messages warning your wallet will lock unless you enter your 12/24-word seed phrase, surprise "claim airdrop" wallet-connect links, or online mentors promising guaranteed daily USDT gains.',
      howToSpotTaglish:
          'Babalang mala-lock ang wallet kung hindi ilalagay ang 12/24-word seed phrase, pekeng "claim airdrop" connect-wallet links, o mentor na nangangako ng siguradong daily USDT profit.',
      whatToDoEn:
          'Never type your seed phrase into any website or chat. Never deposit more gas into a drained wallet (sweeper bots steal it immediately) and verify crypto platforms with the SEC.',
      whatToDoTaglish:
          'Huwag kailanman i-type ang seed phrase mo sa website o chat. Huwag mag-deposit ng dagdag na gas sa na-drain na wallet at i-verify ang anumang investment platform sa SEC.',
      sampleScam: _sampleCryptoSeed,
    ),
    ScamGuideCard(
      id: 'guide_ai_deepfake_emergency',
      category: ScamTopicCategory.callsAndDeepfakes,
      track: ScamGuideTrack.advanced,
      iconName: 'scan-face',
      titleEn: 'AI Deepfake & Voice-Cloning Emergency Calls',
      titleTaglish: 'AI Deepfake Video at Voice-Cloning Emergency Calls',
      summaryEn:
          'Scammers clone a relative\'s face/voice in a fake accident or impersonate your boss demanding an urgent transfer.',
      summaryTaglish:
          'Ginagaya ng AI ang mukha o boses ng kamag-anak na "na-aksidente" o ng boss na nagpapamadali ng transfer.',
      howToSpotEn:
          'High-panic video or voice call from an unknown number or hacked Messenger demanding instant GCash/bank transfer and warning you "not to tell anyone else".',
      howToSpotTaglish:
          'Nakakatarantang video o voice call mula sa bagong number o na-hack na Messenger na nagpapapadala agad ng GCash/bank transfer at nagsasabing "huwag nang sabihin sa iba".',
      whatToDoEn:
          'Run Guardia\'s Deepfake Guard during suspicious video calls, ask for your pre-agreed secret family codeword, then hang up and call their saved phone number directly.',
      whatToDoTaglish:
          'Gamitin ang Deepfake Guard ng Guardia sa kahina-hinalang video call, itanong ang secret family codeword ninyo, tapos ibaba ang tawag at tumawag sa lumang naka-save na number.',
      sampleScam: _sampleDeepfakeEmergency,
      opensCallGuard: true,
    ),
    ScamGuideCard(
      id: 'guide_marketplace_buyer',
      category: ScamTopicCategory.paymentsAndApks,
      track: ScamGuideTrack.fundamentals,
      iconName: 'package',
      titleEn: 'FB Marketplace / Carousell Fake Buyer & Rider Switch',
      titleTaglish: 'FB Marketplace / Carousell Fake Buyer at Rider Switch',
      summaryEn:
          'Scammers flash edited InstaPay/GCash receipts or send fake Lalamove/Grab "insurance deposit" links to sellers.',
      summaryTaglish:
          'Gumagamit ng edited InstaPay/GCash screenshot o pekeng Lalamove/Grab "insurance/deposit" link para lokohin ang mga seller.',
      howToSpotEn:
          'Buyer insists they already paid via a screenshot while a rushed rider waits outside, or sends a link claiming you must deposit a "refundable rider insurance/escrow fee" to release payment.',
      howToSpotTaglish:
          'Pinipilit ng buyer na bayad na siya sa screenshot habang nagmamadali ang rider sa labas, o nagpapadala ng link na humihingi ng "refundable rider insurance/deposit" bago ma-release ang bayad.',
      whatToDoEn:
          'Never hand over items until your real GCash, Maya, or bank balance updates inside the official app. Never pay an upfront "escrow" or "rider insurance" fee on a buyer\'s link.',
      whatToDoTaglish:
          'Huwag ibigay ang item hangga\'t hindi pumapasok sa totoong balance ng GCash, Maya, o bank app mo. Huwag magbayad ng "escrow" o "rider insurance" sa link ng buyer.',
      sampleScam: _sampleMarketplaceBuyer,
    ),
    ScamGuideCard(
      id: 'guide_etravel_dfa_lto',
      category: ScamTopicCategory.textsAndLinks,
      track: ScamGuideTrack.fundamentals,
      iconName: 'globe',
      titleEn: 'Fake eTravel, DFA Passport & LTO Violation Portals',
      titleTaglish: 'Pekeng eTravel, DFA Passport at LTO Violation Portals',
      summaryEn:
          'Lookalike `.vip`/`.xyz`/`.top` sites charge ₱3,500–₱5,000 for the free eTravel QR or threaten fake LTO license suspension.',
      summaryTaglish:
          'Mga pekeng `.vip`/`.xyz`/`.top` site na naniningil ng ₱3,500–₱5,000 para sa libreng eTravel QR o nananakot ng LTO license suspension.',
      howToSpotEn:
          'Sponsored search results or SMS links ending in `.vip`, `.xyz`, `.top`, or `.online` demanding credit-card payment for eTravel QR, DFA rush slots, or unpaid LTO traffic fines.',
      howToSpotTaglish:
          'Mga ad sa search o SMS link na `.vip`, `.xyz`, `.top`, o `.online` na naniningil ng card payment para sa eTravel QR, DFA passport slot, o pekeng LTO violation.',
      whatToDoEn:
          'Official Philippine eTravel (`etravel.gov.ph` / eGovPH app) is 100% FREE. Always check that government URLs end strictly in `.gov.ph` (`dfa.gov.ph`, `lto.gov.ph`).',
      whatToDoTaglish:
          '100% LIBRE ang opisyal na eTravel (`etravel.gov.ph` o eGovPH app). Siguraduhing `.gov.ph` lang ang dulo ng website ng gobyerno (`dfa.gov.ph`, `lto.gov.ph`).',
      sampleScam: _sampleEtravelDfaLto,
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
      agency: 'NTC Anti-Spam Hotline',
      role: 'I-report ang scam SMS, gambling blasts, at spoofed numbers',
      contactDisplay: 'Hotline 1682 · kontrascam@ntc.gov.ph',
      dialNumber: '1682',
      officialWebsite: 'https://ntc.gov.ph',
    ),
    OfficialHotline(
      id: 'pagcor',
      agency: 'PAGCOR Illegal Gambling Report',
      role: 'I-report ang ilegal na online gambling, scatter, at pekeng casino sites',
      contactDisplay: 'online@pagcor.ph',
      officialWebsite: 'https://www.pagcor.ph',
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
    'Sender names can be faked (IMSI-Catchers) — even inside a real GCash, Maya, or bank SMS thread, legitimate institutions do NOT send clickable login or claim links.',
    'Never install remote-control apps or share your screen — no real bank, telco, or government agent will ever ask for AnyDesk, TeamViewer, or screen-sharing.',
  ];

  static const List<String> goldenRulesTaglish = [
    'Huwag kailanman ibigay ang 6-digit OTP, MPIN, o password — kahit "staff" daw ng GCash, bangko, o gobyerno ang kausap.',
    'Huwag mag-click ng link sa SMS at huwag mag-install ng `.apk` mula sa text o chat. Buksan mismo ang official app o Google Play Store.',
    'Sa biglaang video o voice call na humihingi ng pera, ipawagayway ang kamay at ipaling ang mukha, o tumawag muna sa lumang naka-save na number.',
    'Huwag maniwala sa screenshot ng resibo lang — i-check mismo ang totoong balance sa GCash, Maya, o bank app bago mag-release ng item.',
    'Walang lehitimong trabaho, premyo, ayuda, o investment na hihingi muna ng "processing", "recharge", o "unlock" fee.',
    'Puwedeng pekehin ang sender name (IMSI-Catcher) — kahit lumabas sa totoong thread ng GCash, Maya, o bangko, hindi nagpapadala ang mga lehitimong institusyon ng clickable login o claim link.',
    'Huwag kailanman mag-install ng remote-control app o mag-screen-share — walang totoong bangko, telco, o ahensya ng gobyerno na hihingi ng AnyDesk, TeamViewer, o screen-sharing.',
  ];

  static List<String> goldenRulesFor({required bool isTaglish}) =>
      isTaglish ? goldenRulesTaglish : goldenRulesEn;

  /// Backward-compatible alias returning Taglish golden rules.
  static const List<String> goldenRules = goldenRulesTaglish;
}
