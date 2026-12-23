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

  AnalysisResult analyze(
    String rawText, {
    bool senderImpersonationConfirmed = false,
    String source = 'paste',
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    final trimmed = rawText.trim();

    final inspectedUrls = trimmed.isEmpty
        ? const <InspectedUrl>[]
        : _urlInspector.extractAndInspect(trimmed);
    final detectedUrls = inspectedUrls.map((u) => u.raw).toList(growable: false);

    final brandInfo = _detectPrimaryBrand(trimmed, inspectedUrls);

    final flags = <TriggeredFlag>[];

    // Precompute link categories shared across multiple rules.
    final fakeUrls = inspectedUrls.where((u) => u.isFakeDomain).toList();
    final shortenerUrls = inspectedUrls.where((u) => u.isShortener).toList();
    final offPlatformUrls = inspectedUrls
        .where((u) => u.isOffPlatformRedirect)
        .toList();
    final nonOfficialExternalUrls = inspectedUrls
        .where((u) => u.isNonOfficialExternalLink)
        .toList();

    final hasFinancialContext =
        _hasFinancialContext(trimmed, brandInfo);

    // Also promote non-official domains containing phishing host keywords
    // (e.g. `secure-verify-ph.com`) to `fake_domain` when paired with PH brand,
    // financial, parcel, or prize context.
    final contextualPhishingUrls = inspectedUrls
        .where(
          (u) =>
              !u.isFakeDomain &&
              !u.isOfficial &&
              !u.isShortener &&
              !u.isOffPlatformRedirect &&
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

    // 3. prize_bait (30)
    final prizeMatch = _evaluatePrizeBait(
      trimmed,
      hasSuspiciousLink: hasNonOfficialOrShortLink,
    );
    if (prizeMatch != null) {
      _addFlag(flags, 'prize_bait', matchedSnippet: prizeMatch);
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
          newNumberMatch != null || hasFinancialContext,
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
        prizeMatch != null ||
        parcelMatch != null ||
        urgencyMatch != null ||
        jobMatch != null ||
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
            investmentMatch != null ||
            prizeMatch != null ||
            otpMatch != null ||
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
    if (url.isIpAddress) {
      return 'Gumagamit ang link ng raw IP address sa halip na opisyal na domain. Hindi kailanman gumagamit ng IP link ang mga bangko o e-wallet.';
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
    r'\b(?:never|do\s+not|don\x27?t|huwag(?:\s+po)?|wag(?:\s+po)?)\s+(?:ever\s+)?(?:share|give|send|disclose|reveal|tell|provide|reply|forward|enter|ibigay|i-?share|i-?send|sabihin|ipasa)\b[^.!?\n]*',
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
    r'\b(?:parcel|package|delivery|padala|shipment|courier|phlpost|philpost|jnt|jtexpress|lbc|flash\s*express|ninja\s*van|ninjavan|customs|sorting\s+hub|warehouse|redelivery|re-delivery|waybill)\b|j\s*&\s*t',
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
    r'\b(?:emergency\s+(?:lang|po|need|agad)|nasa\s+(?:ospital|hospital)|na-?ospital|naaksidente|hospital\s+emergency)\b',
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
    r'\b(?:gcash|g-cash|maya|paymaya|bdo|bpi|metrobank|unionbank|landbank|rcbc|security\s*bank|securitybank|gotyme|seabank|pnb|chinabank|eastwest|psbank|shopeepay|lazpay|bank|bangko|e-?wallet|wallet|account|credit\s+card|debit\s+card|atm\s*card|payment|bayad|bayaran|pay\b|billing|bill\b|loan|balance|balanse|fund|funds|transfer|transaction|refund|cash[\s-]?out|cash[\s-]?in|payroll|tax|sss|pag-?ibig|pagibig|philhealth|lto|bir|penalty|violation|fine|unpaid)\b',
    caseSensitive: false,
  );

  static final RegExp _shortlinkActionPattern = RegExp(
    r'\b(?:click|verify|claim|i-?claim|login|log\s+in|sign\s+in|pay|bayad|update|register|unlock|confirm|redeem|track|buksan|pindutin|apply|install|download)\b',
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

    if (ruleIds.contains('fake_domain') ||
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
