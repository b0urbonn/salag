// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/data/scam_spotter_data.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'scam_spotter_screen.dart';

/// Backwards-compatible alias in case external references import the old name.
typedef LearnHistoryScreen = LearnScreen;

/// Tab 2: Learn & Offline Verification Hub.
/// Clean editorial guide covering modern PH scams across calls, deepfakes,
/// fake receipts, malicious APKs, texts, and links — paired with the crisp
/// Spotter quiz hero, spacious Quick Actions pair, a filterable Fundamentals →
/// Advanced learning path of 20 compact lesson cards (each pops out a focused
/// lesson sheet), 7 Golden Safety Rules, 43-entry Verified PH Directory, and
/// Official PH Hotlines.
class LearnScreen extends StatefulWidget {
  const LearnScreen({
    super.key,
    required this.settings,
    required this.onTrySampleScam,
    required this.onUpdateSettings,
    required this.onOpenEmergencyRescue,
    required this.androidBridge,
    this.onOpenCallGuard,
    this.showBackButton = false,
  });

  final AppSettings settings;
  final ValueChanged<SampleScamItem> onTrySampleScam;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onOpenEmergencyRescue;
  final AndroidBridge androidBridge;
  final VoidCallback? onOpenCallGuard;
  final bool showBackButton;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  static const int _collapsedDirectoryCount = 5;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showAllDirectory = false;
  ScamTopicCategory _selectedTopic = ScamTopicCategory.all;
  String _selectedDirectoryCategory = 'All';

  List<String> get _directoryCategories {
    final seen = <String>{};
    final result = <String>['All'];
    for (final inst in RescueAndTrainerData.verifiedDirectory) {
      if (seen.add(inst.category)) {
        result.add(inst.category);
      }
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCallGuideOrGuard() {
    if (widget.onOpenCallGuard != null) {
      widget.onOpenCallGuard!();
      return;
    }
    final guide = LearnContent.scamGuides.firstWhere(
      (g) => g.id == 'guide_video_deepfake',
      orElse: () => LearnContent.scamGuides.first,
    );
    _openLessonSheet(guide);
  }

  /// Pops out a focused lesson card: how to spot it, what to do, and the
  /// relevant in-app action (sample scam or Call Guard).
  Future<void> _openLessonSheet(ScamGuideCard guide) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    final isTaglish =
        AppStrings.of(widget.settings.language).isTaglish;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final haptics = widget.settings.hapticsEnabled;
        return Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TintedIconBadge(
                        iconName: guide.iconName,
                        size: 44,
                        iconSize: 20,
                        radius: 13,
                        tone: _guideTone(guide),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              guide.title(isTaglish: isTaglish),
                              style: AppTypography.title.copyWith(
                                fontSize: 17,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              guide.track.label(isTaglish: isTaglish),
                              style: AppTypography.meta.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: palette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    guide.summary(isTaglish: isTaglish),
                    style: AppTypography.bodySoft.copyWith(
                      fontSize: 14,
                      height: 1.45,
                      color: palette.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _GuideCalloutBox(
                    iconName: 'eye',
                    accentColor: palette.riskMedium,
                    fillColor: palette.riskMediumTint,
                    borderColor: palette.riskMediumBorder,
                    label: isTaglish ? 'PAANO MAKIKILALA' : 'HOW TO SPOT IT',
                    body: guide.howToSpot(isTaglish: isTaglish),
                  ),
                  const SizedBox(height: 10),
                  _GuideCalloutBox(
                    iconName: 'shield-check',
                    accentColor: palette.brand,
                    fillColor: palette.brandTint,
                    borderColor: palette.brandBorder,
                    label: isTaglish ? 'ANO ANG DAPAT GAWIN' : 'WHAT TO DO',
                    body: guide.whatToDo(isTaglish: isTaglish),
                  ),
                  if (guide.sampleScam != null ||
                      (guide.opensCallGuard &&
                          widget.onOpenCallGuard != null)) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (guide.sampleScam != null)
                          _GuideActionPill(
                            label: isTaglish
                                ? 'Subukan sa Scam Check'
                                : 'Try in Scam Check',
                            leadingIcon: 'message-square',
                            hapticsEnabled: haptics,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              widget.onTrySampleScam(guide.sampleScam!);
                            },
                          ),
                        if (guide.opensCallGuard &&
                            widget.onOpenCallGuard != null)
                          _GuideActionPill(
                            label: isTaglish
                                ? 'Buksan ang Call Guard'
                                : 'Open Call Guard',
                            leadingIcon: 'video',
                            hapticsEnabled: haptics,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              widget.onOpenCallGuard!();
                            },
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static GuardiaTone _guideTone(ScamGuideCard guide) => switch (guide.category) {
        ScamTopicCategory.callsAndDeepfakes => GuardiaTone.brand,
        ScamTopicCategory.paymentsAndApks => GuardiaTone.warning,
        ScamTopicCategory.textsAndLinks => GuardiaTone.danger,
        ScamTopicCategory.all => GuardiaTone.brand,
      };

  List<VerifiedInstitution> _filteredInstitutions() {
    final trimmed = _searchQuery.trim().toLowerCase();
    return RescueAndTrainerData.verifiedDirectory.where((inst) {
      final matchesCategory = _selectedDirectoryCategory == 'All' ||
          inst.category == _selectedDirectoryCategory;
      if (!matchesCategory) return false;
      if (trimmed.isEmpty) return true;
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
    final isTaglish = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;

    final goldenRules = LearnContent.goldenRulesFor(isTaglish: isTaglish);
    final filteredGuides = LearnContent.guidesForCategory(_selectedTopic);
    final directoryCategories = _directoryCategories;

    final isSearching = _searchQuery.trim().isNotEmpty;
    final isCategoryFiltered = _selectedDirectoryCategory != 'All';
    final matchedDirectory = _filteredInstitutions();
    final visibleDirectory =
        isSearching || isCategoryFiltered || _showAllDirectory
            ? matchedDirectory
            : matchedDirectory.take(_collapsedDirectoryCount).toList(
                growable: false,
              );
    final totalDirectoryCount = RescueAndTrainerData.verifiedDirectory.length;

    final subtitle = isTaglish
        ? 'Kilalanin ang scam text, link, pekeng resibo, APK, at video-call deepfake.'
        : 'Spot scam texts, links, fake receipts, APKs, and video-call deepfakes.';

    final Widget body = SafeArea(
      bottom: widget.showBackButton,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          widget.showBackButton ? 8 : 12,
          20,
          widget.showBackButton ? 32 : FloatingPillNav.bottomClearance(context),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.showBackButton) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SpringButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      haptic: haptics,
                      borderRadius: AppRadius.borderPill,
                      semanticLabel: strings.back,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              'arrow-right',
                              size: 18,
                              color: palette.ink,
                              flipX: true,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              strings.back,
                              style: AppTypography.label.copyWith(
                                fontSize: 14.5,
                                color: palette.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                // 1. Clean Editorial Typography Header (zero decorative pills)
                StaggeredBlurReveal(
                  index: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.learnTitle,
                        style: AppTypography.h1.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: AppTypography.bodyMuted.copyWith(
                          fontSize: 14,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Crisp Canopy-Style Spotter 60s Challenge Hero Card
                StaggeredBlurReveal(
                  index: 1,
                  child: _SpotterHeroCard(
                    settings: widget.settings,
                    strings: strings,
                    onStartQuiz: _openSpotterTrainer,
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Spacious Vertical Quick Actions Bento Pair
                StaggeredBlurReveal(
                  index: 2,
                  child: _QuickActionsBentoPair(
                    isTaglish: isTaglish,
                    hapticsEnabled: haptics,
                    hasCallGuard: widget.onOpenCallGuard != null,
                    onOpenEmergencyRescue: widget.onOpenEmergencyRescue,
                    onOpenCallGuardOrGuide: _openCallGuideOrGuard,
                  ),
                ),
                const SizedBox(height: 22),

                // 4. Learning Path — Fundamentals first, Advanced second.
                // Filterable across topics; tap pops out a focused lesson sheet.
                EditorialSectionHeader(
                  title: isTaglish ? 'LANDAS NG PAG-AARAL' : 'LEARNING PATH',
                  countLabel: isTaglish
                      ? '${filteredGuides.length} gabay'
                      : '${filteredGuides.length} playbooks',
                  leadingIcon: 'list-checks',
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      for (var i = 0;
                          i < ScamTopicCategory.values.length;
                          i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _LearnFilterPill(
                          label: ScamTopicCategory.values[i]
                              .label(isTaglish: isTaglish),
                          iconName: ScamTopicCategory.values[i].iconName,
                          selected:
                              _selectedTopic == ScamTopicCategory.values[i],
                          hapticsEnabled: haptics,
                          onTap: () => setState(
                            () =>
                                _selectedTopic = ScamTopicCategory.values[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final track in ScamGuideTrack.values) ...[
                  if (filteredGuides.any((g) => g.track == track)) ...[
                    _TrackSectionHeader(
                      track: track,
                      guideCount: filteredGuides
                          .where((g) => g.track == track)
                          .length,
                      isTaglish: isTaglish,
                    ),
                    const SizedBox(height: 8),
                    for (final guide in filteredGuides
                        .where((g) => g.track == track)) ...[
                      _LessonCard(
                        guide: guide,
                        isTaglish: isTaglish,
                        hapticsEnabled: haptics,
                        tone: _guideTone(guide),
                        onTap: () => _openLessonSheet(guide),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 12),
                  ],
                ],
                const SizedBox(height: 14),

                // 5. Editorial 7 Golden Rules (01-07 mono badges)
                EditorialSectionHeader(
                  title: isTaglish
                      ? '${goldenRules.length} Gintong Paalala'
                      : '${goldenRules.length} Golden Rules',
                  countLabel: goldenRules.length < 10
                      ? '0${goldenRules.length}'
                      : '${goldenRules.length}',
                  leadingIcon: 'shield-check',
                ),
                const SizedBox(height: 10),

                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: Column(
                    children: [
                      for (var i = 0; i < goldenRules.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 62,
                            color: palette.line,
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: palette.brandTint,
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(10),
                                  ),
                                ),
                                alignment: Alignment.center,
                                padding: const EdgeInsets.all(2),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '0${i + 1}',
                                    style: AppTypography.monoSmall.copyWith(
                                      color: palette.isDark
                                          ? palette.brandLight
                                          : palette.brandDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    goldenRules[i],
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

                // 6. Verified PH Directory (GuardiaSearchPill + Official vs Fake pills)
                EditorialSectionHeader(
                  title: 'VERIFIED PH DIRECTORY',
                  countLabel: '$totalDirectoryCount offline',
                  leadingIcon: 'globe',
                ),
                const SizedBox(height: 10),

                GuardiaSearchPill(
                  controller: _searchController,
                  hintText: isTaglish
                      ? 'Hanapin ang GCash, BDO, GoTyme, Globe, DFA, LTO...'
                      : 'Search GCash, BDO, GoTyme, Globe, DFA, LTO...',
                  clearSemanticLabel: strings.clearButton,
                  hapticsEnabled: haptics,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  onClear: () => setState(() => _searchQuery = ''),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      for (var i = 0; i < directoryCategories.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _LearnFilterPill(
                          label: directoryCategories[i] == 'All' && isTaglish
                              ? 'Lahat'
                              : directoryCategories[i],
                          selected: _selectedDirectoryCategory ==
                              directoryCategories[i],
                          hapticsEnabled: haptics,
                          onTap: () => setState(
                            () => _selectedDirectoryCategory =
                                directoryCategories[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: ClipRRect(
                    borderRadius: AppRadius.borderLg,
                    child: matchedDirectory.isEmpty
                        ? GuardiaEmptyState(
                            compact: true,
                            iconName: 'globe',
                            tone: GuardiaTone.neutral,
                            title: isTaglish
                                ? 'Walang nahanap para sa "$_searchQuery"'
                                : 'No verified match for "$_searchQuery"',
                            description: isTaglish
                                ? 'I-check ang spelling — madalas gumagawa ng kahawig na pangalan ang scammers.'
                                : 'Check the spelling — scammers often invent lookalike domains.',
                            actionLabel: isTaglish
                                ? 'I-clear ang filter'
                                : 'Reset filters',
                            onAction: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _selectedDirectoryCategory = 'All';
                              });
                            },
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
                                      isTaglish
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
                                  !isCategoryFiltered &&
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
                                    color: palette.surfaceMuted
                                        .withValues(alpha: 0.5),
                                    alignment: Alignment.center,
                                    child: Text(
                                      _showAllDirectory
                                          ? (isTaglish
                                              ? 'Bawasan ang listahan'
                                              : 'Show top $_collapsedDirectoryCount')
                                          : (isTaglish
                                              ? 'Ipakita lahat ($totalDirectoryCount)'
                                              : 'Show all $totalDirectoryCount'),
                                      textAlign: TextAlign.center,
                                      style: AppTypography.label.copyWith(
                                        fontSize: 14,
                                        color: palette.isDark
                                            ? palette.brandLight
                                            : palette.brandDark,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 26),

                // 7. Official PH Hotlines
                EditorialSectionHeader(
                  title: strings.hotlinesHeading,
                  count: LearnContent.officialHotlines.length,
                  leadingIcon: 'phone-call',
                ),
                const SizedBox(height: 10),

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
                                isTaglish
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

    if (!widget.showBackButton) return body;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            palette.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            palette.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: body,
      ),
    );
  }
}

class _SpotterHeroCard extends StatelessWidget {
  const _SpotterHeroCard({
    required this.settings,
    required this.strings,
    required this.onStartQuiz,
  });

  final AppSettings settings;
  final AppStrings strings;
  final VoidCallback onStartQuiz;

  List<Color> _canopyColors(AppPalette palette) {
    return switch (palette.id) {
      AppThemeId.sage => const [Color(0xFF1A1B1F), Color(0xFF0E0F12)],
      AppThemeId.manila => const [Color(0xFF282320), Color(0xFF161311)],
      AppThemeId.gabi => const [Color(0xFF141518), Color(0xFF09090B)],
      AppThemeId.araw => const [Color(0xFF0C0C0E), Color(0xFF000000)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final roundLength = RescueAndTrainerData.spotterRoundLength;
    final totalQuestions = RescueAndTrainerData.spotterQuestions.length;
    final hasProgress = settings.quizTotalAnswered > 0;
    final accuracy = hasProgress
        ? ((settings.quizTotalCorrect / settings.quizTotalAnswered) * 100)
            .round()
        : 0;

    final String subtitleLine;
    if (hasProgress) {
      subtitleLine = strings.isTaglish
          ? 'Best streak ${settings.quizBestStreak} · $accuracy% tama · $totalQuestions drills'
          : 'Best streak ${settings.quizBestStreak} · $accuracy% accuracy · $totalQuestions drills';
    } else {
      subtitleLine = strings.isTaglish
          ? '$roundLength, 15, o lahat ng $totalQuestions PH scam scenarios'
          : '$roundLength, 15, or all $totalQuestions real PH scam scenarios';
    }

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.isTaglish
              ? '$totalQuestions PH SCAM DRILLS'
              : '$totalQuestions PH SCAM DRILLS',
          style: AppTypography.eyebrow.copyWith(
            fontSize: 10.5,
            letterSpacing: 1.2,
            color: GuardiaHeroCanopy.inkMuted,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Real or Scam?',
          style: AppTypography.h1.copyWith(
            fontSize: 25,
            color: GuardiaHeroCanopy.ink,
            height: 1.08,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitleLine,
          style: AppTypography.meta.copyWith(
            fontSize: 13.5,
            color: GuardiaHeroCanopy.ink.withValues(alpha: 0.84),
          ),
        ),
      ],
    );

    return SurfaceCard(
      padding: EdgeInsets.zero,
      radius: AppRadius.xl,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _canopyColors(palette),
      ),
      borderColor: palette.isDark
          ? palette.brandBorder.withValues(alpha: 0.45)
          : null,
      noBorder: !palette.isDark,
      child: ClipRRect(
        borderRadius: AppRadius.borderXl,
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _HeroRadarArcsPainter(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  textBlock,
                  const SizedBox(height: 15),
                  PrimaryButton(
                    label: strings.isTaglish
                        ? 'Simulan ang Quiz'
                        : 'Start Quiz',
                    trailingIcon: 'arrow-right',
                    minHeight: 46,
                    borderRadius: AppRadius.borderPill,
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0A1512),
                    onPressed: onStartQuiz,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroRadarArcsPainter extends CustomPainter {
  const _HeroRadarArcsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final origin = Offset(size.width * 0.84, size.height * 0.34);
    final radii = <double>[
      size.width * 0.16,
      size.width * 0.30,
      size.width * 0.46,
    ];
    const alphas = <double>[0.10, 0.08, 0.06];
    for (var i = 0; i < radii.length; i++) {
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: alphas[i])
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = true;
      canvas.drawCircle(origin, radii[i], paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroRadarArcsPainter oldDelegate) => false;
}

class _QuickActionsBentoPair extends StatelessWidget {
  const _QuickActionsBentoPair({
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.hasCallGuard,
    required this.onOpenEmergencyRescue,
    required this.onOpenCallGuardOrGuide,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final bool hasCallGuard;
  final VoidCallback onOpenEmergencyRescue;
  final VoidCallback onOpenCallGuardOrGuide;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final rescueCard = _QuickActionBentoCard(
      iconName: 'shield-alert',
      tone: GuardiaTone.danger,
      title: 'Emergency Kit',
      subtitle: isTaglish ? 'Na-click o nabayaran?' : 'Clicked or paid?',
      hapticsEnabled: hapticsEnabled,
      onTap: onOpenEmergencyRescue,
    );

    final callCard = _QuickActionBentoCard(
      iconName: 'video',
      tone: GuardiaTone.brand,
      title: hasCallGuard
          ? 'Call Guard'
          : (isTaglish ? 'Gabay sa Call' : 'Call Guide'),
      subtitle: isTaglish ? 'Suriin ang video call' : 'Test video calls',
      hapticsEnabled: hapticsEnabled,
      onTap: onOpenCallGuardOrGuide,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final shouldStack = textScale >= 1.5 || constraints.maxWidth < 280;
        if (shouldStack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              rescueCard,
              const SizedBox(height: 10),
              callCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: rescueCard),
              const SizedBox(width: 10),
              Expanded(child: callCard),
            ],
          ),
        );
      },
    );
  }
}

class _QuickActionBentoCard extends StatelessWidget {
  const _QuickActionBentoCard({
    required this.iconName,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final GuardiaTone tone;
  final String title;
  final String subtitle;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      semanticLabel: '$title. $subtitle',
      child: SurfaceCard(
        padding: const EdgeInsets.all(15),
        radius: AppRadius.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TintedIconBadge(
                  iconName: iconName,
                  size: 34,
                  radius: 10,
                  tone: tone,
                ),
                PixelIcon(
                  'chevron-right',
                  size: 16,
                  color: palette.muted,
                ),
              ],
            ),
            const SizedBox(height: 11),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title.copyWith(
                    fontSize: 15,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LearnFilterPill extends StatelessWidget {
  const _LearnFilterPill({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
    this.iconName,
  });

  final String label;
  final String? iconName;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final fg = selected ? palette.ctaInk : palette.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : AppDurations.selection,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.ctaFill : palette.surface,
            borderRadius: AppRadius.borderPill,
            border: selected
                ? null
                : Border.all(
                    color: palette.showDefaultCardBorder
                        ? palette.line
                        : palette.line.withValues(alpha: 0.8),
                    width: palette.showDefaultCardBorder
                        ? palette.cardBorderWidth
                        : 0.75,
                  ),
            boxShadow: selected ? const [] : palette.cardShadows,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (iconName != null) ...[
                PixelIcon(iconName!, size: 13.5, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackSectionHeader extends StatelessWidget {
  const _TrackSectionHeader({
    required this.track,
    required this.guideCount,
    required this.isTaglish,
  });

  final ScamGuideTrack track;
  final int guideCount;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isAdvanced = track == ScamGuideTrack.advanced;
    return Row(
      children: [
        PixelIcon(
          isAdvanced ? 'cpu-ai' : 'book-open',
          size: 14,
          color: isAdvanced ? palette.brand : palette.muted,
        ),
        const SizedBox(width: 7),
        Text(
          track.label(isTaglish: isTaglish).toUpperCase(),
          style: AppTypography.eyebrow.copyWith(
            fontSize: 11,
            letterSpacing: 1.1,
            color: isAdvanced ? palette.brand : palette.muted,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$guideCount',
          style: AppTypography.monoSmall.copyWith(
            fontSize: 11,
            color: palette.muted,
          ),
        ),
      ],
    );
  }
}

/// Compact lesson card — one line of context, tap pops out the full lesson.
class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.guide,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.tone,
    required this.onTap,
  });

  final ScamGuideCard guide;
  final bool isTaglish;
  final bool hapticsEnabled;
  final GuardiaTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      semanticLabel:
          '${guide.title(isTaglish: isTaglish)}. ${guide.summary(isTaglish: isTaglish)}',
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        radius: AppRadius.lg,
        child: Row(
          children: [
            TintedIconBadge(
              iconName: guide.iconName,
              size: 38,
              iconSize: 17,
              radius: 11,
              tone: tone,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guide.title(isTaglish: isTaglish),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 14.5,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    guide.summary(isTaglish: isTaglish),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PixelIcon('chevron-right', size: 16, color: palette.muted),
          ],
        ),
      ),
    );
  }
}

class _GuideCalloutBox extends StatelessWidget {
  const _GuideCalloutBox({
    required this.iconName,
    required this.accentColor,
    required this.fillColor,
    required this.borderColor,
    required this.label,
    required this.body,
  });

  final String iconName;
  final Color accentColor;
  final Color fillColor;
  final Color borderColor;
  final String label;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: fillColor.withValues(alpha: palette.isDark ? 0.72 : 0.8),
        borderRadius: AppRadius.borderMd,
        border: Border.all(
          color: borderColor.withValues(alpha: 0.7),
          width: 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PixelIcon(iconName, size: 13.5, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.eyebrow.copyWith(
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            body,
            style: AppTypography.bodySoft.copyWith(
              fontSize: 14,
              height: 1.48,
              color: palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideActionPill extends StatelessWidget {
  const _GuideActionPill({
    required this.label,
    required this.leadingIcon,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String label;
  final String leadingIcon;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = palette.isDark ? palette.brandLight : palette.brandDark;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderMd,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: AppRadius.borderMd,
          border: Border.all(
            color: palette.brandBorder,
            width: 0.9,
          ),
          boxShadow: palette.cardShadows,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(leadingIcon, size: 15, color: fg),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(width: 6),
            PixelIcon('arrow-right', size: 14, color: fg),
          ],
        ),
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
    final stackActions = textScale >= 1.5;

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
                color: palette.surfaceMuted,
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
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _DomainContrastPill(
              iconName: 'shield-check',
              text: institution.officialDomain,
              fillColor: palette.riskLowTint,
              borderColor: palette.riskLowBorder,
              inkColor: palette.riskLow,
            ),
            _DomainContrastPill(
              iconName: 'shield-ban',
              text:
                  '${strings.isTaglish ? 'Peke' : 'Fake'}: ${institution.commonFakeExample}',
              fillColor: palette.riskHighTint,
              borderColor: palette.riskHighBorder,
              inkColor: palette.riskHigh,
            ),
          ],
        ),
        const SizedBox(height: 5),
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
          backgroundColor: palette.surfaceMuted,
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
            iconColor: palette.isDark ? palette.brandLight : palette.brandDark,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: TintedIconBadge(
                    iconName: institution.iconName,
                    size: 36,
                    radius: 10,
                    tone: GuardiaTone.brand,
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

class _DomainContrastPill extends StatelessWidget {
  const _DomainContrastPill({
    required this.iconName,
    required this.text,
    required this.fillColor,
    required this.borderColor,
    required this.inkColor,
  });

  final String iconName;
  final String text;
  final Color fillColor;
  final Color borderColor;
  final Color inkColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: borderColor.withValues(alpha: 0.75),
          width: 0.75,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(iconName, size: 12, color: inkColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: AppTypography.monoSmall.copyWith(
                fontSize: 11.5,
                color: inkColor,
                fontWeight: FontWeight.w600,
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
    final stackActions = textScale >= 1.5;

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
            color: palette.isDark ? palette.brandLight : palette.brandDark,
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
          backgroundColor: palette.surfaceMuted,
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
            iconColor: palette.isDark ? palette.brandLight : palette.brandDark,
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
                const TintedIconBadge(
                  iconName: 'phone-call',
                  size: 36,
                  radius: 10,
                  tone: GuardiaTone.brand,
                ),
                const SizedBox(width: 12),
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
          child: PixelIcon(iconName, size: 17, color: iconColor),
        ),
      ),
    );
  }
}
