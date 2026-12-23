import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hinto_muna/core/data/learn_content.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';

void main() {
  late ScamAnalyzer analyzer;
  late String rulesJsonSource;

  setUpAll(() {
    rulesJsonSource = File('assets/rules/scam_rules_ph.json').readAsStringSync();
    analyzer = ScamAnalyzer.fromJsonString(rulesJsonSource);
  });

  group('Rules configuration & asset integrity', () {
    test('loads rulesVersion 1.0.0 from bundled JSON', () {
      expect(analyzer.rulesVersion, '1.0.0');
    });

    test('loads via ScamAnalyzer.fromAsset with Flutter binding', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final assetAnalyzer = await ScamAnalyzer.fromAsset();
      expect(assetAnalyzer.rulesVersion, '1.0.0');
      final res = assetAnalyzer.analyze(
        'GCash: Your account will be suspended. Verify now: gcash-verify.xyz',
      );
      expect(res.riskLevel, RiskLevel.high);
    });

    test('every rule icon_name in scam_rules_ph.json exists in assets/icons/', () {
      final iconPattern = RegExp(r'"icon_name"\s*:\s*"([^"]+)"');
      final matches = iconPattern.allMatches(rulesJsonSource).toList();
      expect(matches.length, 11);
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

    test('all 6 LearnContent.sampleScams score RiskLevel.high', () {
      expect(LearnContent.sampleScams.length, 6);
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
      expect(card.headline, startsWith('Salag:'));
      expect(card.footerNotice, contains('Salag'));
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
}
