import 'package:flutter/services.dart';

import '../models/scam_models.dart';
import 'rule_config.dart';
import 'url_inspector.dart';

/// Offline rule-based Philippine scam text analyzer.
class ScamAnalyzer {
  ScamAnalyzer._({required ScamRulesConfig config})
    : _config = config,
      _urlInspector = UrlInspector(config),
      rulesVersion = config.version;

  final ScamRulesConfig _config;
  final UrlInspector _urlInspector;

  final String rulesVersion;

  static Future<ScamAnalyzer> fromAsset({
    String assetPath = 'assets/rules/scam_rules_ph.json',
    AssetBundle? bundle,
  }) async {
    final source = await (bundle ?? rootBundle).loadString(assetPath);
    return ScamAnalyzer.fromJsonString(source);
  }

  factory ScamAnalyzer.fromJsonString(String jsonSource) {
    final config = ScamRulesConfig.fromJsonString(jsonSource);
    return ScamAnalyzer._(config: config);
  }

  static final RegExp _zeroWidthEvasionPattern = RegExp(
    r'[\u200B-\u200F\u2060\uFEFF\u00AD]',
  );

  AnalysisResult analyze(
    String rawText, {
    bool senderImpersonationConfirmed = false,
    String source = 'paste',
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    final hasZeroWidthEvasion = _zeroWidthEvasionPattern.hasMatch(rawText);
    final sanitized = hasZeroWidthEvasion
        ? rawText.replaceAll(_zeroWidthEvasionPattern, '')
        : rawText;
    final trimmed = sanitized.trim();

    final inspectedUrls = trimmed.isEmpty
        ? const <InspectedUrl>[]
        : _urlInspector.extractAndInspect(trimmed);
    final detectedUrls = inspectedUrls.map((u) => u.raw).toList(growable: false);

    final brandInfo = _detectPrimaryBrand(trimmed, inspectedUrls);

    final flags = <TriggeredFlag>[];

    // Precompute link categories shared across multiple rules.
    final fakeUrls = inspectedUrls.where((u) => u.isFakeDomain).toList();
    final gibberishUrls = inspectedUrls
        .where((u) => u.isGibberishDomain)
        .toList();
    final gamblingUrls = inspectedUrls
        .where((u) => u.isGamblingDomain)
        .toList();
    final shortenerUrls = inspectedUrls.where((u) => u.isShortener).toList();
    final offPlatformUrls = inspectedUrls
        .where((u) => u.isOffPlatformRedirect)
        .toList();
    final abusedFreeHostUrls = inspectedUrls
        .where((u) => u.isAbusedFreeHost)
        .toList();
    final nonOfficialExternalUrls = inspectedUrls
        .where((u) => u.isNonOfficialExternalLink)
        .toList();

    final hasFinancialContext =
        _hasFinancialContext(trimmed, brandInfo);

    // Also promote non-official domains containing phishing host keywords
    // (e.g. `secure-verify-ph.com`) to `fake_domain` when paired with PH/global
    // brand, financial, parcel, or prize context.
    final contextualPhishingUrls = inspectedUrls
        .where(
          (u) =>
              !u.isFakeDomain &&
              !u.isOfficial &&
              !u.isShortener &&
              !u.isOffPlatformRedirect &&
              !u.isAbusedFreeHost &&
              !u.isGamblingDomain &&
              !u.isGibberishDomain &&
              u.hasPhishingDomainKeyword &&
              (brandInfo != null ||
                  hasFinancialContext ||
                  _hasParcelCue(trimmed) ||
                  _hasPrizeWord(trimmed)),
        )
        .toList();

    final allFakeUrls = [...fakeUrls, ...contextualPhishingUrls];
    final hasNonOfficialOrShortLink =
        allFakeUrls.isNotEmpty ||
        shortenerUrls.isNotEmpty ||
        nonOfficialExternalUrls.isNotEmpty;

    // 1. otp_request (50)
    final otpMatch = _evaluateOtpRequest(
      trimmed,
      hasSuspiciousOrNonOfficialLink: hasNonOfficialOrShortLink,
    );
    if (otpMatch != null) {
      _addFlag(flags, 'otp_request', matchedSnippet: otpMatch);
    }

    // 1a. crypto_wallet_seed (50)
    final cryptoSeedMatch = _evaluateCryptoWalletSeed(
      trimmed,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (cryptoSeedMatch != null) {
      _addFlag(flags, 'crypto_wallet_seed', matchedSnippet: cryptoSeedMatch);
    }

    // 1b. malicious_apk_link (45)
    final apkMatch = _evaluateMaliciousApk(
      trimmed,
      urls: inspectedUrls,
    );
    if (apkMatch != null) {
      _addFlag(flags, 'malicious_apk_link', matchedSnippet: apkMatch);
    }

    // 1c. remote_access_scam (50)
    final remoteAccessMatch = _evaluateRemoteAccessScam(trimmed);
    if (remoteAccessMatch != null) {
      _addFlag(flags, 'remote_access_scam', matchedSnippet: remoteAccessMatch);
    }

    // 2. fake_domain (40)
    if (allFakeUrls.isNotEmpty) {
      final primaryFake = allFakeUrls.first;
      final fakeBrand = primaryFake.impersonatedBrandKey != null
          ? _config.brandDomains[primaryFake.impersonatedBrandKey!]
          : brandInfo;
      _addFlag(
        flags,
        'fake_domain',
        explanationOverride: _buildFakeDomainExplanation(
          primaryFake,
          fakeBrand,
        ),
        matchedSnippet: primaryFake.raw,
      );
    }

    // 2b. url_obfuscation_threat (40) — @ authority spoofing, abused tunnels/free hosts
    //     in phishing contexts, dangerous executable payloads, or zero-width evasion.
    final obfuscationMatch = _evaluateUrlObfuscationThreat(
      trimmed,
      urls: inspectedUrls,
      abusedFreeHostUrls: abusedFreeHostUrls,
      hasZeroWidthEvasion: hasZeroWidthEvasion,
      hasPhishingContext:
          brandInfo != null ||
          hasFinancialContext ||
          otpMatch != null ||
          cryptoSeedMatch != null ||
          _hasParcelCue(trimmed) ||
          _hasPrizeWord(trimmed),
    );
    if (obfuscationMatch != null) {
      _addFlag(
        flags,
        'url_obfuscation_threat',
        matchedSnippet: obfuscationMatch,
      );
    }

    // 2c. online_gambling_spam (40 full / 25 soft)
    final gamblingEval = _evaluateOnlineGamblingSpam(
      trimmed,
      gamblingUrls: gamblingUrls,
      hasNonOfficialLink:
          hasNonOfficialOrShortLink || offPlatformUrls.isNotEmpty,
    );
    if (gamblingEval != null) {
      final def = _config.rule('online_gambling_spam');
      final effectiveWeight = gamblingEval.isStrong
          ? (def?.weight ?? 40)
          : (def?.softWeight ?? 25);
      _addFlag(
        flags,
        'online_gambling_spam',
        weightOverride: effectiveWeight,
        matchedSnippet: gamblingEval.snippet,
      );
    }

    // 2d. dga_gibberish_domain (35) — catches random/burner domains on any TLD
    if (gibberishUrls.isNotEmpty) {
      _addFlag(
        flags,
        'dga_gibberish_domain',
        matchedSnippet: gibberishUrls.first.raw,
      );
    }

    // 2e. ola_loan_harassment (35) — unsolicited cash-loan blasts & OLA debt-shaming
    final olaMatch = _evaluateOlaLoanHarassment(
      trimmed,
      hasSuspiciousLink:
          hasNonOfficialOrShortLink ||
          offPlatformUrls.isNotEmpty ||
          apkMatch != null,
    );
    if (olaMatch != null) {
      _addFlag(
        flags,
        'ola_loan_harassment',
        matchedSnippet: olaMatch,
      );
    }

    // 2f. wrong_send_money_mule (35) — GCash wrong-send refund & AFASA money-mule traps
    final wrongSendMatch = _evaluateWrongSendMoneyMule(trimmed);
    if (wrongSendMatch != null) {
      _addFlag(
        flags,
        'wrong_send_money_mule',
        matchedSnippet: wrongSendMatch,
      );
    }

    // 3. prize_bait (30)
    final prizeMatch = _evaluatePrizeBait(
      trimmed,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (prizeMatch != null) {
      _addFlag(flags, 'prize_bait', matchedSnippet: prizeMatch);
    }

    // 3b. bank_points_rewards_phish (35)
    final rewardsPhishMatch = _evaluateBankPointsRewardsPhish(
      trimmed,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (rewardsPhishMatch != null) {
      _addFlag(
        flags,
        'bank_points_rewards_phish',
        matchedSnippet: rewardsPhishMatch,
      );
    }

    // 3c. gov_utility_impersonation (35)
    final govUtilityMatch = _evaluateGovUtilityImpersonation(
      trimmed,
      brand: brandInfo,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (govUtilityMatch != null) {
      _addFlag(
        flags,
        'gov_utility_impersonation',
        matchedSnippet: govUtilityMatch,
      );
    }

    // 3d. social_account_takedown (35)
    final socialTakedownMatch = _evaluateSocialAccountTakedown(
      trimmed,
      brand: brandInfo,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (socialTakedownMatch != null) {
      _addFlag(
        flags,
        'social_account_takedown',
        matchedSnippet: socialTakedownMatch,
      );
    }

    // 4. parcel_fee_link (30)
    final parcelMatch = _evaluateParcelFeeLink(
      trimmed,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (parcelMatch != null) {
      _addFlag(flags, 'parcel_fee_link', matchedSnippet: parcelMatch);
    }

    // 5. new_number_money (35)
    final newNumberMatch = _evaluateNewNumberMoney(trimmed);
    if (newNumberMatch != null) {
      _addFlag(flags, 'new_number_money', matchedSnippet: newNumberMatch);
    }

    // 6. urgency_threat (25)
    final urgencyMatch = _evaluateUrgencyThreat(
      trimmed,
      hasMoneyOrFamilyContext:
          newNumberMatch != null ||
          wrongSendMatch != null ||
          hasFinancialContext,
    );
    if (urgencyMatch != null) {
      _addFlag(flags, 'urgency_threat', matchedSnippet: urgencyMatch);
    }

    // 8. job_task_scam (30) — evaluated before shortened_link so off-platform
    //    chat redirects (t.me/wa.me) know whether task-scam context fired.
    final jobMatch = _evaluateJobTaskScam(
      trimmed,
      hasOffPlatformRedirect: offPlatformUrls.isNotEmpty,
    );
    if (jobMatch != null) {
      _addFlag(flags, 'job_task_scam', matchedSnippet: jobMatch);
    }

    // 8b. pig_butchering_romance (30)
    final pigButcheringMatch = _evaluatePigButcheringRomance(
      trimmed,
      hasOffPlatformRedirect: offPlatformUrls.isNotEmpty,
    );
    if (pigButcheringMatch != null) {
      _addFlag(
        flags,
        'pig_butchering_romance',
        matchedSnippet: pigButcheringMatch,
      );
    }

    // 9. investment_doubling (35)
    final investmentMatch = _evaluateInvestmentDoubling(trimmed);
    if (investmentMatch != null) {
      _addFlag(flags, 'investment_doubling', matchedSnippet: investmentMatch);
    }

    // 7. shortened_link (25, or soft_weight 15 when zero scam context)
    final hasScamContextForShortlink =
        hasFinancialContext ||
        brandInfo != null ||
        otpMatch != null ||
        cryptoSeedMatch != null ||
        apkMatch != null ||
        remoteAccessMatch != null ||
        obfuscationMatch != null ||
        gamblingEval != null ||
        gibberishUrls.isNotEmpty ||
        olaMatch != null ||
        wrongSendMatch != null ||
        rewardsPhishMatch != null ||
        govUtilityMatch != null ||
        socialTakedownMatch != null ||
        prizeMatch != null ||
        parcelMatch != null ||
        urgencyMatch != null ||
        jobMatch != null ||
        pigButcheringMatch != null ||
        investmentMatch != null ||
        _shortlinkActionPattern.hasMatch(trimmed);

    if (shortenerUrls.isNotEmpty) {
      final def = _config.rule('shortened_link');
      final effectiveWeight = hasScamContextForShortlink
          ? (def?.weight ?? 25)
          : (def?.softWeight ?? 15);
      _addFlag(
        flags,
        'shortened_link',
        weightOverride: effectiveWeight,
        matchedSnippet: shortenerUrls.first.raw,
      );
    } else if (offPlatformUrls.isNotEmpty &&
        (jobMatch != null ||
            pigButcheringMatch != null ||
            investmentMatch != null ||
            gamblingEval != null ||
            olaMatch != null ||
            wrongSendMatch != null ||
            prizeMatch != null ||
            otpMatch != null ||
            cryptoSeedMatch != null ||
            (hasFinancialContext && urgencyMatch != null))) {
      _addFlag(
        flags,
        'shortened_link',
        explanationOverride:
            'Gumagamit ng direct redirect link papuntang private chat (Telegram/WhatsApp/Viber) para mailayo ka sa opisyal na channel.',
        matchedSnippet: offPlatformUrls.first.raw,
      );
    }

    // 10. impersonated_sender (30)
    if (senderImpersonationConfirmed) {
      final brandOverride = brandInfo != null
          ? 'Kinumpirma mong personal mobile number (hal. 09xx) ang nagpadala kahit nagpapanggap itong ${brandInfo.displayName}. Hindi gumagamit ng personal number ang opisyal na ${brandInfo.displayName}.'
          : null;
      _addFlag(
        flags,
        'impersonated_sender',
        explanationOverride: brandOverride,
      );
    }

    // 10b. unverified_promo_link (20) — soft caution only when no stronger link rule fired
    final hasStrongerLinkFlag = flags.any(
      (f) =>
          f.ruleId == 'fake_domain' ||
          f.ruleId == 'dga_gibberish_domain' ||
          f.ruleId == 'online_gambling_spam' ||
          f.ruleId == 'shortened_link' ||
          f.ruleId == 'malicious_apk_link' ||
          f.ruleId == 'url_obfuscation_threat',
    );
    if (nonOfficialExternalUrls.isNotEmpty &&
        !hasStrongerLinkFlag &&
        _promoActionLinkPattern.hasMatch(trimmed)) {
      _addFlag(
        flags,
        'unverified_promo_link',
        matchedSnippet: nonOfficialExternalUrls.first.raw,
      );
    }

    // 11. financial_link_context (15)
    if (nonOfficialExternalUrls.isNotEmpty && hasFinancialContext) {
      _addFlag(
        flags,
        'financial_link_context',
        matchedSnippet: nonOfficialExternalUrls.first.raw,
      );
    }

    // Sort descending by weight; break ties deterministically by JSON rule order.
    flags.sort((a, b) {
      final weightCmp = b.weight.compareTo(a.weight);
      if (weightCmp != 0) return weightCmp;
      final orderA = _config.ruleOrder[a.ruleId] ?? 999;
      final orderB = _config.ruleOrder[b.ruleId] ?? 999;
      return orderA.compareTo(orderB);
    });

    final rawScore = flags.fold<int>(0, (sum, f) => sum + f.weight);
    final clampedScore = rawScore.clamp(0, 100);
    final riskLevel = RiskLevel.fromScore(rawScore);

    final actionSteps = _buildActionSteps(
      flags: flags,
      riskLevel: riskLevel,
      brand: brandInfo,
    );

    return AnalysisResult(
      id: timestamp.microsecondsSinceEpoch.toString(),
      originalText: rawText,
      senderImpersonationConfirmed: senderImpersonationConfirmed,
      score: clampedScore,
      rawScore: rawScore,
      riskLevel: riskLevel,
      flags: List.unmodifiable(flags),
      actionSteps: List.unmodifiable(actionSteps),
      detectedUrls: List.unmodifiable(detectedUrls),
      detectedBrand: brandInfo?.displayName,
      rulesVersion: rulesVersion,
      analyzedAt: timestamp,
      source: source,
    );
  }

  void _addFlag(
    List<TriggeredFlag> target,
    String ruleId, {
    int? weightOverride,
    String? explanationOverride,
    String? matchedSnippet,
  }) {
    final def = _config.rule(ruleId);
    if (def == null) return;
    target.add(
      TriggeredFlag(
        ruleId: def.id,
        title: def.title,
        explanation: explanationOverride ?? def.explanation,
        weight: weightOverride ?? def.weight,
        iconName: def.iconName,
        safeCardLabel: def.safeCardLabel,
        matchedSnippet: matchedSnippet,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Brand detection
  // ---------------------------------------------------------------------------

  BrandDomainInfo? _detectPrimaryBrand(
    String text,
    List<InspectedUrl> urls,
  ) {
    // 1. Prefer an impersonated brand found directly inside a suspicious domain.
    for (final url in urls) {
      final key = url.impersonatedBrandKey;
      if (key != null && _config.brandDomains.containsKey(key)) {
        return _config.brandDomains[key];
      }
    }

    if (text.isEmpty) return null;

    // 2. Scan text for brand aliases, picking the earliest mention while
    //    filtering common Tagalog/English false positives ("maya-maya", "the globe").
    final cleanedForBrand = text
        .replaceAll(_mayaTagalogNoisePattern, ' ')
        .replaceAll(_globeWorldNoisePattern, ' ');

    BrandDomainInfo? earliestBrand;
    var earliestIndex = 1 << 30;

    for (final brand in _config.brandDomains.values) {
      for (final alias in brand.aliases) {
        final pattern = RegExp(
          '(?<![a-z0-9])${RegExp.escape(alias)}(?![a-z0-9])',
          caseSensitive: false,
        );
        final match = pattern.firstMatch(cleanedForBrand);
        if (match != null && match.start < earliestIndex) {
          earliestIndex = match.start;
          earliestBrand = brand;
        }
      }
    }

    // Also match `Smart:` sender prefix (e.g. "Smart: Your points will expire").
    final smartSenderMatch = _smartSenderPrefixPattern.firstMatch(text);
    if (smartSenderMatch != null &&
        smartSenderMatch.start < earliestIndex &&
        _config.brandDomains.containsKey('smart')) {
      earliestBrand = _config.brandDomains['smart'];
    }

    return earliestBrand;
  }

  String _buildFakeDomainExplanation(
    InspectedUrl url,
    BrandDomainInfo? brand,
  ) {
    if (url.hasAtSymbolSpoof) {
      return 'Gumagamit ang link ng "@" trick para magmukhang opisyal ang unahan ng URL, pero ang totoong website na bubuksan ay "${url.host}". Huwag buksan.';
    }
    if (url.isIpAddress) {
      return 'Gumagamit ang link ng raw IP address sa halip na opisyal na domain. Hindi kailanman gumagamit ng IP link ang mga bangko o e-wallet.';
    }
    if (url.isPunycode) {
      return 'Gumagamit ang link ng punycode / lookalike characters ("xn--") para gayahin ang spelling ng totoong website.';
    }
    if (brand != null && brand.primaryDomain.isNotEmpty) {
      return 'Hindi ito opisyal na ${brand.primaryDomain}. Madalas gumamit ang scammers ng kamukhang domain o kahina-hinalang dulo para makuha ang account o pera mo.';
    }
    return _config.rule('fake_domain')?.explanation ??
        'Kahina-hinala ang domain ng link at hindi ito opisyal na website.';
  }

  // ---------------------------------------------------------------------------
  // Rule 1: OTP / MPIN / PIN / Password / CVV request
  // ---------------------------------------------------------------------------

  static final RegExp _credentialTokenPattern = RegExp(
    r'\b(?:otp|one[\s-]?time[\s-]?(?:pin|pass(?:word|code)?)|mpin|m-pin|tpin|cvv|cvc|passcode|password|pin\s*code|atm\s*pin|(?:4|6)[\s-]?digit\s*(?:pin|code)|verification\s*code|security\s*code|secret\s*code|login\s*details|login\s*credentials)\b|\b(?:your|ang|ng|yung|ung)\s+pin\b|\bpin\s+(?:mo|nyo|niyo|number)\b',
    caseSensitive: false,
  );

  static final RegExp _negatedShareWarningPattern = RegExp(
    r'\b(?:never|do\s+not|don\x27?t|huwag(?:\s+po)?|wag(?:\s+po)?)\s+(?:ever\s+)?(?:share|give|send|disclose|reveal|tell|provide|reply|forward|enter|ibigay|i-?share|i-?send|sabihin|ipasa)\b[^.!?\n]*|\bwill\s+never\s+ask\b[^.!?\n]*',
    caseSensitive: false,
  );

  static final RegExp _otpRequestCuePattern = RegExp(
    r'\b(?:send|isend|i-?send|paki-?send|pakisend|reply(?:\s+with)?|ireply|i-?reply|paki-?reply|share|ishare|i-?share|give(?:\s+us|\s+me)?|ibigay|paki-?bigay|pakibigay|enter|ienter|i-?enter|input|type|i-?type|submit|provide|key\s+in|tell\s+(?:us|me)|sabihin|ipasa|i-?pasa|forward|i-?forward|ilagay|lagay|fill\s+(?:in|out)|kailangan\s+(?:ang|ng|namin)\s+(?:otp|pin|mpin|password|code|cvv)|need\s+(?:your|the)\s+(?:otp|pin|mpin|password|code|cvv)|(?:confirm|verify)\s+(?:your|the)\s+(?:otp|pin|mpin|password|code|cvv))\b',
    caseSensitive: false,
  );

  String? _evaluateOtpRequest(
    String text, {
    required bool hasSuspiciousOrNonOfficialLink,
  }) {
    if (text.isEmpty) return null;
    final tokenMatch = _credentialTokenPattern.firstMatch(text);
    if (tokenMatch == null) return null;

    if (hasSuspiciousOrNonOfficialLink) {
      return tokenMatch.group(0);
    }

    // Strip protective "Never share / Huwag ibigay" clauses before checking
    // for an active request to hand over the OTP/PIN/password.
    final withoutProtectiveWarnings = text.replaceAll(
      _negatedShareWarningPattern,
      ' ',
    );

    final requestMatch = _otpRequestCuePattern.firstMatch(
      withoutProtectiveWarnings,
    );
    if (requestMatch != null) {
      return tokenMatch.group(0);
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 1b: Malicious .apk Installer / Android Sideloading Trap
  // ---------------------------------------------------------------------------

  static final RegExp _apkUrlOrFilePattern = RegExp(
    r'(?:https?:\/\/[^\s<>"]+?\.apk(?:[?#][^\s<>"]*)?|\b[a-z0-9][a-z0-9._-]{1,60}\.apk\b)',
    caseSensitive: false,
  );

  static final RegExp _apkInstallActionPattern = RegExp(
    r'\b(?:download|i-?download|idownload|install|i-?install|iinstall|update|i-?update|sideload|open\s+the\s+file|buksan\s+ang\s+file|allow\s+unknown|install\s+unknown\s+apps?|unknown\s+sources?|accessibility(?:\s+permission|\s+service|\s+access)?)\b',
    caseSensitive: false,
  );

  static final RegExp _sideloadPermissionLurePattern = RegExp(
    r'\b(?:install\s+unknown\s+apps?|allow\s+(?:from\s+this\s+source|unknown\s+sources?)|enable\s+accessibility(?:\s+permission|\s+service)?|accessibility\s+permission)\b',
    caseSensitive: false,
  );

  String? _evaluateMaliciousApk(
    String text, {
    required List<InspectedUrl> urls,
  }) {
    if (text.isEmpty) return null;

    // Direct .apk download URL is always high-risk in SMS/chat.
    for (final url in urls) {
      if (!url.isOfficial &&
          RegExp(r'\.apk(?:[?#]|$)', caseSensitive: false).hasMatch(url.raw)) {
        return _trimSnippet(url.raw);
      }
    }

    final apkFileMatch = _apkUrlOrFilePattern.firstMatch(text);
    if (apkFileMatch != null &&
        (urls.any((u) => !u.isOfficial) ||
            _apkInstallActionPattern.hasMatch(text))) {
      return _trimSnippet(apkFileMatch.group(0)!);
    }

    final permissionLure = _sideloadPermissionLurePattern.firstMatch(text);
    if (permissionLure != null &&
        (_apkInstallActionPattern.hasMatch(text) ||
            urls.any((u) => !u.isOfficial))) {
      return _trimSnippet(permissionLure.group(0)!);
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 1a: Crypto Seed Phrase / Wallet Drainer Trap (Global + PH)
  // ---------------------------------------------------------------------------

  static final RegExp _seedPhrasePattern = RegExp(
    r'\b(?:seed\s*phrase|secret\s+recovery\s+phrase|recovery\s+phrase|mnemonic\s+phrase|private\s+key|(?:12|24)[\s-]?word\s+(?:phrase|seed|recovery|backup))\b',
    caseSensitive: false,
  );

  static final RegExp _walletDrainerPattern = RegExp(
    r'\b(?:connect\s+(?:your\s+)?wallet|validate\s+(?:your\s+)?wallet|sync(?:hronize)?\s+(?:your\s+)?wallet|rectify\s+(?:your\s+)?wallet|claim\s+(?:your\s+)?(?:airdrop|tokens?|usdt|eth|btc|bonus)|wallet\s+compromised|unauthorized\s+withdrawal\s+(?:of|from)\s+(?:\d|usdt|btc|eth|binance|coinbase|okx|bybit))\b',
    caseSensitive: false,
  );

  String? _evaluateCryptoWalletSeed(
    String text, {
    required bool hasSuspiciousLink,
  }) {
    if (text.isEmpty) return null;
    final withoutProtective = text.replaceAll(_negatedShareWarningPattern, ' ');
    final seed = _seedPhrasePattern.firstMatch(withoutProtective);
    if (seed != null &&
        (hasSuspiciousLink ||
            _otpRequestCuePattern.hasMatch(withoutProtective) ||
            RegExp(
              r'\b(?:import|restore|verify|confirm|sync|wallet|metamask|trust\s*wallet|binance|coinbase|okx|bybit|coins\.ph)\b',
              caseSensitive: false,
            ).hasMatch(withoutProtective))) {
      return _trimSnippet(seed.group(0)!);
    }
    final drainer = _walletDrainerPattern.firstMatch(text);
    if (drainer != null &&
        (hasSuspiciousLink ||
            RegExp(
              r'\b(?:airdrop|metamask|trust\s*wallet|binance|coinbase|okx|bybit|usdt|trc20|erc20|web3|defi)\b',
              caseSensitive: false,
            ).hasMatch(text))) {
      return _trimSnippet(drainer.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 1c: Remote Access / Screen-Share Scam (AnyDesk / TeamViewer / RustDesk)
  // ---------------------------------------------------------------------------

  static final RegExp _remoteAppPattern = RegExp(
    r'\b(?:anydesk|any\s*desk|teamviewer|team\s*viewer|rustdesk|quicksupport|airdroid|ultraviewer|splashtop|screen[\s-]?shar(?:e|ing))\b',
    caseSensitive: false,
  );

  static final RegExp _remoteScamActionPattern = RegExp(
    r'\b(?:install|i-?install|download|i-?download|code|address|9[\s-]?digit|id\s+number|bank|bangko|fraud|unauthorized|cancel\s+(?:the\s+)?(?:charge|transaction|transfer)|refund|support|agent|helpdesk|verify|secure\s+your\s+account|gcash|maya|bdo|bpi|unionbank|metrobank|security\s*bank|paypal)\b',
    caseSensitive: false,
  );

  String? _evaluateRemoteAccessScam(String text) {
    if (text.isEmpty) return null;
    final app = _remoteAppPattern.firstMatch(text);
    if (app == null) return null;
    if (_remoteScamActionPattern.hasMatch(text)) {
      return _trimSnippet(app.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 2b: Advanced URL Obfuscation (@ spoof, abused free hosts, executables,
  //          zero-width invisible characters)
  // ---------------------------------------------------------------------------

  static final RegExp _dangerousPayloadExtPattern = RegExp(
    r'(?:https?:\/\/[^\s<>"]+?\.(?:exe|scr|msi|bat|cmd|ps1|vbs|jar|dmg)(?:[?#][^\s<>"]*)?|\b[a-z0-9][a-z0-9._-]{1,60}\.(?:exe|scr|msi|bat)\b)',
    caseSensitive: false,
  );

  String? _evaluateUrlObfuscationThreat(
    String text, {
    required List<InspectedUrl> urls,
    required List<InspectedUrl> abusedFreeHostUrls,
    required bool hasZeroWidthEvasion,
    required bool hasPhishingContext,
  }) {
    for (final u in urls) {
      if (u.hasAtSymbolSpoof) {
        return _trimSnippet(u.raw);
      }
    }
    if (abusedFreeHostUrls.isNotEmpty && hasPhishingContext) {
      return _trimSnippet(abusedFreeHostUrls.first.raw);
    }
    final payloadMatch = _dangerousPayloadExtPattern.firstMatch(text);
    if (payloadMatch != null &&
        (urls.any((u) => !u.isOfficial) ||
            _apkInstallActionPattern.hasMatch(text) ||
            hasPhishingContext)) {
      return _trimSnippet(payloadMatch.group(0)!);
    }
    if (hasZeroWidthEvasion && hasPhishingContext) {
      return 'Hidden zero-width characters detected';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 2c: Online Gambling / Scatter / Illegal PH Casino Spam
  // ---------------------------------------------------------------------------

  static final RegExp _gamblingStrongBrandOrCuePattern = RegExp(
    r'\b(?:jili|jiliko|jilibet|pg\s*soft|super\s*ace|golden\s*empire|fortune\s*gems|unli[\s-]?scatter|scatter(?:\s+(?:game|slot|slots|bonus|promo|win|dito|na|now))?|online\s*casino|live\s*casino|e[\s-]?sabong|online\s*sabong|talpak(?:an)?|color\s*game|tongits\s*(?:cash|online|bet)|slot\s*machine|jili\s*slots?|online\s*slots?|pogo|vip\s+agent|casino\s+agent|panaloko|phwin|philwin|phlwin|phdream|okbet|747\s*live|bingo\s*plus|bingoplus)\b',
    caseSensitive: false,
  );

  static final RegExp _gamblingGeneralCuePattern = RegExp(
    r'\b(?:scatter|slots?|casino|sabong|talpak|roulette|baccarat|betting|taya\s+na|bet\s+now)\b',
    caseSensitive: false,
  );

  static final RegExp _gamblingPromoHookPattern = RegExp(
    r'\b(?:free\s*(?:p|php|₱)?\s*(?:50|88|100|128|150|188|200|288|300|500|777|888|1000|bonus|credit|credits|spin|spins|coins?)|unli[\s-]?(?:scatter|cash[\s-]?out|withdrawal|bonus|panalo|spin)|first\s+deposit\s+bonus|welcome\s+bonus|rebate|cash[\s-]?in|cash[\s-]?out|withdraw\s+(?:via|thru|through|sa)\s+(?:gcash|maya)|gcash\s+(?:cash[\s-]?in|cash[\s-]?out|deposit|payout)|auto\s*cash[\s-]?out|register\s+(?:now|here|na|dito)|claim\s+(?:free|bonus|now)|vip\s+(?:agent|bonus|member|slot|code)|malambot\s+(?:ang\s+)?(?:slot|scatter|jili)|paldo|taya\s+na|bet\s+now|mag[\s-]?deposit|min(?:imum)?\s*deposit)\b',
    caseSensitive: false,
  );

  ({bool isStrong, String snippet})? _evaluateOnlineGamblingSpam(
    String text, {
    required List<InspectedUrl> gamblingUrls,
    required bool hasNonOfficialLink,
  }) {
    if (gamblingUrls.isNotEmpty) {
      return (isStrong: true, snippet: _trimSnippet(gamblingUrls.first.raw));
    }
    if (text.isEmpty) return null;

    final strongCue = _gamblingStrongBrandOrCuePattern.firstMatch(text);
    final hasPromo = _gamblingPromoHookPattern.hasMatch(text);

    if (hasNonOfficialLink) {
      if (strongCue != null) {
        return (isStrong: true, snippet: _trimSnippet(strongCue.group(0)!));
      }
      final generalCue = _gamblingGeneralCuePattern.firstMatch(text);
      if (generalCue != null && hasPromo) {
        return (isStrong: true, snippet: _trimSnippet(generalCue.group(0)!));
      }
    }

    // Soft weight (+25) when strong multi-cue gambling promo appears without a link.
    if (strongCue != null && hasPromo) {
      return (isStrong: false, snippet: _trimSnippet(strongCue.group(0)!));
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 2e: Pekeng Online Loan Blast & OLA Debt-Shaming Harassment
  // ---------------------------------------------------------------------------

  static final RegExp _unsolicitedLoanOfferPattern = RegExp(
    r'\b(?:pre[\s-]?approved\s+(?:cash\s+)?loan|instant\s+(?:cash\s+)?loan|fast\s+cash\s+loan|zero[\s-]?collateral|no[\s-]?collateral|walang\s+kolateral|approved\s+loan\s+limit|loan\s+limit\s+(?:of|up\s+to)|mabilis\s+na\s+pautang|pautang\s+online|cash\s+loan\s+(?:approved|ready|up\s+to)|online\s+(?:cash\s+)?loan.{0,40}(?:valid\s+id|5\s*mins?|instant|fast|no\s+collateral|zero\s+collateral)|withdraw\s+your\s+(?:approved\s+)?loan|loan\s+disbursement\s+ready)\b',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _loanActionCuePattern = RegExp(
    r'\b(?:apply\s+now|claim\s+now|withdraw\s+now|download|install|click|register|pindutin|buksan|valid\s+id\s+lang|5\s*mins?\s+approval|instant\s+approval)\b',
    caseSensitive: false,
  );

  static final RegExp _olaHarassmentShamingPattern = RegExp(
    r'\b(?:(?:contact|text|message|call|i-?te-?text|itetext|ititext|i-?text|itext|tawagan)\s+(?:all\s+)?(?:your\s+|ang\s+lahat\s+ng\s+|lahat\s+ng\s+)?(?:contacts?|phonebook|contact\s+list|employer|co[\s-]?workers?|katrabaho|family)|(?:post|i-?post|ipost)\s+(?:your\s+|namin\s+ang\s+)?(?:id|selfie|photo|picture|face|mukha|pangalan|name)\b.{0,45}\b(?:fb|facebook|social\s+media|group|page|online|scammer)|(?:fb|facebook)\s+shaming|barangay\s+shaming|ipapa-?barangay|ipapahiya|ipahiya|wanted\s+poster|scammer\s+post|(?:overdue|unpaid|ola)\s+(?:loan|utang|debt|balance)\b.{0,65}\b(?:phonebook|contact\s+list|contacts?|facebook|fb|barangay|estafa|small\s+claims|warrant|pulis|police|shame|ipapahiya|post\s+your)|(?:estafa|small\s+claims)\b.{0,55}\b(?:loan|utang|overdue|unpaid|debt|bayad|pay\s+today|settle\s+today))\b',
    caseSensitive: false,
    dotAll: true,
  );

  String? _evaluateOlaLoanHarassment(
    String text, {
    required bool hasSuspiciousLink,
  }) {
    if (text.isEmpty) return null;

    final harassment = _olaHarassmentShamingPattern.firstMatch(text);
    if (harassment != null) {
      return _trimSnippet(harassment.group(0)!);
    }

    final loanOffer = _unsolicitedLoanOfferPattern.firstMatch(text);
    if (loanOffer != null &&
        (hasSuspiciousLink || _loanActionCuePattern.hasMatch(text))) {
      return _trimSnippet(loanOffer.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 2f: Wrong-Send Refund Trap & Money Mule Recruitment (RA 12010 AFASA)
  // ---------------------------------------------------------------------------

  static final RegExp _wrongSendCuePattern = RegExp(
    r'\b(?:na[\s-]?wrong\s*send|wrong\s*send|maling\s+(?:send|padala|transfer|number)|nagkamali\s+(?:ng\s+)?(?:send|padala|transfer)|accidentally\s+(?:sent|transferred)|sent\s+(?:money|cash|funds|gcash|maya|(?:p|php|₱)\s*\d[\d,]*)\b.{0,35}\b(?:by\s+mistake|accidentally|wrong\s+number|wrong\s+account))\b',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _wrongSendRefundCuePattern = RegExp(
    r'\b(?:paki-?balik|pakibalik|ibalik|i-?balik|balik\s+(?:mo|po|nyo|niyo|lang|naman)|refund|send\s+(?:it\s+)?back|return\s+(?:the\s+)?(?:money|cash|funds|amount)|paki-?send\s+(?:sa|dito|back)|ibang\s+number|different\s+number|another\s+number|isa\s+kong\s+number|gcash|maya|bank|transfer|pera)\b|(?:p|php|₱)\s*\d[\d,]*',
    caseSensitive: false,
  );

  static final RegExp _moneyMuleOfferPattern = RegExp(
    r'\b(?:(?:rent(?:ing)?|buy(?:ing)?|bilhin|bibilhin|upa(?:han)?|pa-?upa|hiram(?:in)?|looking\s+for|need(?:ed)?|paying\s+(?:p|php|₱)?\s*\d[\d,]*)\b.{0,50}\b(?:verified\s+)?(?:gcash|g-cash|maya|paymaya|gotyme|seabank|bdo|bpi|unionbank|bank|e-?wallet|crypto|binance)\s+accounts?|(?:verified\s+)?(?:gcash|g-cash|maya|paymaya|gotyme|seabank|bank|e-?wallet)\s+accounts?\b.{0,45}\b(?:for\s+rent|rent(?:ing)?|for\s+sale|buy(?:ing)?|bilhin|upahan|pa-?upa|weekly|daily|monthly|passive\s+income|commission|we\s+pay)|(?:use|gamitin)\s+(?:your|ang)\s+(?:gcash|maya|bank)\s+account\s+(?:to\s+receive|para\s+tumanggap|for\s+payouts|for\s+commission)|money\s+mule|account\s+rental|gcash\s+rental|bank\s+account\s+rental|rent\s+(?:your|a)\s+(?:verified\s+)?(?:gcash|maya|bank))\b',
    caseSensitive: false,
    dotAll: true,
  );

  String? _evaluateWrongSendMoneyMule(String text) {
    if (text.isEmpty) return null;

    final mule = _moneyMuleOfferPattern.firstMatch(text);
    if (mule != null) {
      return _trimSnippet(mule.group(0)!);
    }

    final wrongSend = _wrongSendCuePattern.firstMatch(text);
    if (wrongSend != null && _wrongSendRefundCuePattern.hasMatch(text)) {
      return _trimSnippet(wrongSend.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 3b: Bank / Telco Expiring Points & Rewards Smishing (IMSI-catcher wave)
  // ---------------------------------------------------------------------------

  static final RegExp _pointsRewardCuePattern = RegExp(
    r'\b(?:(?:credit\s+card|bank|bdo|bpi|metrobank|unionbank|rcbc|security\s*bank|eastwest|globe|smart|maya|gcash|loyalty|reward|rewards|giga)\s*points?|giga\s*points|globe\s+rewards|bdo\s+rewards|bpi\s+points|mabuhay\s+miles|reward\s+balance)\b',
    caseSensitive: false,
  );

  static final RegExp _pointsRedeemExpiryPattern = RegExp(
    r'\b(?:expir(?:e|es|ing)|mag-?e?expire|forfeit(?:ed)?|redeem|i-?redeem|claim\s+(?:your\s+)?(?:gift|points?|reward|cashback)|exchange\s+(?:for|your)|convert\s+to\s+cash)\b',
    caseSensitive: false,
  );

  String? _evaluateBankPointsRewardsPhish(
    String text, {
    required bool hasSuspiciousLink,
  }) {
    if (text.isEmpty) return null;
    final points = _pointsRewardCuePattern.firstMatch(text);
    if (points == null) return null;
    if (hasSuspiciousLink && _pointsRedeemExpiryPattern.hasMatch(text)) {
      return _trimSnippet(points.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 3c: Government, LTO/MMDA, RFID Toll, eTravel/DFA & Utility Disconnection Traps
  // ---------------------------------------------------------------------------

  static final RegExp _govUtilityThreatPattern = RegExp(
    r'\b(?:traffic\s+violation|unpaid\s+(?:(?:p|php|₱)\s*\d[\d,.]*\s+)?(?:violation|fine|ticket|penalty|toll(?:\s+(?:fee|balance))?|rfid(?:\s+balance)?|electricity|water|bill|tax)|ncap\s+(?:violation|notice|fine)|mmda\s+(?:violation|ticket|fine|notice|ncap|no[\s-]?contact)|driver\x27?s?\s+license\s+(?:will\s+be\s+)?(?:suspended|revoked)|disconnection\s+(?:notice|warning|today|within)|power\s+(?:cut|disconnection)|water\s+(?:cut|disconnection)|putol\s+(?:ng\s+)?(?:kuryente|tubig)|sim\s+(?:card\s+)?(?:will\s+be\s+)?(?:deactivated|blocked|suspended|expired)|sim\s+registration\s+(?:expired|failed|suspended)|tax\s+(?:delinquency|warrant|evasion)|nbi\s+(?:hit|warrant|subpoena|case)|arrest\s+warrant|subpoena|(?:easytrip|autosweep|rfid|toll)(?:\s+(?:account|tag|sticker|card|balance))?\s+(?:will\s+be\s+|has\s+been\s+|is\s+)?(?:deactivated|suspended|blocked|expired|disabled|negative|unpaid|overdue)|(?:deactivate|deactivation|suspend|block)\s+(?:of\s+)?(?:your\s+)?(?:easytrip|autosweep|rfid)|rfid\s+deactivation|toll\s+(?:fee|balance|violation|penalty|bill)\s+(?:due|overdue|unpaid|notice|warning)|(?:etravel|e-travel)\s+(?:fee|payment|registration\s+fee|qr\s+fee|charge|processing\s+fee|expired)|(?:pay|bayad|bayaran|settle)\s+(?:for\s+)?(?:your\s+)?(?:etravel|e-travel|dfa\s+passport|passport\s+appointment|national\s+id|philsys)|(?:dfa|passport)\s+(?:appointment|application|renewal|processing|release|delivery)\s+(?:(?:is|was|has\s+been|will\s+be)\s+)?(?:fee|payment|expired|cancelled|canceled|on\s+hold|suspended)|(?:dfa|passport)\b.{0,45}\b(?:processing\s+fee|appointment\s+fee|renewal\s+fee|delivery\s+fee)|passport\s+(?:will\s+be\s+|has\s+been\s+)?(?:cancelled|canceled|suspended|revoked|invalidated))\b',
    caseSensitive: false,
    dotAll: true,
  );

  String? _evaluateGovUtilityImpersonation(
    String text, {
    required BrandDomainInfo? brand,
    required bool hasSuspiciousLink,
  }) {
    if (text.isEmpty) return null;
    final threat = _govUtilityThreatPattern.firstMatch(text);
    if (threat == null) return null;
    final isGovUtilityTelco = brand != null &&
        (brand.category == 'government' ||
            brand.category == 'utility' ||
            brand.category == 'telco');
    if (hasSuspiciousLink ||
        (isGovUtilityTelco &&
            RegExp(
              r'\b(?:pay\s+now|settle\s+(?:now|immediately|today)|bayad|bayaran|within\s+\d+\s*(?:hours?|hrs?|mins?)|click|link|verify)\b',
              caseSensitive: false,
            ).hasMatch(text))) {
      return _trimSnippet(threat.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 3d: Social Media Copyright Takedown, Apple iCloud & Subscription Phish
  // ---------------------------------------------------------------------------

  static final RegExp _socialCopyrightOrBillingPattern = RegExp(
    r'\b(?:copyright\s+(?:infringement|violation|strike|claim)|trademark\s+(?:infringement|violation)|community\s+(?:standards|guidelines)\s+violation|page\s+(?:will\s+be\s+|has\s+been\s+)?(?:permanently\s+)?(?:deleted|unpublished|disabled|restricted|removed)|submit\s+(?:an?\s+)?appeal|request\s+review|apple\s+id\s+(?:locked|suspended|disabled)|your\s+lost\s+(?:iphone|ipad|macbook)\s+(?:has\s+been\s+|was\s+)?(?:found|located)|find\s+my\s+iphone\s+alert|(?:netflix|spotify|amazon|paypal|icloud|apple\s+pay|microsoft\s+365)\b.{0,70}\b(?:payment\s+(?:failed|declined)|billing\s+(?:failed|error|issue|update)|membership\s+(?:on\s+hold|suspended)|unauthorized\s+(?:charge|payment|purchase|transaction)))\b',
    caseSensitive: false,
    dotAll: true,
  );

  String? _evaluateSocialAccountTakedown(
    String text, {
    required BrandDomainInfo? brand,
    required bool hasSuspiciousLink,
  }) {
    if (text.isEmpty) return null;
    final match = _socialCopyrightOrBillingPattern.firstMatch(text);
    if (match == null) return null;
    final isIntlPlatform = brand != null &&
        (brand.category == 'social' ||
            brand.category == 'tech' ||
            brand.category == 'subscription' ||
            brand.key == 'paypal' ||
            brand.key == 'amazon');
    if (hasSuspiciousLink || isIntlPlatform) {
      return _trimSnippet(match.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 8b: Pig Butchering (Crypto-Romance) & Sextortion Threats
  // ---------------------------------------------------------------------------

  static final RegExp _sextortionPattern = RegExp(
    r'\b(?:recorded\s+you\s+(?:on|via|through)\s+(?:your\s+)?(?:camera|webcam)|intimate\s+video|private\s+video|leak\s+(?:your\s+)?(?:video|photos?|nudes?)|send\s+to\s+all\s+your\s+contacts|pay\s+in\s+(?:btc|bitcoin|usdt|crypto)\s+or)\b',
    caseSensitive: false,
  );

  static final RegExp _pigButcheringPattern = RegExp(
    r'\b(?:sorry\s+wrong\s+number|wrong\s+number.{0,45}(?:fate|destiny|nice\s+to\s+meet|friends?|whatsapp|telegram)|my\s+(?:uncle|aunt|mentor|professor)\s+(?:teaches|works\s+in|has\s+inside|knows)\s+(?:crypto|usdt|gold|forex|trading|arbitrage)|short[\s-]?term\s+crypto\s+nodes?|usdt\s+arbitrage|liquidity\s+mining\s+profit|recharge\s+(?:usdt|your\s+account)\s+to\s+(?:unlock|withdraw)|pay\s+(?:tax|margin|verification\s+deposit)\s+to\s+withdraw)\b',
    caseSensitive: false,
    dotAll: true,
  );

  String? _evaluatePigButcheringRomance(
    String text, {
    required bool hasOffPlatformRedirect,
  }) {
    if (text.isEmpty) return null;
    final sextort = _sextortionPattern.firstMatch(text);
    if (sextort != null) {
      return _trimSnippet(sextort.group(0)!);
    }
    final pig = _pigButcheringPattern.firstMatch(text);
    if (pig != null) {
      return _trimSnippet(pig.group(0)!);
    }
    if (hasOffPlatformRedirect &&
        RegExp(
          r'\b(?:wrong\s+number|assistant\s+gave\s+me\s+the\s+wrong|crypto\s+mentor|trading\s+signals?)\b',
          caseSensitive: false,
        ).hasMatch(text)) {
      return 'Off-platform crypto/romance lure';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 3: Prize / Raffle / Ayuda Bait
  // ---------------------------------------------------------------------------

  static final RegExp _strongPrizePattern = RegExp(
    r'\b(?:congratulations|congrats|binabati\s+ka)\b.{0,90}\b(?:nanalo|panalo|won|winner|napili|selected|premyo|prize|raffle|ayuda|cash|jackpot|reward|bonus)\b|\b(?:nanalo|panalo)\s+(?:ka|po\s+kayo|ang\s+number|ang\s+sim|ng\s+(?:p|php|₱)?\s*\d)|\b(?:napili|selected|chosen)\s+(?:ang\s+)?(?:number|sim|mobile|cellphone|account)\b',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _prizeWordPattern = RegExp(
    r'\b(?:ayuda|cash\s+grant|cash\s+assistance|cash\s+prize|grand\s+prize|raffle|jackpot|sweepstakes|premyo|giveaway|unclaimed\s+(?:prize|reward|bonus)|lucky\s+winner|relief\s+payout|pcso\s+(?:draw|winner|prize|raffle)|dswd\s+(?:ayuda|grant|payout|cash)|loyalty\s+points?\s+(?:expir|redeem|claim))\b',
    caseSensitive: false,
  );

  static final RegExp _prizeBaitActionPattern = RegExp(
    r'\b(?:claim|i-?claim|iclaim|redeem|i-?redeem|winner|nanalo|napili|processing\s+fee|clearance\s+fee|tax\s+fee|delivery\s+fee|bayad|otp|register\s+now|p\s*\d[\d,]*|php\s*\d[\d,]*|₱\s*\d[\d,]*)\b',
    caseSensitive: false,
  );

  bool _hasPrizeWord(String text) =>
      _strongPrizePattern.hasMatch(text) || _prizeWordPattern.hasMatch(text);

  String? _evaluatePrizeBait(String text, {required bool hasSuspiciousLink}) {
    if (text.isEmpty) return null;
    final strong = _strongPrizePattern.firstMatch(text);
    if (strong != null) {
      return _trimSnippet(strong.group(0)!);
    }
    final prizeWord = _prizeWordPattern.firstMatch(text);
    if (prizeWord != null &&
        (hasSuspiciousLink || _prizeBaitActionPattern.hasMatch(text))) {
      return _trimSnippet(prizeWord.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 4: Parcel / Delivery Fee Link
  // ---------------------------------------------------------------------------

  static final RegExp _parcelCuePattern = RegExp(
    r'\b(?:parcel|package|delivery|padala|shipment|courier|phlpost|philpost|jnt|jtexpress|lbc|flash\s*express|ninja\s*van|ninjavan|dhl|fedex|ups\b|usps|aramex|customs|sorting\s+hub|warehouse|redelivery|re-delivery|waybill)\b|j\s*&\s*t',
    caseSensitive: false,
  );

  static final RegExp _parcelProblemOrActionPattern = RegExp(
    r'\b(?:incomplete\s+address|invalid\s+address|wrong\s+address|missing\s+address|unable\s+to\s+deliver|cannot\s+be\s+delivered|failed\s+delivery|delivery\s+failed|held\s+at|on\s+hold|detained|customs|redelivery|re-delivery|reschedule|update\s+(?:your\s+)?address|confirm\s+(?:your\s+)?address|verify\s+(?:your\s+)?address|bayad|pay\b|fee\b|charge\b|returned\s+to\s+sender)\b',
    caseSensitive: false,
  );

  static final RegExp _parcelFeeDemandPattern = RegExp(
    r'\b(?:redelivery\s+fee|re-delivery\s+fee|customs\s+fee|clearance\s+fee|handling\s+fee|storage\s+fee|pay\s+(?:p|php|₱)\s*\d|bayaran\s+ang)\b',
    caseSensitive: false,
  );

  bool _hasParcelCue(String text) => _parcelCuePattern.hasMatch(text);

  String? _evaluateParcelFeeLink(
    String text, {
    required bool hasSuspiciousLink,
  }) {
    if (text.isEmpty) return null;
    final parcel = _parcelCuePattern.firstMatch(text);
    if (parcel == null) return null;

    final feeMatch = _parcelFeeDemandPattern.firstMatch(text);
    if (feeMatch != null) {
      return _trimSnippet(feeMatch.group(0)!);
    }

    if (hasSuspiciousLink) {
      final problem = _parcelProblemOrActionPattern.firstMatch(text);
      if (problem != null) {
        return _trimSnippet(problem.group(0)!);
      }
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 5: "Bagong Number Ko 'To" + Money / Emergency Request
  // ---------------------------------------------------------------------------

  static final RegExp _newNumberCuePattern = RegExp(
    r'\b(?:bagong\s+(?:number|num|sim)|bago\s+(?:ko|kong)\s+(?:number|num|sim)|new\s+(?:number|num|sim)|roaming\s+number|ibang\s+number|nasira\s+(?:ang\s+|yung\s+)?(?:phone|cp|cellphone)|nawala\s+(?:ang\s+|yung\s+)?(?:phone|cp|cellphone)|lost\s+my\s+phone|broke(?:n)?\s+(?:my\s+)?phone|phone\s+(?:is\s+)?broken|save\s+(?:mo\s+to|my\s+new)|paki-?save\s+(?:ang\s+)?(?:bagong|new)|(?:anak|ate|kuya|tita|tito|pamangkin|pinsan)\s+mo\s+(?:to|ito))\b',
    caseSensitive: false,
  );

  static final RegExp _moneyHelpCuePattern = RegExp(
    r'\b(?:pahiram|hiram|pautang|utang|padala|papadala|pasend|pa-?send|send\s+(?:money|cash|ka|muna)|paload|pa-?load|gcash|maya|bank\s+transfer|transfer|bayaran\s+ko|ibalik\s+ko|balik\s+ko|need\s+(?:money|cash)|kailangan\s+(?:ng\s+)?pera|kulang\s+(?:pera|pambayad)|pambayad|pambili|pang-?hospital|emergency|ospital|hospital|na-?ospital|naaksidente|accident)\b|(?:p|php|₱)\s*\d[\d,]*|\b\d{1,3},\d{3}\b',
    caseSensitive: false,
  );

  String? _evaluateNewNumberMoney(String text) {
    if (text.isEmpty) return null;
    final identityMatch = _newNumberCuePattern.firstMatch(text);
    if (identityMatch == null) return null;
    final moneyMatch = _moneyHelpCuePattern.firstMatch(text);
    if (moneyMatch == null) return null;
    return _trimSnippet(identityMatch.group(0)!);
  }

  // ---------------------------------------------------------------------------
  // Rule 6: Urgency / Threat / Panic Pressure
  // ---------------------------------------------------------------------------

  static final RegExp _urgencyThreatPattern = RegExp(
    r'\b(?:account\s+(?:will\s+be\s+|has\s+been\s+|is\s+)?(?:suspended|blocked|deactivated|frozen|locked|terminated|restricted|closed|disabled|banned|on\s+hold)|(?:will\s+be\s+|has\s+been\s+|permanently\s+)?(?:suspended|deactivated|blocked|frozen|terminated|locked)|ma-?suspend|masususpend|ma-?block|mablock|ma-?deactivate|ma-?freeze|ma-?lock|within\s+\d+\s*(?:hours?|hrs?|mins?|minutes?)|in\s+\d+\s*(?:hours?|hrs?)|loob\s+ng\s+\d+\s*(?:oras|minuto|hours?)|expir(?:e|es|ing)\s+(?:today|tonight|soon|in\s+\d+|within)|mag-?e?expire\s+(?:ngayon|mamaya|bukas)|verify\s+(?:now|immediately|asap|today)|act\s+(?:now|immediately|fast)|(?:i-?)?claim\s+(?:now|immediately|today)|update\s+(?:now|immediately)|pay\s+(?:now|immediately)|urgent\s+(?:notice|action|alert|warning|update)|immediate\s+action|final\s+(?:warning|notice|reminder)|last\s+(?:warning|notice|chance)|huling\s+babala|agarang\s+aksyon|limited\s+slots?|last\s+slots?|ubusan\s+ng\s+slot|ngayon\s+din|agad-?agad|legal\s+action|warrant\s+of\s+arrest|arrest\s+warrant|subpoena|kakasuhan|may\s+kaso|demand\s+letter|court\s+order|file\s+a\s+case|estafa\s+case)\b',
    caseSensitive: false,
  );

  static final RegExp _emotionalEmergencyPattern = RegExp(
    r'\b(?:emergency\s+(?:lang|po|need|agad|pambili|pang-?gamot|pang-?ospital|gamot|para\s+sa)|nasa\s+(?:ospital|hospital)|na-?ospital|naaksidente|hospital\s+emergency)\b',
    caseSensitive: false,
  );

  String? _evaluateUrgencyThreat(
    String text, {
    required bool hasMoneyOrFamilyContext,
  }) {
    if (text.isEmpty) return null;
    final threat = _urgencyThreatPattern.firstMatch(text);
    if (threat != null) {
      return _trimSnippet(threat.group(0)!);
    }
    if (hasMoneyOrFamilyContext) {
      final emergency = _emotionalEmergencyPattern.firstMatch(text);
      if (emergency != null) {
        return _trimSnippet(emergency.group(0)!);
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 8: Job / Like-and-Earn Task Scam
  // ---------------------------------------------------------------------------

  static final RegExp _explicitTaskScamPattern = RegExp(
    r'\b(?:like[\s-]+(?:and|&|n)[\s-]+earn|subscribe[\s-]+(?:and|&|n)[\s-]+earn|watch[\s-]+(?:and|&|n)[\s-]+earn|follow[\s-]+(?:and|&|n)[\s-]+earn|pag-?like\s+ng\s+(?:video|videos|post|posts|page|tiktok|youtube)|easy\s+(?:online\s+)?tasks?|simple\s+(?:online\s+)?tasks?|merchant\s+task|vip\s+task|recharge\s+task|commission\s+task|grab\s+order\s+task|app\s+review\s+task)\b',
    caseSensitive: false,
  );

  static final RegExp _jobOfferPattern = RegExp(
    r'\b(?:hiring|part[\s-]?time|wfh|work\s+from\s+home|online\s+job|home[\s-]?based\s+job|sideline|extra\s+income|daily\s+(?:income|salary|pay|wage|payout)|kumita\s+ng|araw-?araw|per\s+day|hr\s+(?:manager|assistant|department|recruiter)|receptionist)\b',
    caseSensitive: false,
  );

  static final RegExp _chatRecruitPattern = RegExp(
    r'\b(?:telegram|whatsapp|viber)\b|t\.me\/|wa\.me\/',
    caseSensitive: false,
  );

  static final RegExp _dailyIncomeRangePattern = RegExp(
    r'(?:p|php|₱)\s*[1-9]\d{2,3}(?:,\d{3})?\s*(?:-|–|to)\s*(?:p|php|₱)?\s*\d[\d,]*\s*(?:daily|per\s+day|a\s+day|araw-?araw)?',
    caseSensitive: false,
  );

  String? _evaluateJobTaskScam(
    String text, {
    required bool hasOffPlatformRedirect,
  }) {
    if (text.isEmpty) return null;
    final explicit = _explicitTaskScamPattern.firstMatch(text);
    if (explicit != null) {
      return _trimSnippet(explicit.group(0)!);
    }

    final job = _jobOfferPattern.firstMatch(text);
    if (job != null &&
        (hasOffPlatformRedirect ||
            _chatRecruitPattern.hasMatch(text) ||
            _dailyIncomeRangePattern.hasMatch(text))) {
      return _trimSnippet(job.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 9: Investment Doubling / Guaranteed Profit
  // ---------------------------------------------------------------------------

  static final RegExp _investmentDoublingPattern = RegExp(
    r'\b(?:double\s+(?:your\s+)?(?:money|cash|investment|capital|income|funds)|doble(?:\s+ang)?\s+(?:pera|puhunan|kita|balik|income)|triple\s+(?:your\s+)?money|guaranteed\s+(?:profit|returns?|income|payout|roi|earnings)|siguradong\s+(?:kita|tubo|balik|payout|profit)|sure\s+(?:profit|kita|income|return|payout)|walang\s+talo|risk[\s-]+free\s+(?:profit|returns?|invest(?:ment|ing)?|income|trading)|zero[\s-]+risk\s+(?:profit|returns?|invest(?:ment|ing)?|income|trading)|100%\s+(?:profit|return|guaranteed)|fixed\s+daily\s+(?:profit|return|roi))\b|\b(?:x[2-9]|[2-9]x)\b.{0,45}\b(?:money|pera|puhunan|profit|kita|return|balik|payout|invest|hours?|oras|days?|araw)\b|\b(?:invest|puhunan)\s+(?:p|php|₱)?\s*\d[\d,]*.{0,35}\b(?:balik|get|return|earn|profit|payout|receive|tubo)\s+(?:p|php|₱)?\s*\d[\d,]*|\b(?:50|100|200|300|500)%\s*(?:profit|return|roi|kita|interest)\b.{0,40}\b(?:hours?|hrs?|oras|days?|araw|week|linggo|daily|instant)\b',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _fastPayoutPattern = RegExp(
    r'\b(?:fast\s+payout|instant\s+payout|gcash\s+payout\s+agad|daily\s+payout|auto\s+payout)\b',
    caseSensitive: false,
  );

  static final RegExp _investmentContextPattern = RegExp(
    r'\b(?:invest|investment|puhunan|paluwagan|slots?|crypto|bitcoin|btc|usdt|forex|trading|roi|capital|profit|kita|tubo)\b',
    caseSensitive: false,
  );

  String? _evaluateInvestmentDoubling(String text) {
    if (text.isEmpty) return null;
    final direct = _investmentDoublingPattern.firstMatch(text);
    if (direct != null) {
      return _trimSnippet(direct.group(0)!);
    }
    final fastPayout = _fastPayoutPattern.firstMatch(text);
    if (fastPayout != null && _investmentContextPattern.hasMatch(text)) {
      return _trimSnippet(fastPayout.group(0)!);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Rule 11 & Shortlink Helpers
  // ---------------------------------------------------------------------------

  static final RegExp _financialContextPattern = RegExp(
    r'\b(?:gcash|g-cash|maya|paymaya|coins\.ph|bdo|bpi|metrobank|unionbank|landbank|rcbc|security\s*bank|securitybank|gotyme|seabank|cimb|tonik|aub|bankcom|pnb|chinabank|eastwest|psbank|shopeepay|lazpay|paypal|wise|western\s+union|remitly|binance|coinbase|okx|bybit|metamask|trust\s*wallet|usdt|crypto|bitcoin|btc|bank|bangko|e-?wallet|wallet|account|credit\s+card|debit\s+card|atm\s*card|payment|bayad|bayaran|pay\b|billing|bill\b|loan|utang|balance|balanse|fund|funds|transfer|transaction|refund|cash[\s-]?out|cash[\s-]?in|payroll|tax|sss|pag-?ibig|pagibig|philhealth|lto|mmda|bir|nbi|ntc|dfa|etravel|e-travel|philsys|pagcor|easytrip|autosweep|rfid|toll|meralco|maynilad|manila\s+water|penalty|violation|fine|unpaid|disconnection|rewards?\s*points?|gigapoints|apple\s+pay|netflix)\b',
    caseSensitive: false,
  );

  static final RegExp _shortlinkActionPattern = RegExp(
    r'\b(?:click|verify|claim|i-?claim|login|log\s+in|sign\s+in|pay|bayad|update|register|unlock|confirm|redeem|track|buksan|pindutin|apply|install|download)\b',
    caseSensitive: false,
  );

  static final RegExp _promoActionLinkPattern = RegExp(
    r'\b(?:click|claim|i-?claim|iclaim|register|mag-?register|bonus|free|verify|i-?verify|login|log\s+in|sign\s+in|download|i-?download|cash|withdraw|update|redeem|i-?redeem|spin|apply|buksan|pindutin)\b',
    caseSensitive: false,
  );

  static final RegExp _mayaTagalogNoisePattern = RegExp(
    r'\bmaya[\s-]+maya\b',
    caseSensitive: false,
  );

  static final RegExp _globeWorldNoisePattern = RegExp(
    r'\b(?:around|across|over|the)\s+globe\b',
    caseSensitive: false,
  );

  static final RegExp _smartSenderPrefixPattern = RegExp(
    r'(?:^|\n)\s*smart\s*:',
    caseSensitive: false,
  );

  bool _hasFinancialContext(String text, BrandDomainInfo? brand) {
    if (brand != null &&
        (brand.isFinancial || brand.category == 'government')) {
      return true;
    }
    final cleaned = text.replaceAll(_mayaTagalogNoisePattern, ' ');
    return _financialContextPattern.hasMatch(cleaned);
  }

  // ---------------------------------------------------------------------------
  // Tailored Taglish Action Steps (never promises "100% safe/legit")
  // ---------------------------------------------------------------------------

  List<String> _buildActionSteps({
    required List<TriggeredFlag> flags,
    required RiskLevel riskLevel,
    required BrandDomainInfo? brand,
  }) {
    final steps = <String>[];
    final ruleIds = flags.map((f) => f.ruleId).toSet();

    void addStep(String step) {
      if (!steps.contains(step)) {
        steps.add(step);
      }
    }

    if (ruleIds.contains('otp_request')) {
      addStep(
        'Huwag kailanman ibigay o i-enter ang 6-digit OTP, MPIN, CVV, o password mo kahit kanino.',
      );
    }

    if (ruleIds.contains('crypto_wallet_seed')) {
      addStep(
        'Huwag kailanman ibigay ang 12/24-word seed phrase o private key mo at huwag mag-connect ng wallet sa kahina-hinalang airdrop o verification site.',
      );
    }

    if (ruleIds.contains('remote_access_scam')) {
      addStep(
        'Ibaba agad ang tawag at huwag mag-install ng AnyDesk, TeamViewer, o RustDesk. Kung na-install mo na, i-uninstall agad at i-turn off ang Wi-Fi/data.',
      );
    }

    if (ruleIds.contains('malicious_apk_link')) {
      addStep(
        'Huwag mag-download o mag-install ng .apk file mula sa SMS o chat. Sa Google Play Store lang kumuha ng opisyal na app.',
      );
    }

    if (ruleIds.contains('bank_points_rewards_phish')) {
      addStep(
        'Huwag mag-redeem ng credit card o telco points sa SMS link. Buksan mismo ang official app ng bangko, GlobeOne, o Smart app para i-check ang totoong points mo.',
      );
    }

    if (ruleIds.contains('gov_utility_impersonation')) {
      addStep(
        'Huwag magbayad sa SMS link para sa LTO/MMDA violation, Easytrip/Autosweep RFID, Meralco/Maynilad disconnection, eTravel/DFA fee, o SIM deactivation. I-verify nang direkta sa opisyal na portal o hotline.',
      );
    }

    if (ruleIds.contains('online_gambling_spam')) {
      addStep(
        'Huwag buksan o mag-cash-in sa online gambling o scatter link. I-verify kung lisensyado sa PAGCOR (pagcor.ph) at i-report ang spam text sa NTC 1682.',
      );
    }

    if (ruleIds.contains('ola_loan_harassment')) {
      addStep(
        'Huwag mag-apply o mag-download mula sa unsolicited loan link. I-check muna sa SEC (sec.gov.ph) ang lending app, at i-report ang OLA harassment sa SEC at NPC.',
      );
    }

    if (ruleIds.contains('wrong_send_money_mule')) {
      addStep(
        'Huwag agad mag-refund sa ibang number (ipa-reverse sa opisyal na support) at huwag ipaupa o ibenta ang verified account mo — krimen ito sa ilalim ng RA 12010 (AFASA).',
      );
    }

    if (ruleIds.contains('dga_gibberish_domain')) {
      addStep(
        'Mukhang random o burner domain ang link na ito. Huwag i-click o maglagay ng personal na detalye — i-delete at i-block ang nagpadala.',
      );
    }

    if (ruleIds.contains('social_account_takedown')) {
      addStep(
        'Huwag mag-login sa link ng "copyright appeal" o "failed payment". Buksan mismo ang opisyal na Facebook/Meta, Apple, Netflix, o PayPal app para i-check ang notifications.',
      );
    }

    if (ruleIds.contains('pig_butchering_romance')) {
      addStep(
        'Huwag maglipat sa Telegram/WhatsApp crypto platform at huwag magbayad sa sextortion o "tax to withdraw" demand. I-block at i-report sa CICC 1326 / PNP-ACG.',
      );
    }

    if (ruleIds.contains('fake_domain') ||
        ruleIds.contains('url_obfuscation_threat') ||
        ruleIds.contains('shortened_link') ||
        ruleIds.contains('financial_link_context')) {
      addStep(
        'Huwag i-click ang link sa mensahe at huwag mag-login o maglagay ng personal na detalye doon.',
      );
      if (brand != null && brand.hasApp) {
        final domainHint = brand.primaryDomain.isNotEmpty
            ? ' o i-type nang mano-mano ang ${brand.primaryDomain}'
            : '';
        addStep(
          'Buksan mismo ang official ${brand.displayName} app$domainHint para i-check ang status ng account mo.',
        );
      } else if (brand != null && brand.primaryDomain.isNotEmpty) {
        addStep(
          'I-verify nang direkta sa opisyal na website (${brand.primaryDomain}) o opisyal na hotline ng ${brand.displayName}.',
        );
      } else {
        addStep(
          'Buksan mismo ang official app o website ng serbisyo sa halip na sundin ang link sa text.',
        );
      }
      if (brand != null &&
          (brand.isFinancial || brand.category == 'telco') &&
          (ruleIds.contains('fake_domain') ||
              ruleIds.contains('url_obfuscation_threat') ||
              ruleIds.contains('dga_gibberish_domain'))) {
        addStep(
          'Babala sa pekeng cell tower (IMSI catcher): Kahit pumasok ito sa totoong SMS thread ng ${brand.displayName}, spoofed scam ito kapag may kahina-hinalang link.',
        );
      }
    }

    if (ruleIds.contains('unverified_promo_link')) {
      addStep(
        'Huwag agad i-click ang hindi beripikadong promo o action link. I-check muna sa opisyal na website o app ng serbisyo kung totoo ang alok.',
      );
    }

    if (ruleIds.contains('parcel_fee_link')) {
      addStep(
        'I-track ang parcel sa mismong app ng Shopee, Lazada, J&T, LBC, o PHLPost at huwag magbayad ng redelivery fee sa link.',
      );
    }

    if (ruleIds.contains('new_number_money')) {
      addStep(
        'Huwag muna magpadala ng pera. Tawagan ang kamag-anak sa lumang number niya o i-confirm muna sa ibang kapamilya.',
      );
    }

    if (ruleIds.contains('prize_bait')) {
      addStep(
        'Huwag magbayad ng processing fee o magbigay ng personal info para sa premyo o ayuda na hindi mo sinalihan.',
      );
    }

    if (ruleIds.contains('job_task_scam')) {
      addStep(
        'Huwag magpadala ng "recharge", deposit, o bayad para sa online task. Iwasan ang hindi beripikadong Telegram o WhatsApp HR.',
      );
    }

    if (ruleIds.contains('investment_doubling')) {
      addStep(
        'Huwag maglabas ng pera sa pangakong dobleng kita. I-verify muna sa SEC (sec.gov.ph) kung rehistrado ang kumpanya.',
      );
    }

    if (ruleIds.contains('impersonated_sender')) {
      addStep(
        'I-block ang personal number at i-report ang scam text sa NTC (1682) o CICC Hotline 1326.',
      );
    }

    if (riskLevel == RiskLevel.high) {
      addStep(
        'I-block at i-delete ang mensahe, o i-report sa CICC Hotline 1326 / NTC 1682 at balaan ang pamilya gamit ang Warning Card.',
      );
    } else if (riskLevel == RiskLevel.medium) {
      addStep(
        'Huminto muna at i-verify sa opisyal na app o hotline bago mag-reply, mag-click, o magbayad.',
      );
    } else {
      addStep(
        'Second opinion lang ito base sa offline rules — hindi ito garantiya, kaya mag-ingat pa rin bago mag-click o magbayad.',
      );
      if (brand != null && brand.hasApp) {
        addStep(
          'Kung may duda ka pa rin, buksan mismo ang official ${brand.displayName} app o i-check sa ${brand.primaryDomain}.',
        );
      } else if (brand != null && brand.primaryDomain.isNotEmpty) {
        addStep(
          'Kung may duda ka pa rin, i-verify sa opisyal na website ng ${brand.displayName} (${brand.primaryDomain}).',
        );
      }
      addStep(
        'Huwag kailanman ibigay ang 6-digit OTP, MPIN, o password kahit kanino.',
      );
    }

    return steps.take(5).toList(growable: false);
  }

  String _trimSnippet(String snippet) {
    final compact = snippet.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= 64) return compact;
    return '${compact.substring(0, 61)}...';
  }
}
