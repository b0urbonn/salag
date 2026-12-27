// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/data/scam_spotter_data.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Dedicated offline Verified PH Directory & Emergency Hotlines screen,
/// accessible from Settings so users can quickly verify official domains vs
/// common fakes and dial agencies in 1 tap.
class DirectoryHotlinesScreen extends StatefulWidget {
  const DirectoryHotlinesScreen({
    super.key,
    required this.settings,
    required this.androidBridge,
  });

  final AppSettings settings;
  final AndroidBridge androidBridge;

  @override
  State<DirectoryHotlinesScreen> createState() =>
      _DirectoryHotlinesScreenState();
}

class _DirectoryHotlinesScreenState extends State<DirectoryHotlinesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';

  bool get _isTaglish => widget.settings.language == AppLanguage.taglish;

  List<String> get _categories {
    final seen = <String>{};
    final result = <String>['All'];
    for (final item in RescueAndTrainerData.verifiedDirectory) {
      if (seen.add(item.category)) {
        result.add(item.category);
      }
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VerifiedInstitution> _filteredDirectory() {
    final q = _query.trim().toLowerCase();
    return RescueAndTrainerData.verifiedDirectory
        .where((item) {
          final matchesCategory =
              _selectedCategory == 'All' || item.category == _selectedCategory;
          if (!matchesCategory) return false;
          if (q.isEmpty) return true;
          return item.name.toLowerCase().contains(q) ||
              item.category.toLowerCase().contains(q) ||
              item.officialDomain.toLowerCase().contains(q) ||
              item.hotline.toLowerCase().contains(q) ||
              item.commonFakeExample.toLowerCase().contains(q);
        })
        .toList(growable: false);
  }

  Future<void> _copyText(String text, String message) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showGuardiaSnackBar(context, SnackBar(content: Text(message)));
  }

  Future<void> _dial(String? number, String label, String fallback) async {
    if (number == null || number.isEmpty) {
      await _copyText(
        fallback,
        _isTaglish
            ? 'Nakopya ang $label: $fallback'
            : 'Copied $label: $fallback',
      );
      return;
    }
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await widget.androidBridge.openDialer(number);
    if (!mounted) return;
    if (!opened) {
      await _copyText(
        number,
        _isTaglish
            ? 'Hindi mabuksan ang dialer. Nakopya ang $number.'
            : 'Could not open dialer. Copied $number.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final haptics = widget.settings.hapticsEnabled;
    final directory = _filteredDirectory();
    final isTaglish = _isTaglish;
    final categories = _categories;
    final backLabel = isTaglish ? 'Bumalik' : 'Back';

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 36,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sleek Compact Brand Canopy Header
            GuardiaHeroCanopy(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              bottomRadius: 24,
              radarCenter: const Alignment(0.86, -0.25),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Tooltip(
                            message: backLabel,
                            child: SpringButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              haptic: haptics,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel: backLabel,
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: GuardiaHeroCanopy.glassFill,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: GuardiaHeroCanopy.glassBorder,
                                    width: 0.75,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const PixelIcon(
                                  'arrow-right',
                                  size: 18,
                                  color: GuardiaHeroCanopy.ink,
                                  flipX: true,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isTaglish
                                  ? 'Opisyal na Direktoryo at Hotlines'
                                  : 'Directory & Hotlines',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.h2.copyWith(
                                fontSize: 20,
                                color: GuardiaHeroCanopy.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(left: 2),
                        child: Text(
                          isTaglish
                              ? '${RescueAndTrainerData.verifiedDirectory.length} verified PH domains · 100% offline reference'
                              : '${RescueAndTrainerData.verifiedDirectory.length} verified PH domains · 100% offline reference',
                          style: AppTypography.meta.copyWith(
                            fontSize: 12.5,
                            color: GuardiaHeroCanopy.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Official Emergency Hotlines
                      StaggeredBlurReveal(
                        index: 0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            EditorialSectionHeader(
                              title: isTaglish
                                  ? 'OPISYAL NA PH HOTLINES'
                                  : 'OFFICIAL PH HOTLINES',
                              count: LearnContent.officialHotlines.length,
                              leadingIcon: 'phone-call',
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
                            ),
                            SurfaceCard(
                              padding: EdgeInsets.zero,
                              radius: AppRadius.lg,
                              child: ClipRRect(
                                borderRadius: AppRadius.borderLg,
                                child: Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < LearnContent.officialHotlines.length;
                                      i++
                                    ) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 16,
                                          color: palette.line,
                                        ),
                                      _HotlineRow(
                                        hotline:
                                            LearnContent.officialHotlines[i],
                                        isTaglish: isTaglish,
                                        hapticsEnabled: haptics,
                                        onCall: () {
                                          final h =
                                              LearnContent.officialHotlines[i];
                                          _dial(
                                            h.dialNumber,
                                            h.agency,
                                            h.contactDisplay,
                                          );
                                        },
                                        onCopy: () {
                                          final h =
                                              LearnContent.officialHotlines[i];
                                          _copyText(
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
                      const SizedBox(height: 24),

                      // 2. Searchable Verified PH Directory
                      StaggeredBlurReveal(
                        index: 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            EditorialSectionHeader(
                              title: isTaglish
                                  ? 'VERIFIED NA PH DIRECTORY'
                                  : 'VERIFIED PH DIRECTORY',
                              countLabel:
                                  '${RescueAndTrainerData.verifiedDirectory.length} offline',
                              leadingIcon: 'globe',
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
                            ),
                            GuardiaSearchPill(
                              controller: _searchController,
                              hintText: isTaglish
                                  ? 'Hanapin ang GCash, BDO, LTO, SSS, J&T...'
                                  : 'Search GCash, BDO, LTO, SSS, J&T...',
                              clearSemanticLabel: isTaglish
                                  ? 'I-clear ang search'
                                  : 'Clear search',
                              hapticsEnabled: haptics,
                              onChanged: (v) => setState(() => _query = v),
                              onClear: () => setState(() => _query = ''),
                            ),
                            const SizedBox(height: 10),

                            // Single-Row Horizontal Category Filter Pills
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
                              child: Row(
                                children: [
                                  for (
                                    var i = 0;
                                    i < categories.length;
                                    i++
                                  ) ...[
                                    if (i > 0) const SizedBox(width: 8),
                                    _DirectoryCategoryPill(
                                      label: categories[i] == 'All' && isTaglish
                                          ? 'Lahat'
                                          : categories[i],
                                      selected:
                                          _selectedCategory == categories[i],
                                      hapticsEnabled: haptics,
                                      onTap: () => setState(
                                        () => _selectedCategory = categories[i],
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
                                child: directory.isEmpty
                                    ? GuardiaEmptyState(
                                        compact: true,
                                        iconName: 'globe',
                                        tone: GuardiaTone.neutral,
                                        title: isTaglish
                                            ? 'Walang nahanap para sa "$_query".'
                                            : 'No verified match for "$_query".',
                                        description: isTaglish
                                            ? 'I-check ang spelling o subukan sa lahat ng kategorya.'
                                            : 'Double-check spelling or switch back to all categories.',
                                        actionLabel: isTaglish
                                            ? 'I-clear ang filter'
                                            : 'Reset filters',
                                        onAction: () {
                                          _searchController.clear();
                                          setState(() {
                                            _query = '';
                                            _selectedCategory = 'All';
                                          });
                                        },
                                      )
                                    : Column(
                                        children: [
                                          for (
                                            var i = 0;
                                            i < directory.length;
                                            i++
                                          ) ...[
                                            if (i > 0)
                                              Divider(
                                                height: 1,
                                                indent: 16,
                                                color: palette.line,
                                              ),
                                            _DirectoryRow(
                                              inst: directory[i],
                                              isTaglish: isTaglish,
                                              hapticsEnabled: haptics,
                                              onCopyDomain: () => _copyText(
                                                directory[i].officialDomain,
                                                isTaglish
                                                    ? 'Nakopya ang opisyal na domain: ${directory[i].officialDomain}'
                                                    : 'Copied official domain: ${directory[i].officialDomain}',
                                              ),
                                              onCall: () => _dial(
                                                directory[i].dialNumber,
                                                directory[i].name,
                                                directory[i].hotline,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectoryCategoryPill extends StatelessWidget {
  const _DirectoryCategoryPill({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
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
          child: Text(
            label,
            style: AppTypography.label.copyWith(
              fontSize: 13,
              color: selected ? palette.ctaInk : palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _HotlineRow extends StatelessWidget {
  const _HotlineRow({
    required this.hotline,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onCall,
    required this.onCopy,
  });

  final OfficialHotline hotline;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onCall;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackActions = textScale >= 1.5;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hotline.agency,
          style: AppTypography.label.copyWith(
            fontSize: 14.5,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          hotline.contactDisplay,
          style: AppTypography.monoSmall.copyWith(
            color: palette.isDark ? palette.brandLight : palette.brandDark,
            fontWeight: FontWeight.w600,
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

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActionCircle(
          iconName: 'clipboard-copy',
          tooltip: isTaglish ? 'Kopyahin' : 'Copy',
          backgroundColor: palette.surfaceMuted,
          iconColor: palette.inkSoft,
          hapticsEnabled: hapticsEnabled,
          onTap: onCopy,
        ),
        if (hotline.dialNumber != null) ...[
          const SizedBox(width: 8),
          _ActionCircle(
            iconName: 'phone-call',
            tooltip: isTaglish ? 'Tawagan' : 'Call',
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
              children: [info, const SizedBox(height: 10), actions],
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
                Expanded(child: info),
                const SizedBox(width: 10),
                actions,
              ],
            ),
    );
  }
}

class _DirectoryRow extends StatelessWidget {
  const _DirectoryRow({
    required this.inst,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onCopyDomain,
    required this.onCall,
  });

  final VerifiedInstitution inst;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onCopyDomain;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackActions = textScale >= 1.5;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              inst.name,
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
                inst.category,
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
            _DomainPill(
              iconName: 'shield-check',
              text: inst.officialDomain,
              fillColor: palette.riskLowTint,
              borderColor: palette.riskLowBorder,
              inkColor: palette.riskLow,
            ),
            _DomainPill(
              iconName: 'shield-ban',
              text: '${isTaglish ? 'Peke' : 'Fake'}: ${inst.commonFakeExample}',
              fillColor: palette.riskHighTint,
              borderColor: palette.riskHighBorder,
              inkColor: palette.riskHigh,
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          inst.hotline,
          style: AppTypography.meta.copyWith(
            fontSize: 12,
            color: palette.muted,
          ),
        ),
      ],
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActionCircle(
          iconName: 'clipboard-copy',
          tooltip: 'Copy ${inst.officialDomain}',
          backgroundColor: palette.surfaceMuted,
          iconColor: palette.inkSoft,
          hapticsEnabled: hapticsEnabled,
          onTap: onCopyDomain,
        ),
        if (inst.dialNumber != null) ...[
          const SizedBox(width: 8),
          _ActionCircle(
            iconName: 'phone-call',
            tooltip: 'Call ${inst.name}',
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
              children: [info, const SizedBox(height: 10), actions],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: TintedIconBadge(
                    iconName: inst.iconName,
                    size: 36,
                    radius: 10,
                    tone: GuardiaTone.brand,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: info),
                const SizedBox(width: 10),
                actions,
              ],
            ),
    );
  }
}

class _DomainPill extends StatelessWidget {
  const _DomainPill({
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

class _ActionCircle extends StatelessWidget {
  const _ActionCircle({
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
