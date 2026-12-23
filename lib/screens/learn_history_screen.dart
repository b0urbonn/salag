// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/data/scam_spotter_data.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'scam_spotter_screen.dart';

/// Backwards-compatible alias in case external references import the old name.
typedef LearnHistoryScreen = LearnScreen;

/// Tab 2: Learn & Offline Verification Hub.
/// Combines the "Real or Scam?" 60-Second Interactive Trainer,
/// Offline Verified PH Official Directory Search, Emergency Rescue entry,
/// Common PH Scams playbooks, 4 Golden Rules, and Official PH Hotlines.
class LearnScreen extends StatefulWidget {
  const LearnScreen({
    super.key,
    required this.settings,
    required this.onTrySampleScam,
    required this.onUpdateSettings,
    required this.onOpenEmergencyRescue,
    required this.androidBridge,
  });

  final AppSettings settings;
  final ValueChanged<SampleScamItem> onTrySampleScam;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onOpenEmergencyRescue;
  final AndroidBridge androidBridge;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  static const int _collapsedDirectoryCount = 5;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showAllDirectory = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VerifiedInstitution> _filteredInstitutions() {
    final trimmed = _searchQuery.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return RescueAndTrainerData.verifiedDirectory;
    }
    return RescueAndTrainerData.verifiedDirectory.where((inst) {
      return inst.name.toLowerCase().contains(trimmed) ||
          inst.category.toLowerCase().contains(trimmed) ||
          inst.officialDomain.toLowerCase().contains(trimmed) ||
          inst.hotline.toLowerCase().contains(trimmed) ||
          inst.commonFakeExample.toLowerCase().contains(trimmed);
    }).toList(growable: false);
  }

  Future<void> _openSpotterTrainer() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScamSpotterScreen(
          settings: widget.settings,
          onUpdateSettings: widget.onUpdateSettings,
        ),
      ),
    );
  }

  Future<void> _copyText(
    BuildContext context,
    String text,
    String toastMessage,
  ) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(toastMessage)));
  }

  Future<void> _dialNumber(
    BuildContext context, {
    required String? dialNumber,
    required String displayLabel,
    required String fallbackCopyText,
    required AppStrings strings,
  }) async {
    if (dialNumber == null || dialNumber.isEmpty) {
      await _copyText(
        context,
        fallbackCopyText,
        strings.isTaglish
            ? 'Nakopya ang $displayLabel: $fallbackCopyText'
            : 'Copied $displayLabel: $fallbackCopyText',
      );
      return;
    }
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await widget.androidBridge.openDialer(dialNumber);
    if (!context.mounted) return;
    if (!opened) {
      await _copyText(
        context,
        dialNumber,
        strings.isTaglish
            ? 'Hindi mabuksan ang dialer. Nakopya ang $dialNumber.'
            : 'Could not open dialer. Copied $dialNumber.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final haptics = widget.settings.hapticsEnabled;
    final onBrandInk = palette.isDark ? palette.canvas : palette.surface;

    final isSearching = _searchQuery.trim().isNotEmpty;
    final matchedDirectory = _filteredInstitutions();
    final visibleDirectory = isSearching || _showAllDirectory
        ? matchedDirectory
        : matchedDirectory.take(_collapsedDirectoryCount).toList(
            growable: false,
          );
    final totalDirectoryCount = RescueAndTrainerData.verifiedDirectory.length;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          FloatingPillNav.bottomClearance(context),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Clean Editorial Header
                StaggeredBlurReveal(
                  index: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.learnTitle,
                        style: AppTypography.h1.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.learnSubtitle,
                        style: AppTypography.bodyMuted.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Hero Feature Card: "Real or Scam?" 60s Challenge
                StaggeredBlurReveal(
                  index: 1,
                  child: _SpotterHeroCard(
                    settings: widget.settings,
                    strings: strings,
                    onBrandInk: onBrandInk,
                    onStartQuiz: _openSpotterTrainer,
                  ),
                ),
                const SizedBox(height: 24),

                // Section: Offline Verified PH Directory
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'VERIFIED PH DIRECTORY',
                        style: AppTypography.eyebrow.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$totalDirectoryCount offline',
                      style: AppTypography.monoSmall.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Live Offline Search Input
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  textInputAction: TextInputAction.search,
                  style: AppTypography.body.copyWith(
                    fontSize: 16,
                    color: palette.ink,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: palette.surface,
                    hintText: strings.isTaglish
                        ? 'Hanapin ang GCash, BDO, LTO, SSS, J&T...'
                        : 'Search GCash, BDO, LTO, SSS, J&T...',
                    hintStyle: AppTypography.bodyMuted.copyWith(
                      fontSize: 15,
                      color: palette.muted,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: palette.muted,
                    ),
                    suffixIcon: isSearching
                        ? IconButton(
                            tooltip: strings.clearButton,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: PixelIcon(
                              'x-circle',
                              size: 18,
                              color: palette.muted,
                            ),
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.borderLg,
                      borderSide: BorderSide(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.borderLg,
                      borderSide: BorderSide(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadius.borderLg,
                      borderSide: BorderSide(
                        color: palette.brand,
                        width: 1.8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Directory Results Card
                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: ClipRRect(
                    borderRadius: AppRadius.borderLg,
                    child: matchedDirectory.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 22,
                            ),
                            child: Column(
                              children: [
                                PixelIcon(
                                  'globe',
                                  size: 24,
                                  color: palette.muted,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  strings.isTaglish
                                      ? 'Walang nahanap para sa "$_searchQuery"'
                                      : 'No verified match for "$_searchQuery"',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.label.copyWith(
                                    color: palette.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  strings.isTaglish
                                      ? 'I-check ang spelling — madalas gumagawa ng kahawig na pangalan ang scammers.'
                                      : 'Check the spelling — scammers often invent lookalike domains.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.meta.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                GhostButton(
                                  label: strings.isTaglish
                                      ? 'I-clear ang search'
                                      : 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                              ],
                            ),
                          )
                        : Column(
                            children: [
                              for (var i = 0;
                                  i < visibleDirectory.length;
                                  i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    indent: 16,
                                    color: palette.line,
                                  ),
                                _VerifiedDirectoryRow(
                                  institution: visibleDirectory[i],
                                  strings: strings,
                                  hapticsEnabled: haptics,
                                  onCopyDomain: () {
                                    final inst = visibleDirectory[i];
                                    _copyText(
                                      context,
                                      inst.officialDomain,
                                      strings.isTaglish
                                          ? 'Nakopya ang opisyal na domain: ${inst.officialDomain}'
                                          : 'Copied official domain: ${inst.officialDomain}',
                                    );
                                  },
                                  onCall: () {
                                    final inst = visibleDirectory[i];
                                    _dialNumber(
                                      context,
                                      dialNumber: inst.dialNumber,
                                      displayLabel: inst.name,
                                      fallbackCopyText: inst.hotline,
                                      strings: strings,
                                    );
                                  },
                                ),
                              ],
                              if (!isSearching &&
                                  totalDirectoryCount >
                                      _collapsedDirectoryCount) ...[
                                Divider(height: 1, color: palette.line),
                                SpringButton(
                                  onPressed: () {
                                    setState(
                                      () => _showAllDirectory =
                                          !_showAllDirectory,
                                    );
                                  },
                                  haptic: haptics,
                                  borderRadius: const BorderRadius.only(
                                    bottomLeft: Radius.circular(AppRadius.lg),
                                    bottomRight: Radius.circular(AppRadius.lg),
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    constraints: const BoxConstraints(
                                      minHeight: 48,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    color: palette.tint.withValues(alpha: 0.45),
                                    alignment: Alignment.center,
                                    child: Text(
                                      _showAllDirectory
                                          ? (strings.isTaglish
                                              ? 'Bawasan ang listahan'
                                              : 'Show top $_collapsedDirectoryCount')
                                          : (strings.isTaglish
                                              ? 'Ipakita lahat ($totalDirectoryCount)'
                                              : 'Show all $totalDirectoryCount'),
                                      textAlign: TextAlign.center,
                                      style: AppTypography.label.copyWith(
                                        fontSize: 14,
                                        color: palette.brandDark,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 18),

                // Compact Emergency Rescue Banner
                _EmergencyRescueBanner(
                  strings: strings,
                  hapticsEnabled: haptics,
                  onOpenEmergencyRescue: widget.onOpenEmergencyRescue,
                ),
                const SizedBox(height: 26),

                // Section: Common PH Scams (exact uppercase eyebrow preserved for tests)
                Text(
                  strings.commonScamsHeading.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 12),

                ...List.generate(LearnContent.sampleScams.length, (i) {
                  final item = LearnContent.sampleScams[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: StaggeredBlurReveal(
                      index: i + 2,
                      maxStaggerIndex: 5,
                      child: _ScamLessonCard(
                        item: item,
                        tryLabel: strings.tryInChecker,
                        hapticsEnabled: haptics,
                        onTry: () => widget.onTrySampleScam(item),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),

                // Section: 4 Golden Rules
                Text(
                  strings.goldenRulesHeading.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 12),

                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: Column(
                    children: [
                      for (var i = 0;
                          i < LearnContent.goldenRules.length;
                          i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 56,
                            color: palette.line,
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: palette.brand,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${i + 1}',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: onBrandInk,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    LearnContent.goldenRules[i],
                                    style: AppTypography.bodySoft.copyWith(
                                      fontSize: 14.5,
                                      height: 1.48,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 26),

                // Section: Official PH Hotlines
                Text(
                  strings.hotlinesHeading.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 12),

                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: ClipRRect(
                    borderRadius: AppRadius.borderLg,
                    child: Column(
                      children: [
                        for (var i = 0;
                            i < LearnContent.officialHotlines.length;
                            i++) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              indent: 16,
                              color: palette.line,
                            ),
                          _HotlineListRow(
                            hotline: LearnContent.officialHotlines[i],
                            strings: strings,
                            hapticsEnabled: haptics,
                            onCall: () {
                              final h = LearnContent.officialHotlines[i];
                              _dialNumber(
                                context,
                                dialNumber: h.dialNumber,
                                displayLabel: h.agency,
                                fallbackCopyText: h.contactDisplay,
                                strings: strings,
                              );
                            },
                            onCopy: () {
                              final h = LearnContent.officialHotlines[i];
                              _copyText(
                                context,
                                h.dialNumber ?? h.contactDisplay,
                                strings.isTaglish
                                    ? 'Nakopya ang ${h.agency}.'
                                    : 'Copied ${h.agency}.',
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpotterHeroCard extends StatelessWidget {
  const _SpotterHeroCard({
    required this.settings,
    required this.strings,
    required this.onBrandInk,
    required this.onStartQuiz,
  });

  final AppSettings settings;
  final AppStrings strings;
  final Color onBrandInk;
  final VoidCallback onStartQuiz;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackHeader = textScale >= 1.55;
    final totalQuestions = RescueAndTrainerData.spotterQuestions.length;

    final String statsLine;
    if (settings.quizTotalAnswered > 0) {
      final accuracy =
          ((settings.quizTotalCorrect / settings.quizTotalAnswered) * 100)
              .round();
      statsLine = strings.isTaglish
          ? 'Best streak: ${settings.quizBestStreak} · $accuracy% tama'
          : 'Best streak: ${settings.quizBestStreak} · $accuracy% accuracy';
    } else {
      statsLine = strings.isTaglish
          ? 'Sanayin ang mata sa $totalQuestions totoong PH texts'
          : 'Train your eye on $totalQuestions real PH texts';
    }

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppRadius.borderPill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelIcon('zap', size: 13, color: palette.brand),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  strings.isTaglish ? '60S HAMON' : '60S CHALLENGE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.monoSmall.copyWith(
                    color: palette.brandDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Real or Scam?',
          style: AppTypography.h2.copyWith(
            fontSize: 22,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          statsLine,
          style: AppTypography.bodySoft.copyWith(
            fontSize: 14.5,
            color: palette.inkSoft,
          ),
        ),
      ],
    );

    final mascotBadge = settings.showMascot
        ? Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: palette.surface.withValues(alpha: 0.72),
              shape: BoxShape.circle,
            ),
            child: BantayMascot(
              size: 64,
              mood: BantayMood.calm,
              interactive: false,
              hapticsEnabled: settings.hapticsEnabled,
              semanticLabel: 'Bantay ready for Real or Scam quiz',
            ),
          )
        : null;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.xl,
      color: palette.brandTint,
      borderColor: palette.brandBorder,
      borderWidth: palette.cardBorderWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stackHeader) ...[
            if (mascotBadge != null) ...[
              Align(alignment: Alignment.centerLeft, child: mascotBadge),
              const SizedBox(height: 10),
            ],
            textBlock,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: textBlock),
                if (mascotBadge != null) ...[
                  const SizedBox(width: 12),
                  mascotBadge,
                ],
              ],
            ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: strings.isTaglish ? 'Simulan ang 60s Quiz' : 'Start 60s Quiz',
            trailingIcon: 'arrow-right',
            minHeight: 50,
            backgroundColor: palette.brand,
            foregroundColor: onBrandInk,
            onPressed: onStartQuiz,
          ),
        ],
      ),
    );
  }
}

class _VerifiedDirectoryRow extends StatelessWidget {
  const _VerifiedDirectoryRow({
    required this.institution,
    required this.strings,
    required this.hapticsEnabled,
    required this.onCopyDomain,
    required this.onCall,
  });

  final VerifiedInstitution institution;
  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onCopyDomain;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackActions = textScale >= 1.55;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              institution.name,
              style: AppTypography.label.copyWith(
                fontSize: 15,
                color: palette.ink,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: palette.tint,
                borderRadius: AppRadius.borderPill,
              ),
              child: Text(
                institution.category,
                style: AppTypography.meta.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: PixelIcon(
                'check-circle',
                size: 14,
                color: palette.riskLow,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                institution.officialDomain,
                style: AppTypography.mono.copyWith(
                  fontSize: 13,
                  color: palette.riskLow,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          '${strings.isTaglish ? 'Iwasan' : 'Avoid'}: ${institution.commonFakeExample}',
          style: AppTypography.monoSmall.copyWith(
            fontSize: 11.5,
            color: palette.riskHigh,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          institution.hotline,
          style: AppTypography.meta.copyWith(
            fontSize: 12,
            color: palette.muted,
          ),
        ),
      ],
    );

    final actionButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActionIconCircle(
          iconName: 'clipboard-copy',
          tooltip: strings.isTaglish ? 'Kopyahin ang domain' : 'Copy domain',
          backgroundColor: palette.tint,
          iconColor: palette.inkSoft,
          hapticsEnabled: hapticsEnabled,
          onTap: onCopyDomain,
        ),
        if (institution.dialNumber != null) ...[
          const SizedBox(width: 8),
          _ActionIconCircle(
            iconName: 'phone-call',
            tooltip: strings.isTaglish ? 'Tawagan' : 'Call official hotline',
            backgroundColor: palette.brandTint,
            iconColor: palette.brandDark,
            hapticsEnabled: hapticsEnabled,
            onTap: onCall,
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: stackActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoColumn,
                const SizedBox(height: 10),
                actionButtons,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: palette.brandTint,
                    borderRadius: AppRadius.borderSm,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    institution.iconName,
                    size: 17,
                    color: palette.brand,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: infoColumn),
                const SizedBox(width: 10),
                actionButtons,
              ],
            ),
    );
  }
}

class _EmergencyRescueBanner extends StatelessWidget {
  const _EmergencyRescueBanner({
    required this.strings,
    required this.hapticsEnabled,
    required this.onOpenEmergencyRescue,
  });

  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onOpenEmergencyRescue;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackLayout = textScale >= 1.55;

    final iconBox = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: palette.surface.withValues(alpha: palette.isDark ? 0.14 : 0.8),
        borderRadius: AppRadius.borderSm,
      ),
      alignment: Alignment.center,
      child: PixelIcon(
        'shield-alert',
        size: 20,
        color: palette.riskHigh,
      ),
    );

    final copyBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.isTaglish
              ? 'Na-click o nakapagbayad na?'
              : 'Already clicked or paid?',
          style: AppTypography.title.copyWith(
            fontSize: 15.5,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                strings.isTaglish
                    ? 'Buksan ang Emergency Rescue'
                    : 'Open Emergency Rescue',
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  color: palette.riskHigh,
                ),
              ),
            ),
            const SizedBox(width: 5),
            PixelIcon(
              'arrow-right',
              size: 14,
              color: palette.riskHigh,
            ),
          ],
        ),
      ],
    );

    return SpringButton(
      onPressed: onOpenEmergencyRescue,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      semanticLabel: strings.isTaglish
          ? 'Buksan ang Emergency Rescue'
          : 'Open Emergency Rescue',
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        radius: AppRadius.lg,
        color: palette.riskHighTint,
        borderColor:
            palette.showDefaultCardBorder ? palette.riskHighBorder : null,
        noBorder: !palette.showDefaultCardBorder,
        shadows: const [],
        child: stackLayout
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  iconBox,
                  const SizedBox(height: 10),
                  copyBlock,
                ],
              )
            : Row(
                children: [
                  iconBox,
                  const SizedBox(width: 12),
                  Expanded(child: copyBlock),
                ],
              ),
      ),
    );
  }
}

class _ScamLessonCard extends StatelessWidget {
  const _ScamLessonCard({
    required this.item,
    required this.tryLabel,
    required this.hapticsEnabled,
    required this.onTry,
  });

  final SampleScamItem item;
  final String tryLabel;
  final bool hapticsEnabled;
  final VoidCallback onTry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.brandTint,
                  borderRadius: AppRadius.borderSm,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  item.iconName,
                  size: 19,
                  color: palette.brand,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.tint,
                      borderRadius: AppRadius.borderPill,
                    ),
                    child: Text(
                      item.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.title,
            style: AppTypography.title.copyWith(color: palette.ink),
          ),
          const SizedBox(height: 6),
          Text(
            item.lessonTaglish,
            style: AppTypography.bodySoft.copyWith(
              fontSize: 14.5,
              height: 1.48,
              color: palette.inkSoft,
            ),
          ),
          const SizedBox(height: 14),
          SpringButton(
            onPressed: onTry,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderMd,
            semanticLabel: '$tryLabel: ${item.title}',
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: palette.brandTint,
                borderRadius: AppRadius.borderMd,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      tryLabel,
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        color: palette.brandDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  PixelIcon(
                    'arrow-right',
                    size: 16,
                    color: palette.brandDark,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HotlineListRow extends StatelessWidget {
  const _HotlineListRow({
    required this.hotline,
    required this.strings,
    required this.hapticsEnabled,
    required this.onCall,
    required this.onCopy,
  });

  final OfficialHotline hotline;
  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onCall;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackActions = textScale >= 1.55;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hotline.agency,
          style: AppTypography.label.copyWith(
            fontSize: 15,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          hotline.contactDisplay,
          style: AppTypography.mono.copyWith(
            fontSize: 13,
            color: palette.brand,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          hotline.role,
          style: AppTypography.meta.copyWith(
            fontSize: 12.5,
            color: palette.muted,
          ),
        ),
      ],
    );

    final actionButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActionIconCircle(
          iconName: 'clipboard-copy',
          tooltip: strings.isTaglish ? 'Kopyahin' : 'Copy number',
          backgroundColor: palette.tint,
          iconColor: palette.inkSoft,
          hapticsEnabled: hapticsEnabled,
          onTap: onCopy,
        ),
        if (hotline.dialNumber != null) ...[
          const SizedBox(width: 8),
          _ActionIconCircle(
            iconName: 'phone-call',
            tooltip: strings.isTaglish ? 'Tawagan' : 'Call hotline',
            backgroundColor: palette.brandTint,
            iconColor: palette.brandDark,
            hapticsEnabled: hapticsEnabled,
            onTap: onCall,
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: stackActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoColumn,
                const SizedBox(height: 10),
                actionButtons,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: infoColumn),
                const SizedBox(width: 12),
                actionButtons,
              ],
            ),
    );
  }
}

class _ActionIconCircle extends StatelessWidget {
  const _ActionIconCircle({
    required this.iconName,
    required this.tooltip,
    required this.backgroundColor,
    required this.iconColor,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        semanticLabel: tooltip,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: PixelIcon(iconName, size: 18, color: iconColor),
        ),
      ),
    );
  }
}
