import 'package:flutter/foundation.dart';

/// Scenario for the 1-Tap Emergency Panic Rescue Kit ("Already clicked or paid?").
@immutable
class RescueScenario {
  const RescueScenario({
    required this.id,
    required this.iconName,
    required this.titleEn,
    required this.titleTaglish,
    required this.subtitleEn,
    required this.subtitleTaglish,
    required this.urgencyEn,
    required this.urgencyTaglish,
    required this.stepsEn,
    required this.stepsTaglish,
    required this.quickDialLabel,
    required this.quickDialNumber,
    required this.reportCategory,
  });

  final String id;
  final String iconName;
  final String titleEn;
  final String titleTaglish;
  final String subtitleEn;
  final String subtitleTaglish;
  final String urgencyEn;
  final String urgencyTaglish;
  final List<String> stepsEn;
  final List<String> stepsTaglish;
  final String quickDialLabel;
  final String quickDialNumber;
  final String reportCategory;
}

/// Interactive "Real or Scam?" training card for the offline Scam Spotter game.
@immutable
class SpotterQuestion {
  const SpotterQuestion({
    required this.id,
    required this.sender,
    required this.message,
    required this.isScam,
    required this.reasonEn,
    required this.reasonTaglish,
    required this.clueTag,
  });

  final String id;
  final String sender;
  final String message;
  final bool isScam;
  final String reasonEn;
  final String reasonTaglish;
  final String clueTag;
}

/// Verified Philippine institution entry for the Offline Official Directory.
@immutable
class VerifiedInstitution {
  const VerifiedInstitution({
    required this.name,
    required this.category,
    required this.officialDomain,
    required this.hotline,
    required this.dialNumber,
    required this.commonFakeExample,
    required this.iconName,
  });

  final String name;
  final String category;
  final String officialDomain;
  final String hotline;
  final String? dialNumber;
  final String commonFakeExample;
  final String iconName;
}

class RescueAndTrainerData {
  RescueAndTrainerData._();

  static const List<RescueScenario> rescueScenarios = [
    RescueScenario(
      id: 'shared_otp',
      iconName: 'smartphone-otp',
      titleEn: 'Entered OTP, MPIN, or Password',
      titleTaglish: 'Naibigay ko ang OTP, MPIN, o Password',
      subtitleEn: 'Act within 60 seconds to lock out scammers',
      subtitleTaglish: 'Kumilos agad sa loob ng 60 segundo',
      urgencyEn: 'CRITICAL — ACT IMMEDIATELY',
      urgencyTaglish: 'KRITIKAL — KUMILOS AGAD',
      stepsEn: [
        'Open the official GCash, Maya, or Bank app directly (never the SMS link) and change your MPIN / password right now.',
        'Check recent transactions and temporarily lock your virtual/physical card inside the official app.',
        'Call your bank or e-wallet official hotline immediately to request an emergency account freeze.',
        'Take screenshots of the scam text, sender number, and any unauthorized reference numbers.',
        'Report the incident to CICC Hotline 1326 and copy the incident report below.',
      ],
      stepsTaglish: [
        'Buksan mismo ang official GCash, Maya, o Bank app (huwag ang link) at palitan AGAD ang MPIN o password mo.',
        'I-check ang recent transactions at i-lock muna ang card mo sa loob ng official app.',
        'Tumawag agad sa official hotline ng bangko o e-wallet para i-freeze muna ang account.',
        'I-screenshot ang scam text, number ng scammer, at lahat ng reference numbers.',
        'I-report agad sa CICC Hotline 1326 gamit ang nakahandang report template sa ibaba.',
      ],
      quickDialLabel: 'Call CICC 24/7 (1326)',
      quickDialNumber: '1326',
      reportCategory: 'Unauthorized OTP / Account Takeover',
    ),
    RescueScenario(
      id: 'sent_money',
      iconName: 'wallet',
      titleEn: 'Already Sent Money or Paid a Fee',
      titleTaglish: 'Nakapagpadala na ako ng Pera',
      subtitleEn: 'Preserve evidence & request recipient account freeze',
      subtitleTaglish: 'I-save ang ebidensya at i-report agad ang account',
      urgencyEn: 'URGENT — PRESERVE PROOF',
      urgencyTaglish: 'URGENT — I-SAVE ANG EBIDENSYA',
      stepsEn: [
        'Stop sending any additional "processing", "unlock", or "tax" fees — scammers always ask for more.',
        'Screenshot the payment receipt, recipient mobile/account number, exact time, and chat conversation.',
        'Report the recipient account immediately inside GCash/Maya Help Center or call your bank hotline.',
        'Report to CICC Hotline 1326 or PNP-ACG so the scammer\'s account can be flagged.',
        'Warn your family GC so nobody else sends money to the same number.',
      ],
      stepsTaglish: [
        'HUWAG nang magpadala ng dagdag na "processing" o "unlock fee" — dagdag scam lang iyon.',
        'I-screenshot ang resibo, number/account ng pinadalhan, eksaktong oras, at buong usapan.',
        'I-report agad ang pinadalhang account sa GCash/Maya Help Center o official bank hotline.',
        'Tumawag sa CICC 1326 o PNP-ACG para ma-flag ang account ng scammer.',
        'Balaan agad ang family GC para walang ibang mapadalhan ang parehong number.',
      ],
      quickDialLabel: 'Call GCash Help (2882)',
      quickDialNumber: '2882',
      reportCategory: 'Online Scam / Fraudulent Transfer',
    ),
    RescueScenario(
      id: 'clicked_link',
      iconName: 'link',
      titleEn: 'Clicked the Link (No Info Entered)',
      titleTaglish: 'Na-click ko ang Link (Walang Inilagay)',
      subtitleEn: 'Quick cleanup steps to stay safe',
      subtitleTaglish: 'Mabilis na hakbang para manatiling ligtas',
      urgencyEn: 'LOW-MEDIUM — QUICK CLEANUP',
      urgencyTaglish: 'MABILIS NA CLEANUP',
      stepsEn: [
        'Close the browser tab immediately without typing anything or tapping "Allow" on popups.',
        'Check your Downloads folder to make sure no unknown `.apk` file was downloaded automatically.',
        'Clear browser history/cookies for that site in Chrome Settings → Privacy.',
        'If you did NOT type any password/OTP and did NOT install any app, your phone is usually safe.',
        'Block and report the SMS sender in your Messages app.',
      ],
      stepsTaglish: [
        'Isara agad ang browser tab nang walang tina-type at huwag pindutin ang "Allow" sa mga popup.',
        'Tingnan ang Downloads folder kung may nag-download na kahina-hinalang `.apk` file — burahin agad.',
        'I-clear ang browser cookies/data ng site na iyon sa Chrome Settings → Privacy.',
        'Kung wala kang inilagay na OTP/password at walang na-install na app, karaniwang ligtas pa ang phone mo.',
        'I-block at i-report ang number sa Messages app mo.',
      ],
      quickDialLabel: 'Report SMS to NTC (1682)',
      quickDialNumber: '1682',
      reportCategory: 'Phishing Link Exposure',
    ),
    RescueScenario(
      id: 'installed_apk',
      iconName: 'shield-ban',
      titleEn: 'Installed an Unknown App (.apk)',
      titleTaglish: 'May Na-install na Hindi Kilalang App (.apk)',
      subtitleEn: 'Disconnect immediately to stop silent spyware',
      subtitleTaglish: 'I-disconnect muna ang internet para mahinto',
      urgencyEn: 'HIGH — DISCONNECT NOW',
      urgencyTaglish: 'MATAAS — I-OFF ANG INTERNET',
      stepsEn: [
        'Turn ON Airplane Mode right now so the shady app cannot forward your SMS OTPs.',
        'Go to Android Settings → Apps and uninstall the suspicious app immediately.',
        'Check Settings → Accessibility & Device Admin Apps and revoke permissions for anything unfamiliar.',
        'Using another clean device, change your GCash, Maya, bank, and email passwords.',
        'Run Google Play Protect scan (Play Store → Profile → Play Protect → Scan).',
      ],
      stepsTaglish: [
        'I-on AGAD ang Airplane Mode para hindi makapagpasa ng SMS OTP ang kahina-hinalang app.',
        'Pumunta sa Settings → Apps at i-uninstall agad ang bagong na-install na app.',
        'Tingnan ang Settings → Accessibility at Device Admin Apps — tanggalin ang permission ng hindi kilala.',
        'Gamit ang ibang malinis na phone, palitan ang password ng GCash, Maya, bangko, at email mo.',
        'Mag-scan sa Play Store → Profile → Play Protect → Scan.',
      ],
      quickDialLabel: 'Call PNP-ACG Hotline',
      quickDialNumber: '0284141560',
      reportCategory: 'Malicious APK Installation',
    ),
  ];

  static String buildIncidentReportTemplate({
    required RescueScenario scenario,
    String? suspiciousDomain,
  }) {
    final now = DateTime.now();
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final linkLine = suspiciousDomain == null || suspiciousDomain.isEmpty
        ? 'Suspicious Link/Domain: [Paste defanged link here]'
        : 'Suspicious Link/Domain: $suspiciousDomain';
    return '''
SALAG — CYBERCRIME REPORT SUMMARY
Date: $date
Incident Type: ${scenario.reportCategory}
Sender Number/Name: [Enter scammer number or handle]
$linkLine
Amount Lost (if any): PHP [Enter amount or 0]
Transaction Ref No.: [Enter ref number if any]
Notes: Received suspicious SMS/chat and flagged via Salag offline checker. Screenshots attached.

Submit to: CICC Hotline 1326 / PNP-ACG (02) 8414-1560 / NTC kontrascam@ntc.gov.ph
'''.trim();
  }

  static const List<SpotterQuestion> spotterQuestions = [
    SpotterQuestion(
      id: 'q1',
      sender: '+63 917 482 1903',
      message:
          'GCash: Your wallet will be suspended in 24 hrs. Confirm ownership at gcash-help.xyz',
      isScam: true,
      reasonEn:
          'Fake ".xyz" domain pretending to be GCash plus 24-hour suspension panic. Official GCash is only gcash.com.',
      reasonTaglish:
          'Pekeng ".xyz" domain na nagpapanggap na GCash at may 24-oras na pananakot. Ang opisyal ay gcash.com lang.',
      clueTag: 'Fake domain',
    ),
    SpotterQuestion(
      id: 'q2',
      sender: 'GCash',
      message:
          'Your GCash authentication code is 619402. NEVER share this code with anyone, including GCash staff.',
      isScam: false,
      reasonEn:
          'Legitimate OTP notice! It gives you a code you requested, contains ZERO links, and explicitly warns you never to share it.',
      reasonTaglish:
          'Lehitimong OTP alert ito — walang link at malinaw na nagpapaalalang huwag itong ibigay kahit kanino.',
      clueTag: 'Legit OTP notice',
    ),
    SpotterQuestion(
      id: 'q3',
      sender: '+63 961 302 8814',
      message:
          'Ma, bagong number ko to nasira phone ko. Pwede pahiram muna P3,000 sa GCash emergency lang nasa clinic ako.',
      isScam: true,
      reasonEn:
          'Classic "new number" family impersonation scam. Always call your relative on their OLD number before sending money.',
      reasonTaglish:
          'Klasikong "bagong number" modus. Tawagan muna ang kamag-anak sa lumang number niya bago magpadala.',
      clueTag: 'Family impersonation',
    ),
    SpotterQuestion(
      id: 'q4',
      sender: 'BDO Alert',
      message:
          'You received PHP 1,850.00 via InstaPay. Check your updated balance directly on the official BDO Online app.',
      isScam: false,
      reasonEn:
          'Legit notification: no clickable link, no OTP ask, and directs you to open the official app yourself.',
      reasonTaglish:
          'Legit notification: walang link, walang hinihinging OTP, at pinapabukas mismo ang official BDO app.',
      clueTag: 'No link, no ask',
    ),
    SpotterQuestion(
      id: 'q5',
      sender: 'PHLPost-Info',
      message:
          'Your package cannot be delivered due to incomplete address. Pay P49 redelivery fee: phlpost-delivery.top/pay',
      isScam: true,
      reasonEn:
          'Lookalike ".top" website asking for a small P49 fee to steal your card/GCash credentials. Official PHLPost is phlpost.gov.ph.',
      reasonTaglish:
          'Pekeng ".top" site na humihingi ng P49 fee para makuha ang card/GCash mo. Ang opisyal ay phlpost.gov.ph.',
      clueTag: 'Parcel fee bait',
    ),
    SpotterQuestion(
      id: 'q6',
      sender: '+63 995 710 4429',
      message:
          'Hi! Hiring part-time WFH! Earn P2,000-P4,500 daily liking YouTube videos. Message HR on Telegram: t.me/hr_tasks_ph',
      isScam: true,
      reasonEn:
          'Task scam! They pay a tiny amount at first to build trust, then trap you into depositing huge "recharge" fees on Telegram.',
      reasonTaglish:
          'Task scam! Magbibigay muna ng maliit na bayad, tapos hihingan ka na ng malaking deposit sa Telegram.',
      clueTag: 'Task scam',
    ),
    SpotterQuestion(
      id: 'q7',
      sender: 'BPI',
      message:
          'For official advisories and branch schedules, visit https://www.bpi.com.ph or call the hotline on the back of your card.',
      isScam: false,
      reasonEn:
          'Uses the exact verified official domain (bpi.com.ph) with zero urgency threats or password requests.',
      reasonTaglish:
          'Eksaktong opisyal na domain (bpi.com.ph) ang gamit at walang pananakot o hinihinging OTP.',
      clueTag: 'Official domain',
    ),
    SpotterQuestion(
      id: 'q8',
      sender: 'DSWD-AYUDA',
      message:
          'CONGRATULATIONS! Napili ang number mo para sa P15,000 Cash Grant! I-claim now sa bit.ly/dswd-grant-ph at isend ang OTP.',
      isScam: true,
      reasonEn:
          'Prize/ayuda bait + hidden bit.ly link + OTP demand. Government agencies never distribute ayuda through bit.ly + OTP.',
      reasonTaglish:
          'Ayuda bait + nakatagong bit.ly link + humihingi ng OTP. Hindi nagpapadala ng ganito ang DSWD.',
      clueTag: 'Ayuda + OTP',
    ),
    SpotterQuestion(
      id: 'q9',
      sender: 'Ate Joy',
      message:
          'Nasa SM na ako, gusto mo ba ng milk tea? Pauwi na rin ako mga 6pm.',
      isScam: false,
      reasonEn:
          'Normal everyday family chat — no unknown-number claim, no money emergency, no shady link.',
      reasonTaglish:
          'Normal na chat ng pamilya — walang link, walang hingi ng pera o OTP.',
      clueTag: 'Normal chat',
    ),
    SpotterQuestion(
      id: 'q10',
      sender: '+63 928 119 0452',
      message:
          'LTO Final Warning: Unpaid traffic violation! Pay immediately within 12 hours to avoid warrant: lto-portal-ph.click',
      isScam: true,
      reasonEn:
          'Fake ".click" site impersonating LTO with fake warrant threat. Official LTO domain is lto.gov.ph.',
      reasonTaglish:
          'Pekeng ".click" site na nagpapanggap na LTO at nananakot ng warrant. Ang opisyal ay lto.gov.ph.',
      clueTag: 'Gov spoof',
    ),
    SpotterQuestion(
      id: 'q11',
      sender: '+63 905 643 2210',
      message:
          'Guaranteed profit! Doble ang pera mo sa loob ng 48 hours. Invest P5,000 balik P10,000 siguradong kita walang talo!',
      isScam: true,
      reasonEn:
          'No legal investment can guarantee 100% doubled money in 48 hours. Classic Ponzi/investment scam.',
      reasonTaglish:
          'Walang legal na investment na nakakagarantiya ng dobleng pera sa loob ng 48 oras.',
      clueTag: 'Investment doubling',
    ),
    SpotterQuestion(
      id: 'q12',
      sender: 'Barangay Hall',
      message:
          'Paalala: Free anti-rabies vaccination for pets tomorrow 8:00 AM - 12:00 NN at the Barangay Covered Court.',
      isScam: false,
      reasonEn:
          'Clean community announcement with zero links, zero fees, and zero requests for personal credentials.',
      reasonTaglish:
          'Simpleng anunsyo ng barangay na walang link, walang bayad, at walang hinihinging detalye.',
      clueTag: 'Community notice',
    ),
    SpotterQuestion(
      id: 'q13',
      sender: 'Messenger Video · "Tito Jun"',
      message:
          '[Video call — face edges flicker, audio lags] "Pamangkin, emergency nasa airport ako! Paki-GCash muna P15,000 sa 0917-552-8831, bayaran ko mamaya."',
      isScam: true,
      reasonEn:
          'Video-call deepfake scam: flickering face edges, rushed emergency, and an unknown GCash number. Ask them to wave a hand across their face and call their old saved number.',
      reasonTaglish:
          'Video-call deepfake scam: kumukurap ang gilid ng mukha, nagmamadaling emergency, at bagong GCash number. Ipawagayway ang kamay sa mukha at tumawag sa lumang number.',
      clueTag: 'Video deepfake',
    ),
    SpotterQuestion(
      id: 'q14',
      sender: '+63 945 812 3309',
      message:
          'LBC Delivery: Hindi ma-deliver ang parcel mo. I-download at i-install ang LBC_Track_v2.apk para ma-update ang address: lbc-apk-track.top/LBC_Track_v2.apk',
      isScam: true,
      reasonEn:
          'Malicious `.apk` sideloading trap! Couriers never send `.apk` installers by SMS — these fake apps abuse Accessibility access to steal your OTPs silently.',
      reasonTaglish:
          'Delikadong `.apk` scam! Hindi nagpapadala ng `.apk` installer ang courier — ninanakaw ng pekeng app na ito ang SMS OTP mo.',
      clueTag: 'Malicious .apk',
    ),
    SpotterQuestion(
      id: 'q15',
      sender: 'Marketplace Buyer',
      message:
          'Boss bayad na ako P8,500 via GCash! Ito screenshot ng Express Send receipt. Nagmamadali yung rider sa labas, pa-release na ng item kahit delay pa sa balance mo.',
      isScam: true,
      reasonEn:
          'Fake GCash receipt scam! Scammers edit Express Send screenshots and rush item pickup before you check your actual in-app GCash balance.',
      reasonTaglish:
          'Pekeng resibo ng GCash! In-edit lang ang screenshot at minamadali ka bago mo ma-check ang totoong balance sa GCash app mo.',
      clueTag: 'Fake receipt',
    ),
    SpotterQuestion(
      id: 'q16',
      sender: 'Ate Mylene (Saved)',
      message:
          'Confirmed sa BPI app ko na pumasok na yung P1,200 sa balance. Tumawag ka na lang muna bago tayo magpadala para sa groceries ni Mama.',
      isScam: false,
      reasonEn:
          'Legit everyday family chat confirming a real in-app balance update and calling back to verify — zero links, zero `.apk`, and zero rush.',
      reasonTaglish:
          'Ligtas na chat mula sa naka-save na kapamilya na nag-confirm sa totoong app balance at tatawag muna — walang link, walang `.apk`, at walang pamimilit.',
      clueTag: 'Verified in-app',
    ),
  ];

  static const List<VerifiedInstitution> verifiedDirectory = [
    VerifiedInstitution(
      name: 'GCash',
      category: 'E-Wallet',
      officialDomain: 'gcash.com',
      hotline: '2882 (Globe/TM)',
      dialNumber: '2882',
      commonFakeExample: 'gcash-verify.xyz',
      iconName: 'wallet',
    ),
    VerifiedInstitution(
      name: 'Maya',
      category: 'E-Wallet',
      officialDomain: 'maya.ph',
      hotline: '(02) 8845-7788',
      dialNumber: '0288457788',
      commonFakeExample: 'maya-promo.top',
      iconName: 'wallet',
    ),
    VerifiedInstitution(
      name: 'BDO Unibank',
      category: 'Bank',
      officialDomain: 'bdo.com.ph',
      hotline: '(02) 8631-8000',
      dialNumber: '0286318000',
      commonFakeExample: 'bdo-online-verify.click',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'BPI',
      category: 'Bank',
      officialDomain: 'bpi.com.ph',
      hotline: '(02) 889-10000',
      dialNumber: '0288910000',
      commonFakeExample: 'bpi-alert-secure.xyz',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'UnionBank',
      category: 'Bank',
      officialDomain: 'unionbankph.com',
      hotline: '(02) 8841-8600',
      dialNumber: '0288418600',
      commonFakeExample: 'unionbank-ph.top',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'GoTyme Bank',
      category: 'Bank',
      officialDomain: 'gotyme.com.ph',
      hotline: '#468888',
      dialNumber: '*468888',
      commonFakeExample: 'gotyme-reward.online',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'SeaBank PH',
      category: 'Bank',
      officialDomain: 'seabank.ph',
      hotline: '(02) 8891-7927',
      dialNumber: '0288917927',
      commonFakeExample: 'seabank-claim.xyz',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'Metrobank',
      category: 'Bank',
      officialDomain: 'metrobank.com.ph',
      hotline: '(02) 88-700-700',
      dialNumber: '0288700700',
      commonFakeExample: 'metrobank-update.info',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'LandBank',
      category: 'Bank',
      officialDomain: 'landbank.com',
      hotline: '(02) 8405-7000',
      dialNumber: '0284057000',
      commonFakeExample: 'landbank-verify.site',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'PHLPost',
      category: 'Courier',
      officialDomain: 'phlpost.gov.ph',
      hotline: '(02) 8288-7678',
      dialNumber: '0282887678',
      commonFakeExample: 'phlpost-track.top',
      iconName: 'package',
    ),
    VerifiedInstitution(
      name: 'J&T Express',
      category: 'Courier',
      officialDomain: 'jtexpress.ph',
      hotline: '(02) 8911-1888',
      dialNumber: '0289111888',
      commonFakeExample: 'jnt-delivery-fee.xyz',
      iconName: 'package',
    ),
    VerifiedInstitution(
      name: 'LBC Express',
      category: 'Courier',
      officialDomain: 'lbcexpress.com',
      hotline: '(02) 8858-5999',
      dialNumber: '0288585999',
      commonFakeExample: 'lbc-parcel-pay.shop',
      iconName: 'package',
    ),
    VerifiedInstitution(
      name: 'LTO Philippines',
      category: 'Gov',
      officialDomain: 'lto.gov.ph',
      hotline: '1342',
      dialNumber: '1342',
      commonFakeExample: 'lto-violation.click',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'SSS',
      category: 'Gov',
      officialDomain: 'sss.gov.ph',
      hotline: '1455',
      dialNumber: '1455',
      commonFakeExample: 'sss-benefit-claim.xyz',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'DSWD',
      category: 'Gov',
      officialDomain: 'dswd.gov.ph',
      hotline: '(02) 8931-8101',
      dialNumber: '0289318101',
      commonFakeExample: 'dswd-ayuda-claim.top',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'Shopee PH',
      category: 'Shopping',
      officialDomain: 'shopee.ph',
      hotline: '(02) 8880-5200',
      dialNumber: '0288805200',
      commonFakeExample: 'shopee-winner.vip',
      iconName: 'gift',
    ),
  ];
}
