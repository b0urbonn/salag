import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hinto_muna/core/data/learn_content.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/rules/link_xray.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/rules/url_inspector.dart';
import 'package:hinto_muna/screens/sms_thread_screen.dart';

void main() {
  late ScamAnalyzer analyzer;
  late String rulesJsonSource;

  setUpAll(() {
    rulesJsonSource = File('assets/rules/scam_rules_ph.json').readAsStringSync();
    analyzer = ScamAnalyzer.fromJsonString(rulesJsonSource);
  });

  group('Rules configuration & asset integrity', () {
    test('loads rulesVersion 2.1.0 from bundled JSON', () {
      expect(analyzer.rulesVersion, '2.1.0');
    });

    test('loads via ScamAnalyzer.fromAsset with Flutter binding', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final assetAnalyzer = await ScamAnalyzer.fromAsset();
      expect(assetAnalyzer.rulesVersion, '2.1.0');
      final res = assetAnalyzer.analyze(
        'GCash: Your account will be suspended. Verify now: gcash-verify.xyz',
      );
      expect(res.riskLevel, RiskLevel.high);
    });

    test('every rule icon_name in scam_rules_ph.json exists in assets/icons/', () {
      final iconPattern = RegExp(r'"icon_name"\s*:\s*"([^"]+)"');
      final matches = iconPattern.allMatches(rulesJsonSource).toList();
      expect(matches.length, 24);
      for (final m in matches) {
        final iconName = m.group(1)!;
        final svgFile = File('assets/icons/$iconName.svg');
        expect(
          svgFile.existsSync(),
          isTrue,
          reason: 'Missing Pixelicons SVG asset: assets/icons/$iconName.svg',
        );
      }
    });
  });

  group('Exact spec example & LearnContent.sampleScams', () {
    test('exact spec example triggers 3 flags totaling 80 High Risk', () {
      final result = analyzer.analyze(
        'GCash: Your account will be suspended. Verify now: gcash-verify.xyz',
      );

      expect(result.riskLevel, RiskLevel.high);
      expect(result.rawScore, 80);
      expect(result.score, 80);
      expect(result.detectedBrand, 'GCash');
      expect(result.detectedUrls, contains('gcash-verify.xyz'));

      final flagIds = result.flags.map((f) => f.ruleId).toList();
      expect(
        flagIds,
        equals(['fake_domain', 'urgency_threat', 'financial_link_context']),
      );

      // Verify descending sort order by weight (40, 25, 15).
      expect(result.flags.map((f) => f.weight).toList(), equals([40, 25, 15]));

      // Verify brand-aware domain explanation and GCash app action step.
      final fakeDomainFlag = result.flags.firstWhere(
        (f) => f.ruleId == 'fake_domain',
      );
      expect(fakeDomainFlag.explanation, contains('gcash.com'));
      expect(
        result.actionSteps.any(
          (step) => step.toLowerCase().contains('official gcash app'),
        ),
        isTrue,
      );
    });

    test('all LearnContent.sampleScams score RiskLevel.high', () {
      expect(LearnContent.sampleScams.length, greaterThanOrEqualTo(10));
      for (final sample in LearnContent.sampleScams) {
        final result = analyzer.analyze(sample.message);
        expect(
          result.riskLevel,
          RiskLevel.high,
          reason:
              'Sample "${sample.id}" scored ${result.score} (raw ${result.rawScore}, flags: ${result.flags.map((f) => "${f.ruleId}:${f.weight}").join(", ")})',
        );
        expect(result.score, inInclusiveRange(50, 100));
        expect(result.flags, isNotEmpty);
        expect(result.actionSteps, isNotEmpty);
      }
    });
  });

  group('15+ realistic PH scam scenarios', () {
    test('1. OTP phishing without link asking user to reply with 6-digit OTP', () {
      final res = analyzer.analyze(
        'GCash Support: An unauthorized transfer was detected. Reply with your 6-digit OTP immediately to cancel.',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'otp_request'), isTrue);
      expect(res.rawScore, greaterThanOrEqualTo(50));
    });

    test('2. Taglish OTP + MPIN request via chat', () {
      final res = analyzer.analyze(
        'Hi maam from Maya customer service, pakisend po ang OTP at MPIN mo para ma-process ang cashback refund.',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'otp_request'), isTrue);
      expect(res.detectedBrand, 'Maya');
    });

    test('3. Maya fake domain with suspicious .top TLD', () {
      final res = analyzer.analyze(
        'Maya Rewards: Your points will expire today! Claim P2,500 bonus at maya-promo.top/claim',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(
        res.flags.firstWhere((f) => f.ruleId == 'fake_domain').explanation,
        contains('maya.ph'),
      );
    });

    test('4. BDO spoof domain on .click TLD', () {
      final res = analyzer.analyze(
        'BDO Alert: Your online banking access has been locked. Verify now at bdo-online.click/unlock',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'financial_link_context'), isTrue);
      expect(res.detectedBrand, 'BDO');
    });

    test('5. LBC parcel fee phishing with fake domain', () {
      final res = analyzer.analyze(
        'LBC Express: Your package is on hold due to wrong address. Pay P35 redelivery fee within 24 hours at lbc-redeliver.xyz',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'parcel_fee_link'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
    });

    test('6. J&T parcel delivery scam with shortened link', () {
      final res = analyzer.analyze(
        'J&T: Delivery failed due to incomplete address. Update your address within 12 hours: tinyurl.com/jnt-fix-ph',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'parcel_fee_link'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'shortened_link'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
    });

    test('7. DSWD / PCSO ayuda prize bait with shortened link', () {
      final res = analyzer.analyze(
        'DSWD AYUDA: Congratulations! Napili ang number mo para sa P10,000 cash grant. I-claim now sa rb.gy/dswd-cash-ph',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'prize_bait'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'shortened_link'), isTrue);
      expect(res.detectedBrand, 'DSWD');
    });

    test('8. "Ma bagong number ko to" family emergency GCash request', () {
      final res = analyzer.analyze(
        'Ma, bagong number ko to nasira cp ko. Pahiram muna P4,000 sa GCash emergency lang nasa ospital ako ibalik ko bukas.',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'new_number_money'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(
        res.actionSteps.any((s) => s.toLowerCase().contains('lumang number')),
        isTrue,
      );
    });

    test('9. Telegram like-and-earn job task scam', () {
      final res = analyzer.analyze(
        'Part-time online job! Like and earn P1,000-P5,000 daily! Easy task lang sa bahay. Message HR on Telegram: t.me/task_hr_ph',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'job_task_scam'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'shortened_link'), isTrue);
      expect(res.detectedUrls, contains('t.me/task_hr_ph'));
    });

    test('10. WhatsApp subscribe-and-earn WFH task scam', () {
      final res = analyzer.analyze(
        'Hiring WFH! Subscribe and earn P2,000 per day watching YouTube. Contact receptionist on WhatsApp: wa.me/639171234567',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'job_task_scam'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'shortened_link'), isTrue);
    });

    test('11. Crypto investment doubling + urgency', () {
      final res = analyzer.analyze(
        'Crypto VIP Trading! Double your money x2 profit in 24 hours! Guaranteed return, walang talo, fast payout slots closing tonight!',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'investment_doubling'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(
        res.actionSteps.any((s) => s.contains('SEC')),
        isTrue,
      );
    });

    test('12. LTO fake traffic violation link', () {
      final res = analyzer.analyze(
        'LTO Final Notice: You have an unpaid traffic violation. Pay now to avoid legal action: lto-portal-ph.online/pay',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'financial_link_context'), isTrue);
      expect(res.detectedBrand, 'LTO');
    });

    test('13. SSS fake domain on .com lookalike', () {
      final res = analyzer.analyze(
        'SSS Notice: Your account will be suspended unless you update your KYC at sss-member-verify.com',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(res.detectedBrand, 'SSS');
    });

    test('14. User-confirmed impersonation from personal 09xx number', () {
      final res = analyzer.analyze(
        'BPI Advisory: Your debit card is temporarily restricted. Call us immediately within 24 hours.',
        senderImpersonationConfirmed: true,
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'impersonated_sender'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(res.senderImpersonationConfirmed, isTrue);
    });

    test('15. Shortened bit.ly bank link with urgency', () {
      final res = analyzer.analyze(
        'Metrobank: Account deactivated due to suspicious login. Verify now: bit.ly/mb-secure-2026',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'shortened_link'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'urgency_threat'), isTrue);
      expect(res.flags.any((f) => f.ruleId == 'financial_link_context'), isTrue);
      expect(res.detectedUrls, contains('bit.ly/mb-secure-2026'));
    });

    test('16. Homoglyph / obfuscated GCash domains (g-cash, gc4sh, gcash.com.verify.xyz)', () {
      final resHyphen = analyzer.analyze(
        'Alert: Verify your account at g-cash-help.xyz within 24 hours.',
      );
      expect(resHyphen.riskLevel, RiskLevel.high);
      expect(resHyphen.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(resHyphen.detectedBrand, 'GCash');

      final resLeet = analyzer.analyze(
        'Important: Verify your wallet at gc4sh-support.com now!',
      );
      expect(resLeet.riskLevel, RiskLevel.high);
      expect(resLeet.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(resLeet.detectedBrand, 'GCash');

      final resSubdomainSpoof = analyzer.analyze(
        'Account warning: Login at gcash.com.verify.xyz immediately.',
      );
      expect(resSubdomainSpoof.riskLevel, RiskLevel.high);
      expect(
        resSubdomainSpoof.flags.any((f) => f.ruleId == 'fake_domain'),
        isTrue,
      );
      expect(resSubdomainSpoof.detectedBrand, 'GCash');

      final resGluedBank = analyzer.analyze(
        'BDO Alert: Confirm your account at bdoonlineverify.com now.',
      );
      expect(resGluedBank.riskLevel, RiskLevel.high);
      expect(resGluedBank.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(resGluedBank.detectedBrand, 'BDO');
    });

    test('17. Raw IP URL phishing link (full http and bare IP with path)', () {
      final res = analyzer.analyze(
        'UnionBank: Your account will be frozen. Login here: http://103.45.67.89/unionbank-verify',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(
        res.detectedUrls,
        contains('http://103.45.67.89/unionbank-verify'),
      );
      expect(
        res.flags.firstWhere((f) => f.ruleId == 'fake_domain').explanation,
        contains('IP'),
      );

      final resBareIp = analyzer.analyze(
        'GCash: Verify now at 185.220.101.4/gcash-login',
      );
      expect(resBareIp.riskLevel, RiskLevel.high);
      expect(resBareIp.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(resBareIp.detectedUrls, contains('185.220.101.4/gcash-login'));
    });

    test('18. Raw score clamps to 100 while preserving rawScore > 100', () {
      final res = analyzer.analyze(
        'GCash: CONGRATULATIONS! Nanalo ka ng P50,000! Account will be suspended within 24 hours. Send your OTP at gcash-claim.xyz now!',
        senderImpersonationConfirmed: true,
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.rawScore, greaterThan(100));
      expect(res.score, 100);
    });

    test('19. Single-signal moderate cues score RiskLevel.medium (20-49)', () {
      final resShort = analyzer.analyze(
        'Click here to claim the voucher: bit.ly/voucher-ph',
      );
      expect(resShort.riskLevel, RiskLevel.medium);
      expect(resShort.score, inInclusiveRange(20, 49));

      final resImpersonated = analyzer.analyze(
        'Hi from GCash customer support, please call us back.',
        senderImpersonationConfirmed: true,
      );
      expect(resImpersonated.riskLevel, RiskLevel.medium);
      expect(resImpersonated.score, 30);
    });

    test('20. Malicious .apk installer link & Accessibility sideload trap score High Risk', () {
      final resApkLink = analyzer.analyze(
        'LBC Delivery: Hindi ma-deliver ang parcel mo. I-download at i-install ang LBC_Track_v2.apk: https://lbc-apk-track.top/LBC_Track_v2.apk',
      );
      expect(resApkLink.riskLevel, RiskLevel.high);
      expect(resApkLink.flags.any((f) => f.ruleId == 'malicious_apk_link'), isTrue);
      expect(
        resApkLink.actionSteps.any((s) => s.contains('Google Play Store')),
        isTrue,
      );

      final resSideload = analyzer.analyze(
        'Bank Update: Download BankUpdate.apk and allow Install unknown apps plus Accessibility permission to activate.',
      );
      expect(resSideload.flags.any((f) => f.ruleId == 'malicious_apk_link'), isTrue);
      expect(resSideload.score, greaterThanOrEqualTo(45));
    });
  });

  group('8+ realistic LEGITIMATE PH messages (must score RiskLevel.low < 20)', () {
    test('1. Genuine GCash OTP with Never share warning', () {
      final res = analyzer.analyze(
        'Your GCash OTP is 482910. Never share this with anyone.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, lessThan(20));
      expect(res.flags, isEmpty);
    });

    test('2. Genuine Taglish / BDO / BPI OTP with official URL and Do not share', () {
      final resTaglish = analyzer.analyze(
        'Ang iyong GCash OTP ay 918273. Huwag ibigay kanino man. Valid for 5 mins.',
      );
      expect(resTaglish.riskLevel, RiskLevel.low);
      expect(resTaglish.score, 0);

      final resBankOtp = analyzer.analyze(
        'BDO: Your One-Time PIN is 904122 to confirm your online payment of PHP 1,500.00. Do not share your OTP with anyone.',
      );
      expect(resBankOtp.riskLevel, RiskLevel.low);
      expect(resBankOtp.score, 0);

      final resOfficialOtpLink = analyzer.analyze(
        'BPI: Your OTP is 123456. Never share this with anyone. If you did not request this, visit https://www.bpi.com.ph',
      );
      expect(resOfficialOtpLink.riskLevel, RiskLevel.low);
      expect(resOfficialOtpLink.score, 0);

      final resOfficialSubdomain = analyzer.analyze(
        'GCash Help Center: View FAQs at https://help.gcash.com',
      );
      expect(resOfficialSubdomain.riskLevel, RiskLevel.low);
      expect(resOfficialSubdomain.score, 0);
    });

    test('3. Genuine BDO transaction notification', () {
      final res = analyzer.analyze(
        'BDO: You paid PHP 1,250.00 at SM Supermarket using your BDO Debit Card ending in 4321 on 12/23/2026. If unauthorized, call (02) 8631-8000.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.detectedUrls, isEmpty);
    });

    test('4. Genuine BPI advisory with official https://www.bpi.com.ph link', () {
      final res = analyzer.analyze(
        'BPI Advisory: Scheduled maintenance on Sunday 12:00 AM - 4:00 AM. Visit https://www.bpi.com.ph for updates.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.detectedUrls, equals(['https://www.bpi.com.ph']));
      expect(res.flags, isEmpty);
    });

    test('5. Casual family text', () {
      final res = analyzer.analyze(
        'Ma nasa bahay na ako, dala ko na ulam',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.flags, isEmpty);
    });

    test('6. Genuine Shopee order delivered notice without scam link', () {
      final res = analyzer.analyze(
        'Shopee: Your parcel for order #261223ABC has been delivered! Please tap Order Received in the Shopee app once checked.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.flags, isEmpty);
    });

    test('7. School / office announcement with ordinary periods & abbreviations', () {
      final res = analyzer.analyze(
        'Good morning! Reminder from Mr. Santos: PTA meeting tomorrow at 9:00 AM in Room 204, e.g. bring P50.00 for photocopy and 1.5L water. Email info@school.edu.ph.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.detectedUrls, isEmpty);
    });

    test('8. Genuine Maya receipt notification', () {
      final res = analyzer.analyze(
        'You sent PHP 500.00 to Maria Santos (0917****890) via Maya. Ref. No. 9823412098. New balance: PHP 2,450.00.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.flags, isEmpty);
    });

    test('9. Empty and whitespace-only input', () {
      for (final input in ['', '   \n\t  ']) {
        final res = analyzer.analyze(input);
        expect(res.riskLevel, RiskLevel.low);
        expect(res.score, 0);
        expect(res.rawScore, 0);
        expect(res.flags, isEmpty);
        expect(res.detectedUrls, isEmpty);
        expect(res.actionSteps, isNotEmpty);
        // Never promise 100% safe/legit.
        for (final step in res.actionSteps) {
          expect(step.toLowerCase(), isNot(contains('100% safe')));
          expect(step.toLowerCase(), isNot(contains('100% legit')));
        }
      }
    });

    test('10. Tagalog "maya-maya" and missing spaces after periods stay clean', () {
      final res = analyzer.analyze(
        'Pre uwi ako maya-maya.At dala ko na yung food ko.In a bit!',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.detectedBrand, isNull);
      expect(res.detectedUrls, isEmpty);
    });

    test('11. Casual non-scam shortened link stays RiskLevel.low (< 20)', () {
      final res = analyzer.analyze(
        'Here are our family picnic photos from Sunday: bit.ly/picnic-photos',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, lessThan(20));
    });

    test('12. Casual mention of .apk files without installer/link lure stays RiskLevel.low', () {
      final res = analyzer.analyze(
        'We learned about how Android .apk packaging works in our class today.',
      );
      expect(res.riskLevel, RiskLevel.low);
      expect(res.score, 0);
      expect(res.flags, isEmpty);
    });
  });

  group('Safe OTP extraction helper', () {
    test('extracts OTP from verified-clean incoming bank/e-wallet OTP notices', () {
      const bdoText =
          'Your BDO Online OTP is 482910. Never share your OTP with anyone.';
      final bdoAnalysis = analyzer.analyze(bdoText, source: 'sms');
      expect(extractSafeOtpCode(bdoText, bdoAnalysis), '482910');

      const gcashText =
          'Ang iyong GCash OTP ay 918273. Huwag ibigay kanino man. Valid for 5 mins.';
      final gcashAnalysis = analyzer.analyze(gcashText, source: 'sms');
      expect(extractSafeOtpCode(gcashText, gcashAnalysis), '918273');
    });

    test('never extracts OTP from flagged scam texts or ordinary bank receipts', () {
      const scamText =
          'GCash Alert: Your account will be suspended. Verify at gcash-verify.xyz and reply OTP 482910 now.';
      final scamAnalysis = analyzer.analyze(scamText, source: 'sms');
      expect(scamAnalysis.riskLevel, RiskLevel.high);
      expect(extractSafeOtpCode(scamText, scamAnalysis), isNull);

      const receiptText =
          'BDO: You paid PHP 1,250.00 at SM Supermarket using your BDO Debit Card ending in 4321.';
      final receiptAnalysis = analyzer.analyze(receiptText, source: 'sms');
      expect(extractSafeOtpCode(receiptText, receiptAnalysis), isNull);
    });
  });

  group('Zero-PII WarningCardPayload privacy guarantees', () {
    test('WarningCardPayload.fromResult never contains raw user text, names, phone numbers, OTPs, or URLs', () {
      const sensitiveName = 'Juan Dela Cruz';
      const sensitivePhone = '09171234567';
      const sensitiveOtp = '889900';
      const sensitiveUrl = 'gcash-verify-9981.xyz/juan';
      final rawMessage =
          'GCash: Hi $sensitiveName ($sensitivePhone), your account will be suspended within 24 hours! Send OTP $sensitiveOtp at $sensitiveUrl';

      final result = analyzer.analyze(
        rawMessage,
        senderImpersonationConfirmed: true,
      );
      expect(result.riskLevel, RiskLevel.high);

      final card = WarningCardPayload.fromResult(result);
      expect(card.headline, startsWith('Guardia:'));
      expect(card.footerNotice, contains('Guardia'));
      final combinedCardText = [
        card.headline,
        card.riskBadgeLabel,
        ...card.redFlagBullets,
        card.primaryWarning,
        card.secondaryAction,
        card.footerNotice,
      ].join('\n');

      expect(combinedCardText, isNot(contains(sensitiveName)));
      expect(combinedCardText, isNot(contains('Juan')));
      expect(combinedCardText, isNot(contains(sensitivePhone)));
      expect(combinedCardText, isNot(contains(sensitiveOtp)));
      expect(combinedCardText, isNot(contains(sensitiveUrl)));
      expect(combinedCardText, isNot(contains('9981')));

      // Also verify every individual TriggeredFlag.safeCardLabel is free of user data.
      for (final flag in result.flags) {
        expect(flag.safeCardLabel, isNot(contains(sensitiveName)));
        expect(flag.safeCardLabel, isNot(contains(sensitivePhone)));
        expect(flag.safeCardLabel, isNot(contains(sensitiveOtp)));
        expect(flag.safeCardLabel, isNot(contains(sensitiveUrl)));
      }
    });
  });

  group('Rules v2.0.0: PH banks, utilities, & global internet threats', () {
    test('1. Bank & telco expiring points smishing (IMSI-catcher wave)', () {
      final bdoPoints = analyzer.analyze(
        'BDO Rewards: Your 9,850 credit card points will expire tonight! Redeem for cash at bdo-points-ph.top/redeem',
      );
      expect(bdoPoints.riskLevel, RiskLevel.high);
      expect(
        bdoPoints.flags.any((f) => f.ruleId == 'bank_points_rewards_phish'),
        isTrue,
      );
      expect(bdoPoints.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);

      final globeRewards = analyzer.analyze(
        'Globe Rewards: Your 4,520 loyalty points expire today! Claim your gift now: globe-rewards-ph.xyz/claim',
      );
      expect(globeRewards.riskLevel, RiskLevel.high);
      expect(
        globeRewards.flags.any((f) => f.ruleId == 'bank_points_rewards_phish'),
        isTrue,
      );
    });

    test('2. Meralco disconnection & NTC SIM deactivation government/utility smishing', () {
      final meralco = analyzer.analyze(
        'MERALCO FINAL WARNING: Disconnection notice for unpaid electricity bill within 2 hours. Pay now at meralco-billing.top/pay',
      );
      expect(meralco.riskLevel, RiskLevel.high);
      expect(
        meralco.flags.any((f) => f.ruleId == 'gov_utility_impersonation'),
        isTrue,
      );
      expect(meralco.detectedBrand, 'Meralco');

      final ntc = analyzer.analyze(
        'NTC Advisory: Your SIM registration expired and SIM card will be deactivated today. Re-verify at ntc-simreg-ph.click',
      );
      expect(ntc.riskLevel, RiskLevel.high);
      expect(
        ntc.flags.any((f) => f.ruleId == 'gov_utility_impersonation'),
        isTrue,
      );
    });

    test('3. AnyDesk / TeamViewer bank fraud remote-access scam', () {
      final res = analyzer.analyze(
        'BPI Fraud Dept: To cancel the unauthorized transfer on your account, download AnyDesk immediately and share your 9-digit AnyDesk code with our agent.',
      );
      expect(res.riskLevel, RiskLevel.high);
      expect(res.flags.any((f) => f.ruleId == 'remote_access_scam'), isTrue);
      expect(
        res.actionSteps.any((s) => s.contains('AnyDesk')),
        isTrue,
      );
    });

    test('4. Crypto seed phrase theft & Web3 wallet drainer airdrop trap', () {
      final seedTrap = analyzer.analyze(
        'MetaMask Security: Your wallet is suspended. Enter your 12-word secret recovery phrase at metamask-restore.vip to prevent loss.',
      );
      expect(seedTrap.riskLevel, RiskLevel.high);
      expect(seedTrap.flags.any((f) => f.ruleId == 'crypto_wallet_seed'), isTrue);
      expect(seedTrap.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);

      final binanceDrainer = analyzer.analyze(
        'Binance Alert: Connect your wallet to claim your USDT airdrop bonus before it expires today at binance-airdrop.xyz',
      );
      expect(binanceDrainer.riskLevel, RiskLevel.high);
      expect(
        binanceDrainer.flags.any((f) => f.ruleId == 'crypto_wallet_seed'),
        isTrue,
      );
    });

    test('5. Meta/Facebook copyright takedown, Apple iCloud unlock & Netflix/PayPal billing phish', () {
      final metaPhish = analyzer.analyze(
        'Meta Support: Your Facebook Page will be permanently deleted in 24 hours due to copyright infringement. Submit an appeal now at facebook-appeal-review.xyz',
      );
      expect(metaPhish.riskLevel, RiskLevel.high);
      expect(
        metaPhish.flags.any((f) => f.ruleId == 'social_account_takedown'),
        isTrue,
      );
      expect(metaPhish.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);

      final icloudPhish = analyzer.analyze(
        'Apple Support: Your lost iPhone has been located! View map and unlock at icloud-findmy-loc.top',
      );
      expect(icloudPhish.riskLevel, RiskLevel.high);
      expect(
        icloudPhish.flags.any((f) => f.ruleId == 'social_account_takedown'),
        isTrue,
      );

      final netflixPhish = analyzer.analyze(
        'Netflix: Your payment failed and membership is on hold. Update billing immediately at netflix-billing-ph.shop',
      );
      expect(netflixPhish.riskLevel, RiskLevel.high);
      expect(
        netflixPhish.flags.any((f) => f.ruleId == 'social_account_takedown'),
        isTrue,
      );
    });

    test('6. International DHL / FedEx customs clearance fee smishing', () {
      final dhl = analyzer.analyze(
        'DHL Express: Your parcel is held at customs. Pay customs fee of P150 within 24 hours at dhl-customs-ph.click/track',
      );
      expect(dhl.riskLevel, RiskLevel.high);
      expect(dhl.flags.any((f) => f.ruleId == 'parcel_fee_link'), isTrue);
      expect(dhl.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
      expect(dhl.detectedBrand, 'DHL');
    });

    test('7. Pig Butchering (crypto-romance) & BTC/USDT sextortion traps', () {
      final pig = analyzer.analyze(
        'Sorry wrong number, maybe it is fate we met! My uncle teaches USDT arbitrage trading signals. Message me on WhatsApp wa.me/6588123456',
      );
      expect(pig.riskLevel, RiskLevel.high);
      expect(
        pig.flags.any((f) => f.ruleId == 'pig_butchering_romance'),
        isTrue,
      );

      final sextort = analyzer.analyze(
        'I recorded you via your webcam. Pay in BTC or I will leak your private video and send to all your contacts within 24 hours.',
      );
      expect(sextort.riskLevel, RiskLevel.high);
      expect(
        sextort.flags.any((f) => f.ruleId == 'pig_butchering_romance'),
        isTrue,
      );
    });

    test('8. Advanced URL evasion: @ authority spoof, abused free-host phishing, & zero-width bypass', () {
      final atSpoof = analyzer.analyze(
        'BDO Alert: Verify your account at https://bdo.com.ph@evil-phish.xyz/login immediately!',
      );
      expect(atSpoof.riskLevel, RiskLevel.high);
      expect(
        atSpoof.flags.any((f) => f.ruleId == 'url_obfuscation_threat'),
        isTrue,
      );
      expect(
        LinkXray.inspect('https://bdo.com.ph@evil-phish.xyz/login').verdictEn,
        contains('@'),
      );

      final freeHostBank = analyzer.analyze(
        'CIMB Bank: Your account is locked. Re-verify KYC now at cimb-verify.pages.dev/login',
      );
      expect(freeHostBank.riskLevel, RiskLevel.high);
      expect(
        freeHostBank.flags.any((f) => f.ruleId == 'url_obfuscation_threat'),
        isTrue,
      );

      final zeroWidthBypass = analyzer.analyze(
        'G\u200BCash Alert: Account suspended! Send your O\u200BTP now at gcash-verify.xyz',
      );
      expect(zeroWidthBypass.riskLevel, RiskLevel.high);
      expect(zeroWidthBypass.flags.any((f) => f.ruleId == 'otp_request'), isTrue);
      expect(
        zeroWidthBypass.flags.any((f) => f.ruleId == 'url_obfuscation_threat'),
        isTrue,
      );
    });

    test('9. Zero false positives on legitimate global domains, portfolios, and casual chat', () {
      expect(LinkXray.inspect('facebook.com').isOfficial, isTrue);
      expect(LinkXray.inspect('https://apple.com').isOfficial, isTrue);
      expect(LinkXray.inspect('https://www.dhl.com/ph-en/home.html').isOfficial, isTrue);
      expect(LinkXray.inspect('https://meralco.com.ph').isOfficial, isTrue);

      for (final legit in const [
        'Check out my portfolio at b0urbonn.github.io',
        'I use AnyDesk at the office for IT work.',
        'I paid my Meralco bill at SM today.',
        'Let us watch Netflix tonight after dinner.',
        'Did you see Bitcoin price today?',
        'Visit https://facebook.com to see our school photos.',
      ]) {
        final res = analyzer.analyze(legit);
        expect(
          res.riskLevel,
          RiskLevel.low,
          reason:
              'False positive on legit message "$legit": score=${res.score}, flags=${res.flags.map((f) => f.ruleId).toList()}',
        );
      }
    });
  });

  group('Rules v2.1.0: DGA/Gibberish, Gambling, OLA, AFASA, RFID/eTravel & Promo Links', () {
    test('1. DGA / gibberish burner domains caught on .com (Suspicious >= 35) and .xyz (High Risk)', () {
      final dotComOnly = analyzer.analyze('h92hk2hek.com');
      expect(dotComOnly.riskLevel, RiskLevel.medium);
      expect(dotComOnly.score, greaterThanOrEqualTo(35));
      expect(
        dotComOnly.flags.map((f) => f.ruleId).toList(),
        equals(['dga_gibberish_domain']),
      );

      final dotXyz = analyzer.analyze('https://x7k9p2q.xyz/claim');
      expect(dotXyz.riskLevel, RiskLevel.high);
      expect(dotXyz.score, greaterThanOrEqualTo(75));
      expect(dotXyz.flags.any((f) => f.ruleId == 'dga_gibberish_domain'), isTrue);
      expect(dotXyz.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);

      // Additional DGA heuristics: zero-vowel, consonant cluster, hex burner
      for (final burner in const [
        'xkqzprvw.com',
        'krtmpvxa.net',
        'hk9xqz2pl.org',
        'a9f3c8e2d1.somehost.com',
      ]) {
        final res = analyzer.analyze(burner);
        expect(
          res.flags.any((f) => f.ruleId == 'dga_gibberish_domain'),
          isTrue,
          reason: 'Expected DGA detection for $burner, got flags=${res.flags.map((f) => f.ruleId).toList()}',
        );
        expect(res.score, greaterThanOrEqualTo(35));
      }
    });

    test('2. PH online gambling / scatter spam (.com link, pure gambling URL, & soft text)', () {
      final scatterSms = analyzer.analyze(
        'FREE 100 Unli Scatter Jili slots cash-in via GCash: ph-jili777.com',
      );
      expect(scatterSms.riskLevel, RiskLevel.high);
      expect(
        scatterSms.flags.any((f) => f.ruleId == 'online_gambling_spam'),
        isTrue,
      );
      expect(
        scatterSms.actionSteps.any(
          (s) => s.contains('PAGCOR') && s.contains('1682'),
        ),
        isTrue,
      );

      final pureGamblingUrl = analyzer.analyze('lucky777ph.com');
      expect(pureGamblingUrl.riskLevel, RiskLevel.medium);
      expect(pureGamblingUrl.score, 40);
      expect(
        pureGamblingUrl.flags.map((f) => f.ruleId).toList(),
        equals(['online_gambling_spam']),
      );

      final noLinkGambling = analyzer.analyze(
        'FREE 100 bonus! Unli scatter sa JILI Super Ace, instant cash-in via GCash! Register na!',
      );
      expect(noLinkGambling.riskLevel, RiskLevel.medium);
      expect(noLinkGambling.score, 25);
      expect(
        noLinkGambling.flags.any((f) => f.ruleId == 'online_gambling_spam'),
        isTrue,
      );

      // Casual gaming chat must stay clean
      final casualGaming = analyzer.analyze('Naglalaro lang ako ng ML sa bahay.');
      expect(casualGaming.riskLevel, RiskLevel.low);
      expect(casualGaming.score, 0);
    });

    test('3. Easytrip & Autosweep RFID deactivation / unpaid toll smishing', () {
      final easytrip = analyzer.analyze(
        'Easytrip Alert: Your RFID account will be deactivated today due to unpaid toll fee. Settle now at easytrip-rfid-pay.top',
      );
      expect(easytrip.riskLevel, RiskLevel.high);
      expect(easytrip.detectedBrand, 'Easytrip');
      expect(
        easytrip.flags.any((f) => f.ruleId == 'gov_utility_impersonation'),
        isTrue,
      );
      expect(easytrip.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);

      final autosweep = analyzer.analyze(
        'Autosweep RFID Notice: Unpaid toll balance overdue. Pay now to avoid RFID deactivation: autosweep-toll-ph.xyz',
      );
      expect(autosweep.riskLevel, RiskLevel.high);
      expect(autosweep.detectedBrand, 'Autosweep');
      expect(
        autosweep.flags.any((f) => f.ruleId == 'gov_utility_impersonation'),
        isTrue,
      );
      expect(autosweep.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
    });

    test('4. OLA pre-approved cash loan link & predatory OLA phonebook shaming harassment', () {
      final loanBlast = analyzer.analyze(
        'PRE-APPROVED CASH LOAN up to P50,000! Zero collateral, instant cash loan with valid ID lang! Apply now: fastcash-loan-ph.com',
      );
      expect(loanBlast.riskLevel, RiskLevel.high);
      expect(
        loanBlast.flags.any((f) => f.ruleId == 'ola_loan_harassment'),
        isTrue,
      );
      expect(loanBlast.actionSteps.any((s) => s.contains('SEC')), isTrue);

      final olaHarassment = analyzer.analyze(
        'HOY MAGBAYAD KA NG OVERDUE LOAN MO! Kung hindi ngayon, i-post namin ang ID at selfie mo sa Facebook at itetext namin lahat ng nasa phonebook at contact list mo at kakasuhan ka ng estafa!',
      );
      expect(olaHarassment.riskLevel, RiskLevel.high);
      expect(
        olaHarassment.flags.any((f) => f.ruleId == 'ola_loan_harassment'),
        isTrue,
      );
      expect(
        olaHarassment.actionSteps.any((s) => s.contains('SEC')),
        isTrue,
      );
    });

    test('5. GCash wrong-send refund trap & AFASA money-mule account rental recruitment', () {
      final wrongSend = analyzer.analyze(
        'Hi po, na-wrong send po ako ng P3,500 sa GCash mo. Pakibalik na lang po sa ibang number ko 09171234567 emergency lang po.',
      );
      expect(wrongSend.riskLevel, RiskLevel.high);
      expect(
        wrongSend.flags.any((f) => f.ruleId == 'wrong_send_money_mule'),
        isTrue,
      );
      expect(
        wrongSend.actionSteps.any(
          (s) => s.contains('RA 12010') && s.contains('AFASA'),
        ),
        isTrue,
      );

      final moneyMule = analyzer.analyze(
        'Looking for verified GCash or Maya account for rent! We pay P5,000 weekly passive income. Message us on Telegram t.me/mule_rental_ph',
      );
      expect(moneyMule.riskLevel, RiskLevel.high);
      expect(
        moneyMule.flags.any((f) => f.ruleId == 'wrong_send_money_mule'),
        isTrue,
      );
      expect(
        moneyMule.actionSteps.any((s) => s.contains('AFASA')),
        isTrue,
      );
    });

    test('6. Fake eTravel & DFA passport fee smishing', () {
      final etravel = analyzer.analyze(
        'eTravel PH Notice: Pay your eTravel registration fee of P1,500 before departure at etravel-ph-fee.com',
      );
      expect(etravel.riskLevel, RiskLevel.high);
      expect(etravel.detectedBrand, 'eTravel');
      expect(
        etravel.flags.any((f) => f.ruleId == 'gov_utility_impersonation'),
        isTrue,
      );
      expect(etravel.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);

      final dfa = analyzer.analyze(
        'DFA Advisory: Your passport appointment is on hold. Pay processing fee immediately at dfa-passport-pay.online',
      );
      expect(dfa.riskLevel, RiskLevel.high);
      expect(dfa.detectedBrand, 'DFA');
      expect(
        dfa.flags.any((f) => f.ruleId == 'gov_utility_impersonation'),
        isTrue,
      );
      expect(dfa.flags.any((f) => f.ruleId == 'fake_domain'), isTrue);
    });

    test('7. Unverified promo link fires soft +20 caution when no stronger link flag fired', () {
      final promo = analyzer.analyze(
        'Claim your free cash bonus now at randomsite.com',
      );
      expect(promo.riskLevel, RiskLevel.medium);
      expect(promo.score, 20);
      expect(
        promo.flags.map((f) => f.ruleId).toList(),
        equals(['unverified_promo_link']),
      );
    });

    test('8. IMSI-catcher spoofed-thread warning appears for financial/telco fake links', () {
      final bpiFake = analyzer.analyze(
        'BPI Alert: Verify your account now at bpi-secure-ph.xyz',
      );
      expect(bpiFake.riskLevel, RiskLevel.high);
      expect(
        bpiFake.actionSteps.any((s) => s.contains('IMSI catcher')),
        isTrue,
      );
    });

    test('9. False-positive guards: everyday official hosts, safe alphanumeric domains, & non-promo links score 0 / Low', () {
      for (final legit in const [
        'https://youtu.be/dQw4w9WgXcQ',
        'Check out our repo at https://github.com/b0urbonn/salag',
        'Book flights at https://www.cebupacificair.com',
        'Check your toll balance at https://easytrip.ph',
        'Download Office at https://office365.com',
        "Let's meet at 7eleven.com later",
        'Here is my recipe blog: lutongbahay.com',
      ]) {
        final res = analyzer.analyze(legit);
        expect(
          res.riskLevel,
          RiskLevel.low,
          reason:
              'False positive on "$legit": score=${res.score}, flags=${res.flags.map((f) => "${f.ruleId}:${f.weight}").toList()}',
        );
        expect(
          res.score,
          0,
          reason:
              'Expected 0 score on "$legit", got ${res.score} (${res.flags.map((f) => f.ruleId).toList()})',
        );
      }

      // Direct DGA detector zero-false-positive check across all safe domains
      for (final safeHost in const [
        'office365.com',
        '7eleven.com',
        '24oras.com',
        'mp3store.com',
        'web3hub.io',
        'youtube.com',
        'youtu.be',
        'bdo.com.ph',
        'gcash.com',
        'maya.ph',
        'philippineairlines.com',
        'cebupacificair.com',
        'phlpost.gov.ph',
        'autosweeprfid.com',
        'easytrip.ph',
        'manilawater.com',
        'pagibigfund.gov.ph',
      ]) {
        expect(
          UrlInspector.looksLikeGibberishHost(safeHost),
          isFalse,
          reason: 'DGA detector falsely flagged safe host $safeHost',
        );
      }
    });

    test('10. Cross-engine parity fixture matches Dart ScamAnalyzer exactly', () {
      final fixtureFile = File('test/fixtures/scam_parity_cases.json');
      expect(fixtureFile.existsSync(), isTrue);
      final cases = (jsonDecode(fixtureFile.readAsStringSync()) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(cases.length, greaterThanOrEqualTo(50));

      for (final item in cases) {
        final id = item['id'] as String;
        final text = item['text'] as String;
        final expectedScore = (item['expectedScore'] as num).toInt();
        final expectedLevel = item['expectedLevel'] as String;
        final result = analyzer.analyze(text);

        expect(
          result.score,
          expectedScore,
          reason: 'Dart score mismatch on $id ("$text")',
        );
        expect(
          result.riskLevel.name,
          expectedLevel,
          reason: 'Dart riskLevel mismatch on $id ("$text")',
        );
      }
    });
  });
}
