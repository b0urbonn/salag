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
    this.reportFields = const <String>[],
    this.reportSubmitTo =
        'CICC Hotline 1326 / PNP-ACG (02) 8414-1560 / NBI Cybercrime (02) 8523-8231 / NTC 1682',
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
  final List<String> reportFields;
  final String reportSubmitTo;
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

  /// Number of questions dealt per Scam Spotter round.
  static const int spotterRoundLength = 10;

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
      reportFields: [
        'Affected Bank / E-Wallet: [GCash / Maya / Bank name]',
        'Unauthorized Amount (if any): PHP [Enter amount or 0]',
        'Transaction Ref No.: [Enter ref number if any]',
      ],
      reportSubmitTo:
          'CICC Hotline 1326 / Bank or E-Wallet Fraud Desk / PNP-ACG (02) 8414-1560',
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
      reportFields: [
        'Recipient Account / Mobile No.: [Enter scammer account/number]',
        'Amount Sent: PHP [Enter exact amount]',
        'Transaction Ref No. & Time: [Enter ref no. and exact time]',
      ],
      reportSubmitTo:
          'GCash 2882 / Maya (02) 8845-7788 / Bank Fraud Desk / CICC 1326 / PNP-ACG (02) 8414-1560',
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
      reportFields: [
        'Brand Impersonated: [GCash / BDO / Courier / Gov / Other]',
        'Personal Info Entered: None (closed tab immediately)',
      ],
      reportSubmitTo:
          'NTC Hotline 1682 (kontrascam@ntc.gov.ph) / CICC Hotline 1326',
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
      reportFields: [
        'APK File / App Name: [Enter filename or app name]',
        'Permissions Granted: [Accessibility / SMS / Device Admin]',
        'Unauthorized Transfers (if any): PHP [Enter amount or 0]',
      ],
      reportSubmitTo:
          'PNP-ACG (02) 8414-1560 / CICC Hotline 1326 / NBI Cybercrime (02) 8523-8231',
    ),
    RescueScenario(
      id: 'remote_access',
      iconName: 'wifi-off',
      titleEn: 'Gave Remote Access (AnyDesk / Screen-Share)',
      titleTaglish: 'Nagbigay ng Remote Access (AnyDesk / Screen-Share)',
      subtitleEn: 'Cut internet now so scammers lose control of your screen',
      subtitleTaglish: 'I-off AGAD ang internet para maputol ang kontrol nila',
      urgencyEn: 'CRITICAL — CUT INTERNET NOW',
      urgencyTaglish: 'KRITIKAL — I-OFF ANG INTERNET',
      stepsEn: [
        'Disconnect Wi-Fi and Mobile Data IMMEDIATELY (turn ON Airplane Mode) to kill the remote session.',
        'Force-stop and uninstall AnyDesk, TeamViewer, QuickSupport, or any screen-share app they requested.',
        'Check Settings → Accessibility & Device Admin Apps and revoke permissions for unfamiliar apps.',
        'On a DIFFERENT clean device, change your banking, GCash/Maya, and email passwords & MPIN right now.',
        'Lock your debit/credit cards inside your bank app and call your bank, GCash (2882), or Maya fraud desk.',
        'Preserve caller numbers, AnyDesk IDs, and transaction screenshots, then report to CICC Hotline 1326.',
      ],
      stepsTaglish: [
        'I-disconnect AGAD ang Wi-Fi at Mobile Data (i-on ang Airplane Mode) para maputol ang remote session.',
        'I-force-stop at i-uninstall ang AnyDesk, TeamViewer, QuickSupport, o anumang remote app na pina-install nila.',
        'I-check ang Settings → Accessibility at Device Admin Apps — tanggalin ang access ng hindi kilalang app.',
        'Gamit ang IBANG malinis na device, palitan AGAD ang password at MPIN ng bangko, GCash/Maya, at email mo.',
        'I-lock ang cards sa loob ng official bank app at tawagan agad ang bank, GCash (2882), o Maya fraud desk.',
        'I-screenshot ang caller number, AnyDesk ID, at transactions, tapos i-report sa CICC Hotline 1326.',
      ],
      quickDialLabel: 'Call CICC 24/7 (1326)',
      quickDialNumber: '1326',
      reportCategory: 'Remote Access Takeover (AnyDesk / Screen-Share)',
      reportFields: [
        'Remote App Used: [AnyDesk / TeamViewer / Screen-Share]',
        'Scammer Caller Number / Impersonated Bank: [Enter details]',
        'Affected Accounts & Unauthorized Amount: PHP [Enter amount or 0]',
        'Transaction Ref No.: [Enter ref number if any]',
      ],
      reportSubmitTo:
          'CICC Hotline 1326 / Bank or E-Wallet Fraud Desk / PNP-ACG (02) 8414-1560 / NBI Cybercrime (02) 8523-8231',
    ),
    RescueScenario(
      id: 'shared_id_kyc',
      iconName: 'scan-face',
      titleEn: 'Shared Valid ID, Selfie, or KYC Details',
      titleTaglish: 'Naibigay ang Valid ID, Selfie, o KYC Details',
      subtitleEn: 'Guard against SIM-swap, fake loans & identity theft',
      subtitleTaglish: 'Bantayan laban sa SIM-swap, pekeng loan at identity theft',
      urgencyEn: 'HIGH — PROTECT YOUR IDENTITY',
      urgencyTaglish: 'MATAAS — PROTEKTAHAN ANG IDENTITY',
      stepsEn: [
        'Screenshot the entire chat, scammer profile/number, and list every ID or selfie you sent.',
        'Alert your bank and e-wallet fraud desk so they can flag SIM-swap, account recovery, or unauthorized loan openings.',
        'Enable a SIM PIN in Phone Settings (Security → SIM Card Lock) and alert your telco against unauthorized SIM replacement.',
        'Monitor your SMS and email daily for unexpected OTPs, credit applications, or e-wallet loan alerts.',
        'File an identity-theft blotter with PNP-ACG or NBI Cybercrime as official proof in case fake loans are opened under your name.',
        'If your personal data or ID photo is leaked or abused, file a complaint with NPC (privacy.gov.ph) and report to CICC 1326.',
      ],
      stepsTaglish: [
        'I-screenshot ang buong usapan, account/number ng scammer, at ilista kung anong mga ID o selfie ang naipadala.',
        'Abisuhan agad ang fraud desk ng bangko at e-wallet mo para ma-flag laban sa SIM-swap o pekeng loan/account.',
        'Mag-set ng SIM PIN sa Phone Settings (Security → SIM Card Lock) at bantayan ang signal laban sa SIM-swap.',
        'Bantayan araw-araw ang SMS at email para sa hindi inaasahang OTP o loan alerts.',
        'Magpa-blotter ng identity theft sa PNP-ACG o NBI Cybercrime bilang opisyal na patunay kung gamitin ang ID mo sa pekeng loan.',
        'Kung inabuso o ni-leak ang ID/data mo, mag-file ng complaint sa NPC (privacy.gov.ph) at i-report sa CICC 1326.',
      ],
      quickDialLabel: 'Call NBI Cybercrime',
      quickDialNumber: '0285238231',
      reportCategory: 'Identity Theft / Compromised Valid ID & KYC',
      reportFields: [
        'ID Type(s) Exposed: [PhilSys / Passport / Driver\'s License / UMID / Other]',
        'Selfie / Liveness Video Sent: [Yes / No]',
        'Platform & Scammer Handle: [Messenger / Telegram / Job Portal / Website]',
      ],
      reportSubmitTo:
          'NBI Cybercrime (02) 8523-8231 / PNP-ACG (02) 8414-1560 / NPC (privacy.gov.ph) / CICC Hotline 1326',
    ),
    RescueScenario(
      id: 'fb_hacked',
      iconName: 'user-x',
      titleEn: 'Facebook / Messenger Account Hacked',
      titleTaglish: 'Na-hack ang Facebook o Messenger Ko',
      subtitleEn: 'Warn family before scammers borrow money in your name',
      subtitleTaglish: 'Balaan agad ang pamilya bago manghiram ng pera ang scammer',
      urgencyEn: 'URGENT — WARN FAMILY FIRST',
      urgencyTaglish: 'URGENT — BALAAN ANG PAMILYA',
      stepsEn: [
        'Warn family, friends, and work GCs IMMEDIATELY via SMS or phone call: "Do NOT send money to my Messenger!" (classic emergency/borrow modus).',
        'On a trusted clean device, open facebook.com/hacked directly in your browser to begin official account recovery.',
        'Go to Meta Accounts Center → Password & Security → Where you\'re logged in, and revoke ALL unknown active sessions.',
        'Remove unfamiliar linked email addresses, phone numbers, or connected apps, then set a new unique password.',
        'Turn ON app-based Two-Factor Authentication (2FA) using an Authenticator app and save backup codes offline.',
        'Ask friends to report impersonation messages in Messenger, and report any money sent to scammers to CICC Hotline 1326.',
      ],
      stepsTaglish: [
        'Balaan AGAD ang pamilya, kaibigan, at work GC sa SMS o tawag: "Huwag magpadala ng pera sa Messenger ko!" (klasikong hiniram/na-aksidente modus).',
        'Gamit ang trusted device, pumunta mismo sa facebook.com/hacked sa browser para ma-recover ang account.',
        'Sa Meta Accounts Center → Password & Security → Where you\'re logged in, i-log out LAHAT ng hindi kilalang device.',
        'Tanggalin ang hindi kilalang linked email, phone number, o apps at magpalit ng bago at kakaibang password.',
        'I-on ang app-based 2FA (Authenticator app) at itabi offline ang recovery codes mo.',
        'Magpa-report sa mga kaibigan ng impersonation chat, at i-report sa CICC 1326 kung may nabiktima nang nagpadala ng pera.',
      ],
      quickDialLabel: 'Call CICC 24/7 (1326)',
      quickDialNumber: '1326',
      reportCategory: 'Hacked Social Media / Messenger Impersonation',
      reportFields: [
        'Hacked Profile URL / Name: [Enter Facebook profile URL]',
        'GCash / Bank Numbers Sent by Hacker: [Enter numbers if reported by friends]',
        'Friends/Family Affected: [None / Enter details]',
      ],
      reportSubmitTo:
          'facebook.com/hacked / CICC Hotline 1326 / PNP-ACG (02) 8414-1560',
    ),
    RescueScenario(
      id: 'ola_harassment',
      iconName: 'alert-triangle',
      titleEn: 'OLA Debt-Shaming or Sextortion Threats',
      titleTaglish: 'OLA Harassment, Debt-Shaming, o Sextortion',
      subtitleEn: 'Do not pay ransom — revoke app access & report threats',
      subtitleTaglish: 'Huwag magbayad ng ransom — tanggalin ang access at i-report',
      urgencyEn: 'HIGH — DO NOT PAY RANSOM',
      urgencyTaglish: 'MATAAS — HUWAG MAGBAYAD',
      stepsEn: [
        'DO NOT pay ransom/extortion demands or send more photos, IDs, or money — paying never stops threats and invites repeat demands.',
        'Save full evidence: screenshot every threat, harassing caller/SMS number, OLA app name, social profile, and payment account.',
        'Revoke Contacts, SMS, Call Log, Camera, and Storage permissions in Settings → Apps, then uninstall the predatory OLA app.',
        'Tighten Facebook/Instagram privacy (lock profile, hide friends list) and calmly warn close family or HR if an OLA threatens contact blasting.',
        'Report abusive or unregistered OLAs to SEC (cgfd_flcd@sec.gov.ph) and unauthorized contact harvesting to NPC (privacy.gov.ph) under RA 10173.',
        'For sextortion, death threats, or leaked private media (RA 9995 / RA 10175), report immediately to PNP-ACG, NBI Cybercrime, and CICC 1326.',
      ],
      stepsTaglish: [
        'HUWAG magbayad ng ransom o magpadala pa ng litrato o pera — hindi hihinto ang pananakot kahit magbayad ka.',
        'I-save lahat ng ebidensya: screenshot ng banta, caller/SMS numbers, pangalan ng OLA app, account, at payment details.',
        'Tanggalin agad ang Contacts, SMS, Call Log, at Storage permissions sa Settings → Apps, tapos i-uninstall ang OLA app.',
        'I-lock ang privacy ng Facebook/Instagram mo at abisuhan nang mahinahon ang malalapit na kapamilya o HR kung may banta sa contacts.',
        'I-report ang abusado o hindi rehistradong OLA sa SEC (cgfd_flcd@sec.gov.ph) at sa NPC (privacy.gov.ph) para sa Data Privacy violation.',
        'Para sa sextortion o banta ng pag-leak ng pribadong larawan (RA 9995 / RA 10175), i-report agad sa PNP-ACG, NBI Cybercrime, at CICC 1326.',
      ],
      quickDialLabel: 'Call PNP-ACG Hotline',
      quickDialNumber: '0284141560',
      reportCategory:
          'Predatory OLA Debt-Shaming / Sextortion (RA 10173 / RA 9995 / RA 10175)',
      reportFields: [
        'OLA App Name / Extortionist Handle: [Enter app name or account]',
        'Harassing Numbers Used: [List phone numbers]',
        'Payment Account Demanded: [GCash / Bank account demanded]',
        'Nature of Threats: [Contact blasting / Debt-shaming / Sextortion]',
      ],
      reportSubmitTo:
          'SEC (cgfd_flcd@sec.gov.ph) / NPC (privacy.gov.ph) / CICC 1326 / PNP-ACG (02) 8414-1560 / NBI Cybercrime (02) 8523-8231',
    ),
    RescueScenario(
      id: 'wrong_send_mule',
      iconName: 'shield-alert',
      titleEn: 'Received "Wrong Send" GCash / Bank Money',
      titleTaglish: 'May Nag-"Wrong Send" sa GCash o Bank Ko',
      subtitleEn: 'Avoid becoming a money mule under AFASA (RA 12010)',
      subtitleTaglish: 'Iwasang maging money mule sa ilalim ng AFASA (RA 12010)',
      urgencyEn: 'HIGH — DO NOT FORWARD FUNDS',
      urgencyTaglish: 'MATAAS — HUWAG IPASA SA IBA',
      stepsEn: [
        'DO NOT send the money back to a DIFFERENT mobile number or third-party bank account — scammers turn victims into unwitting money mules under AFASA (RA 12010).',
        'Open your official GCash, Maya, or Bank app directly to verify if real funds arrived (many "wrong send" messages use edited screenshots).',
        'Keep any unexpected funds completely UNTOUCHED in your account — do not spend, cash out, or forward them.',
        'Contact ONLY official GCash (2882 / Help Center), Maya ((02) 8845-7788), or your bank\'s fraud desk to request an official reversal.',
        'Screenshot the incoming transaction reference number, the caller\'s number, and every chat pressuring you to transfer elsewhere.',
      ],
      stepsTaglish: [
        'HUWAG ibalik ang pera sa IBANG mobile number o third-party account — ginagawang money mule ang biktima sa ilalim ng AFASA (RA 12010)!',
        'Buksan mismo ang official GCash, Maya, o Bank app para tiyakin kung may totoong pumasok na pondo (madalas edited screenshot lang).',
        'Hayaang NAKATABI at HUWAG galawin, gastusin, o ipasa ang hindi inaasahang pondo.',
        'Makipag-ugnayan LANG sa official GCash (2882), Maya ((02) 8845-7788), o bank fraud desk para sa opisyal na reversal.',
        'I-screenshot ang reference number ng transaksyon, number ng tumawag, at mga mensaheng nagmamadali sa iyong mag-transfer.',
      ],
      quickDialLabel: 'Call GCash Help (2882)',
      quickDialNumber: '2882',
      reportCategory:
          'Suspicious "Wrong Send" / Suspected Money Mule Trap (AFASA RA 12010)',
      reportFields: [
        'Incoming Amount & Ref No.: PHP [Enter amount] / Ref [Enter ref no.]',
        'Sender Account / Number: [Enter original sender if visible]',
        'Third-Party Number Requested by Caller: [Enter number they asked you to send to]',
      ],
      reportSubmitTo:
          'Official GCash 2882 / Maya (02) 8845-7788 / Your Bank Fraud Desk / CICC Hotline 1326',
    ),
    RescueScenario(
      id: 'crypto_drained',
      iconName: 'key',
      titleEn: 'Crypto Wallet Drained / Shared Seed Phrase',
      titleTaglish: 'Na-drain ang Crypto Wallet o Naibigay ang Seed Phrase',
      subtitleEn: 'Wallet is permanently burned — stop sweeper bot losses',
      subtitleTaglish: 'Permanenteng compromised ang wallet — pigilan ang sweeper bot',
      urgencyEn: 'CRITICAL — DO NOT ADD GAS',
      urgencyTaglish: 'KRITIKAL — HUWAG MAG-DEPOSIT',
      stepsEn: [
        'Assume the compromised seed phrase / private key is PERMANENTLY burned — never reuse that wallet or recovery phrase.',
        'NEVER deposit more gas (ETH, SOL, BNB, MATIC) into a compromised wallet — automated sweeper bots drain new deposits in seconds.',
        'Move any untouched funds on unaffected wallets/exchanges to a brand-new hardware or fresh wallet with a new offline seed phrase.',
        'If only a malicious token approval was signed (not your seed phrase), revoke allowances carefully via revoke.cash from a clean session.',
        'Preserve all transaction hashes (txid), attacker wallet addresses, phishing URLs, and chat screenshots as blockchain proof.',
        'Report to CICC Hotline 1326, PNP-ACG, and NBI Cybercrime — and notify exchanges (e.g., Binance/Coins.ph) if stolen funds landed there.',
      ],
      stepsTaglish: [
        'Ituring na PERMANENTENG compromised ang naibigay na seed phrase — huwag na kailanman gamitin ulit ang wallet na iyon.',
        'HUWAG mag-deposit pa ng gas (ETH/SOL/BNB/MATIC) sa compromised wallet — agad itong kukunin ng automated sweeper bots.',
        'Ilipat ang natitirang ligtas na pondo sa bagong hardware wallet o fresh wallet na may bagong offline seed phrase.',
        'Kung malicious smart-contract approval lang ang na-sign (hindi seed phrase), i-revoke ito nang maingat sa revoke.cash sa malinis na session.',
        'I-save lahat ng transaction hash (txid), wallet address ng scammer, phishing URL, at chat screenshots.',
        'I-report sa CICC 1326, PNP-ACG, at NBI Cybercrime, at abisuhan ang exchange (tulad ng Binance/Coins.ph) kung doon napunta ang pondo.',
      ],
      quickDialLabel: 'Call CICC 24/7 (1326)',
      quickDialNumber: '1326',
      reportCategory: 'Crypto Wallet Drained / Compromised Seed Phrase',
      reportFields: [
        'Compromised Wallet Address: [Enter your affected address]',
        'Attacker Destination Address: [Enter scammer wallet address]',
        'Transaction Hash(es) / TxID: [Paste txid(s)]',
        'Chain / Token & Estimated Loss: [e.g., ETH / USDT / SOL + PHP value]',
      ],
      reportSubmitTo:
          'CICC Hotline 1326 / PNP-ACG (02) 8414-1560 / NBI Cybercrime (02) 8523-8231',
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
    final extraLines = scenario.reportFields.isEmpty
        ? 'Amount Lost (if any): PHP [Enter amount or 0]\nTransaction Ref No.: [Enter ref number if any]'
        : scenario.reportFields.join('\n');
    return '''
GUARDIA — CYBERCRIME REPORT SUMMARY
Date: $date
Incident Type: ${scenario.reportCategory}
Sender Number/Name: [Enter scammer number or handle]
$linkLine
$extraLines
Notes: Flagged via Guardia offline emergency rescue kit. Screenshots & proof attached.

Submit to: ${scenario.reportSubmitTo}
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
    SpotterQuestion(
      id: 'q17',
      sender: '+63 962 418 7730',
      message:
          'FREE 100 BONUS! Unli Scatter JILI Super Ace slots — instant GCash cashout! Register VIP now: jili-scatter-ph.vip/bonus',
      isScam: true,
      reasonEn:
          'Unsolicited "Unli Scatter / JILI" gambling SMS blast on a fake ".vip" link. Illegal gambling blasts harvest GCash credentials and drain wallets. Report to NTC 1682 or PAGCOR.',
      reasonTaglish:
          'Ilegal na "Unli Scatter / JILI" gambling SMS na may pekeng ".vip" link. Madalas itong magnakaw ng GCash login at balance. I-report sa NTC 1682 o PAGCOR.',
      clueTag: 'Gambling spam',
    ),
    SpotterQuestion(
      id: 'q18',
      sender: 'VIP-BONUS',
      message:
          'CONGRATULATIONS! Claim your ₱8,888 GCash cashback reward today before midnight: https://h92hk2hek.com/vip',
      isScam: true,
      reasonEn:
          'Random gibberish burner domain ("h92hk2hek.com") paired with surprise GCash reward bait. Scammers spin up random disposable domains daily to slip past SMS filters.',
      reasonTaglish:
          'Random na gibberish burner domain ("h92hk2hek.com") na may pain na ₱8,888 GCash reward. Gumagawa ng random domains araw-araw ang mga scammer para makalusot sa filter.',
      clueTag: 'Burner domain',
    ),
    SpotterQuestion(
      id: 'q19',
      sender: 'EASYTRIP-PH',
      message:
          'Easytrip RFID Alert: Your account has an unpaid ₱65 toll balance and will be deactivated in 12 hrs. Settle now: easytrip-rfid-pay.top/settle',
      isScam: true,
      reasonEn:
          'Fake ".top" site impersonating Easytrip with a small ₱65 toll scare to steal your card number and OTP. Official Easytrip lives only at easytrip.ph or MPT DriveHub.',
      reasonTaglish:
          'Pekeng ".top" site na nagpapanggap na Easytrip para kunin ang card at OTP mo gamit ang maliit na ₱65 toll balance. Ang opisyal ay easytrip.ph o MPT DriveHub lang.',
      clueTag: 'RFID smishing',
    ),
    SpotterQuestion(
      id: 'q20',
      sender: '+63 956 204 9918',
      message:
          'Sir pasensya na, na-wrong send po ako ng ₱4,500 sa GCash niyo! Emergency pambili gamot, paki-balik po agad sa isa kong number 0917-881-4022. Ito screenshot.',
      isScam: true,
      reasonEn:
          'Classic GCash "wrong send" refund trap! Scammers use edited screenshots or stolen funds and pressure you to transfer to a DIFFERENT number. Check your real balance and let GCash Help Center handle disputes.',
      reasonTaglish:
          'Klasikong GCash "wrong send" trap! Pekeng resibo o nakaw na pondo ang gamit, tapos pinapabalik sa IBANG number. I-check ang totoong balance at ipa-handle sa GCash Help Center.',
      clueTag: 'Wrong-send trap',
    ),
    SpotterQuestion(
      id: 'q21',
      sender: '+63 975 319 6042',
      message:
          'UNLI SCATTER JILI BONUS! Claim ₱200 free credits + instant GCash cashout now: https://k83mn4xqp.xyz/jili',
      isScam: true,
      reasonEn:
          'Illegal scatter/JILI gambling promo paired with a random gibberish burner domain ("k83mn4xqp.xyz"). These links harvest GCash credentials and drain wallets.',
      reasonTaglish:
          'Ilegal na scatter/JILI gambling promo na may random gibberish domain ("k83mn4xqp.xyz"). Ninanakaw nito ang GCash login at balance mo.',
      clueTag: 'Scatter + burner URL',
    ),
    SpotterQuestion(
      id: 'q22',
      sender: 'GCash',
      message:
          'GCash Advisory: Your 4,250 GRewards points expire tonight! Redeem cash voucher now: https://gcash-grewards-ph.top/claim',
      isScam: true,
      reasonEn:
          'IMSI-catcher spoof! Fake cell towers can inject phishing links right inside your real "GCash" SMS thread. Official GCash never sends clickable claim links or ".top" domains.',
      reasonTaglish:
          'IMSI-catcher spoof! Kaya ng pekeng cell tower magpasok ng phishing link sa loob mismo ng totoong "GCash" thread. Hindi nagpapadala ang GCash ng clickable claim link o ".top" domain.',
      clueTag: 'IMSI-catcher spoof',
    ),
    SpotterQuestion(
      id: 'q23',
      sender: 'GCash',
      message:
          'Your GCash OTP is 748291 to pay PHP 420.00 at Mercury Drug. Valid for 5 mins. NEVER share this code with anyone.',
      isScam: false,
      reasonEn:
          'Legitimate transaction OTP: matches a payment you triggered, contains zero clickable links, and explicitly warns you never to share the code.',
      reasonTaglish:
          'Lehitimong transaction OTP: tugma sa binabayaran mo, walang anumang link, at malinaw na nagpapaalalang huwag itong ibigay kahit kanino.',
      clueTag: 'Legit OTP · no link',
    ),
    SpotterQuestion(
      id: 'q24',
      sender: 'AUTOSWEEP',
      message:
          'Autosweep RFID: Unpaid Skyway toll of ₱88 detected. Settle within 6 hrs to avoid plate suspension: https://autosweep-pay-ph.click',
      isScam: true,
      reasonEn:
          'Fake ".click" site impersonating Autosweep RFID using a small ₱88 fee and 6-hour panic to steal card/OTP details. Official Autosweep is autosweeprfid.com only.',
      reasonTaglish:
          'Pekeng ".click" site na nagpapanggap na Autosweep RFID gamit ang maliit na ₱88 fee para makuha ang card at OTP mo. Ang opisyal ay autosweeprfid.com lang.',
      clueTag: 'Fake RFID link',
    ),
    SpotterQuestion(
      id: 'q25',
      sender: 'EASYTRIP',
      message:
          'Easytrip Notice: Your RFID account ending in 8421 passed NLEX Balintawak (PHP 79.00). Remaining balance: PHP 642.00. Manage anytime in MPT DriveHub.',
      isScam: false,
      reasonEn:
          'Legitimate RFID toll notice: contains zero clickable links, zero payment threats, and tells you to manage your balance directly inside MPT DriveHub.',
      reasonTaglish:
          'Lehitimong RFID toll notice: walang clickable link, walang pananakot, at sa opisyal na MPT DriveHub app ka lang pinapa-check.',
      clueTag: 'Legit toll receipt',
    ),
    SpotterQuestion(
      id: 'q26',
      sender: '+63 917 840 2291',
      message:
          'BPI Fraud Officer here as discussed on our call: Install AnyDesk from Play Store and text me the 9-digit address so we can reverse the ₱28,000 charge.',
      isScam: true,
      reasonEn:
          'Remote-access bank fraud trap! No real bank officer will EVER ask you to install AnyDesk or share your screen — once connected, they read your OTPs and drain your account.',
      reasonTaglish:
          'Remote-access bank scam! Walang totoong bank officer na magpapa-install ng AnyDesk o screen-share — kapag naka-connect, makikita nila ang OTP at masisimot ang account mo.',
      clueTag: 'AnyDesk remote trap',
    ),
    SpotterQuestion(
      id: 'q27',
      sender: '+63 951 602 7784',
      message:
          'FINAL WARNING from SwiftPeso OLA: Pay ₱9,800 within 2 hours or we will post your selfie & ID on Facebook and text all 142 contacts in your phonebook!',
      isScam: true,
      reasonEn:
          'Illegal predatory OLA debt-shaming harassment! Threatening to blast your contacts violates the Data Privacy Act (RA 10173) and SEC MC 18. Revoke app permissions and report to SEC, NPC, and PNP-ACG.',
      reasonTaglish:
          'Ilegal na OLA debt-shaming harassment! Labag ito sa Data Privacy Act (RA 10173) at SEC MC 18. Tanggalin ang app permissions at i-report sa SEC, NPC, at PNP-ACG.',
      clueTag: 'Predatory OLA threat',
    ),
    SpotterQuestion(
      id: 'q28',
      sender: '+63 927 415 3390',
      message:
          'Maam na-wrong send po ako ng ₱6,000 sa GCash niyo! Pambayad tuition ng anak ko, paki-transfer po agad sa number ng asawa ko 0998-741-5502.',
      isScam: true,
      reasonEn:
          'Money mule / wrong-send trap! Forwarding unexpected money to a DIFFERENT number can make you liable as an unwitting mule under AFASA (RA 12010). Leave funds untouched and call GCash 2882.',
      reasonTaglish:
          'Money mule / wrong-send trap! Ang pagpapasa ng maling padala sa IBANG number ay puwedeng maging kaso sa ilalim ng AFASA (RA 12010). Huwag galawin ang pera at i-report sa GCash 2882.',
      clueTag: 'Money mule trap',
    ),
    SpotterQuestion(
      id: 'q29',
      sender: 'eTravel-PH',
      message:
          'eTravel Clearance Required: Pay ₱3,800 mandatory airport QR processing fee before departure at https://etravel-ph-clearance.vip',
      isScam: true,
      reasonEn:
          'Fake paid eTravel portal on a ".vip" domain! Official Philippine eTravel QR registration at etravel.gov.ph (or eGovPH app) is ALWAYS 100% FREE.',
      reasonTaglish:
          'Pekeng eTravel site sa ".vip" domain na naniningil ng ₱3,800! Ang opisyal na eTravel QR sa etravel.gov.ph o eGovPH app ay LAGING 100% LIBRE.',
      clueTag: 'Fake paid eTravel',
    ),
    SpotterQuestion(
      id: 'q30',
      sender: 'Cebu Pacific',
      message:
          'Flight reminder: Register your free Philippine eTravel QR within 72 hours before departure only at https://etravel.gov.ph or the eGovPH app. Registration is 100% free.',
      isScam: false,
      reasonEn:
          'Legitimate travel reminder pointing exclusively to the verified official .gov.ph portal (etravel.gov.ph) and clearly reminding you that registration is free.',
      reasonTaglish:
          'Lehitimong paalala sa biyahe na direkta sa opisyal na .gov.ph site (etravel.gov.ph) at malinaw na nagsasabing 100% libre ito.',
      clueTag: 'Official .gov.ph',
    ),
    SpotterQuestion(
      id: 'q31',
      sender: 'FB Marketplace · Mark',
      message:
          'Boss binayaran ko na yung laptop via Lalamove Buyer Protection! I-click mo lang tong link at mag-deposit ng ₱1,500 refundable rider insurance: lalamove-escrow-ph.xyz',
      isScam: true,
      reasonEn:
          'FB Marketplace fake buyer escrow scam! Couriers like Lalamove and Grab do NOT ask sellers to deposit "rider insurance" on a ".xyz" link to claim a buyer\'s payment.',
      reasonTaglish:
          'FB Marketplace fake buyer scam! Hindi humihingi ang Lalamove o Grab ng "rider insurance" deposit sa ".xyz" link para makuha ng seller ang bayad.',
      clueTag: 'Fake buyer escrow',
    ),
    SpotterQuestion(
      id: 'q32',
      sender: 'LBC Express',
      message:
          'LBC Update: Your shipment #1849203814 is out for delivery today. Track status anytime at https://www.lbcexpress.com. No extra SMS link payment required.',
      isScam: false,
      reasonEn:
          'Legitimate courier alert: uses the exact official domain (lbcexpress.com), asks for zero fees or OTPs, and includes no pressure tactics.',
      reasonTaglish:
          'Lehitimong courier update: eksaktong opisyal na domain (lbcexpress.com) ang gamit, walang hinihinging bayad o OTP, at walang pananakot.',
      clueTag: 'Official courier domain',
    ),
    SpotterQuestion(
      id: 'q33',
      sender: 'MetaMask-Alert',
      message:
          'Urgent Security Upgrade: Your wallet will be locked in 12 hrs. Verify your 12-word Secret Recovery Phrase now at https://metamask-vault-sync.top',
      isScam: true,
      reasonEn:
          'Crypto seed-phrase phishing on a fake ".top" site! Anyone who gets your 12-word recovery phrase owns your entire wallet instantly — real wallet apps never ask for it.',
      reasonTaglish:
          'Crypto seed-phrase phishing sa pekeng ".top" site! Kapag nakuha ang 12-word recovery phrase mo, simot agad ang buong wallet — hindi ito kailanman hinihingi ng opisyal na app.',
      clueTag: 'Seed phrase phishing',
    ),
    SpotterQuestion(
      id: 'q34',
      sender: 'SSS',
      message:
          'SSS Notification: Your contribution of PHP 1,400.00 for November 2026 has been posted to your My.SSS account. Check details anytime on the official SSS Mobile app.',
      isScam: false,
      reasonEn:
          'Legitimate government notice: informational posting confirmation with zero clickable links, zero fee asks, and directs you to the official SSS Mobile app.',
      reasonTaglish:
          'Lehitimong paalala ng SSS: simpleng kumpirmasyon ng hulog na walang link, walang hinihinging bayad, at sa official SSS Mobile app ka lang pinapatingin.',
      clueTag: 'Legit gov notice',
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
      name: 'RCBC',
      category: 'Bank',
      officialDomain: 'rcbc.com',
      hotline: '(02) 8877-7222',
      dialNumber: '0288777222',
      commonFakeExample: 'rcbc-pulz-verify.xyz',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'Security Bank',
      category: 'Bank',
      officialDomain: 'securitybank.com',
      hotline: '(02) 8887-9188',
      dialNumber: '0288879188',
      commonFakeExample: 'securitybank-alert.top',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'PNB',
      category: 'Bank',
      officialDomain: 'pnb.com.ph',
      hotline: '(02) 8573-8888',
      dialNumber: '0285738888',
      commonFakeExample: 'pnb-online-unlock.click',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'China Bank',
      category: 'Bank',
      officialDomain: 'chinabank.ph',
      hotline: '(02) 8885-5888',
      dialNumber: '0288855888',
      commonFakeExample: 'chinabank-verify.xyz',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'GoTyme Bank',
      category: 'Bank',
      officialDomain: 'gotyme.com.ph',
      hotline: '#468888',
      dialNumber: '#468888',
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
      name: 'CIMB Bank PH',
      category: 'Bank',
      officialDomain: 'cimbbank.com.ph',
      hotline: '#2462 (Toll-Free)',
      dialNumber: '#2462',
      commonFakeExample: 'cimb-gsave-claim.top',
      iconName: 'shield-check',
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
    VerifiedInstitution(
      name: 'Lazada PH',
      category: 'Shopping',
      officialDomain: 'lazada.com.ph',
      hotline: 'In-app Help Center · lazada.com.ph',
      dialNumber: null,
      commonFakeExample: 'lazada-prize-ph.vip',
      iconName: 'gift',
    ),
    VerifiedInstitution(
      name: 'Grab PH',
      category: 'Ride & Delivery',
      officialDomain: 'grab.com',
      hotline: 'In-app Help Centre · grab.com',
      dialNumber: null,
      commonFakeExample: 'grab-wallet-bonus.xyz',
      iconName: 'package',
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
      name: 'Globe Telecom',
      category: 'Telco & Utility',
      officialDomain: 'globe.com.ph',
      hotline: '211 (Globe/TM) · (02) 7730-1000',
      dialNumber: '211',
      commonFakeExample: 'globe-rewards-ph.xyz',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'Smart Communications',
      category: 'Telco & Utility',
      officialDomain: 'smart.com.ph',
      hotline: '*888 (Smart/TNT) · (02) 8888-1111',
      dialNumber: '*888',
      commonFakeExample: 'smart-gigapoints.top',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'DITO Telecommunity',
      category: 'Telco & Utility',
      officialDomain: 'dito.ph',
      hotline: '185 (DITO)',
      dialNumber: '185',
      commonFakeExample: 'dito-sim-verify.click',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'PLDT Home',
      category: 'Telco & Utility',
      officialDomain: 'pldthome.com',
      hotline: '171 (PLDT/Smart)',
      dialNumber: '171',
      commonFakeExample: 'pldt-bill-pay.xyz',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'Meralco',
      category: 'Telco & Utility',
      officialDomain: 'meralco.com.ph',
      hotline: '16211 (24/7)',
      dialNumber: '16211',
      commonFakeExample: 'meralco-disconnect.top',
      iconName: 'zap',
    ),
    VerifiedInstitution(
      name: 'Easytrip RFID',
      category: 'Toll / RFID',
      officialDomain: 'easytrip.ph',
      hotline: '(02) 8555-7575',
      dialNumber: '0285557575',
      commonFakeExample: 'easytrip-rfid-pay.top',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'Autosweep RFID',
      category: 'Toll / RFID',
      officialDomain: 'autosweeprfid.com',
      hotline: '(02) 5318-8655',
      dialNumber: '0253188655',
      commonFakeExample: 'autosweep-reload.xyz',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'CICC (Cybercrime)',
      category: 'Gov',
      officialDomain: 'cicc.gov.ph',
      hotline: 'Hotline 1326 (24/7)',
      dialNumber: '1326',
      commonFakeExample: 'cicc-refund-claim.xyz',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'NTC Anti-Spam',
      category: 'Gov',
      officialDomain: 'ntc.gov.ph',
      hotline: 'Hotline 1682 · kontrascam@ntc.gov.ph',
      dialNumber: '1682',
      commonFakeExample: 'ntc-simreg-ph.click',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'PNP-ACG',
      category: 'Gov',
      officialDomain: 'acg.pnp.gov.ph',
      hotline: '(02) 8414-1560',
      dialNumber: '0284141560',
      commonFakeExample: 'pnp-warrant-notice.top',
      iconName: 'shield-check',
    ),
    VerifiedInstitution(
      name: 'NBI Cybercrime',
      category: 'Gov',
      officialDomain: 'nbi.gov.ph',
      hotline: '(02) 8523-8231',
      dialNumber: '0285238231',
      commonFakeExample: 'nbi-clearance-rush.xyz',
      iconName: 'shield-check',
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
      name: 'BIR',
      category: 'Gov',
      officialDomain: 'bir.gov.ph',
      hotline: '(02) 8538-3200',
      dialNumber: '0285383200',
      commonFakeExample: 'bir-tax-refund.top',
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
      name: 'PhilHealth',
      category: 'Gov',
      officialDomain: 'philhealth.gov.ph',
      hotline: '(02) 8662-2588',
      dialNumber: '0286622588',
      commonFakeExample: 'philhealth-claim.xyz',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'Pag-IBIG Fund',
      category: 'Gov',
      officialDomain: 'pagibigfund.gov.ph',
      hotline: '(02) 8724-4244',
      dialNumber: '0287244244',
      commonFakeExample: 'pagibig-mp2-bonus.top',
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
      name: 'DFA Passport',
      category: 'Gov',
      officialDomain: 'dfa.gov.ph',
      hotline: '(02) 8234-3488',
      dialNumber: '0282343488',
      commonFakeExample: 'dfa-passport-slot.vip',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'PhilSys (National ID)',
      category: 'Gov',
      officialDomain: 'philsys.gov.ph',
      hotline: 'Hotline 1388',
      dialNumber: '1388',
      commonFakeExample: 'philsys-id-claim.xyz',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'eGovPH',
      category: 'Gov',
      officialDomain: 'e.gov.ph',
      hotline: 'Official PH Super App · e.gov.ph',
      dialNumber: null,
      commonFakeExample: 'egov-ph-ayuda.top',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'eTravel PH',
      category: 'Gov',
      officialDomain: 'etravel.gov.ph',
      hotline: '100% Free · etravel.gov.ph',
      dialNumber: null,
      commonFakeExample: 'etravel-ph-fee.online',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'MMDA',
      category: 'Gov',
      officialDomain: 'mmda.gov.ph',
      hotline: '136',
      dialNumber: '136',
      commonFakeExample: 'mmda-ncap-fine.click',
      iconName: 'globe',
    ),
    VerifiedInstitution(
      name: 'PAGCOR',
      category: 'Gov',
      officialDomain: 'pagcor.ph',
      hotline: 'online@pagcor.ph',
      dialNumber: null,
      commonFakeExample: 'pagcor-jili-vip.vip',
      iconName: 'shield-check',
    ),
  ];
}
