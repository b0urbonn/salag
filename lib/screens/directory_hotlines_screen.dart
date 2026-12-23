// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/data/scam_spotter_data.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';

/// Dedicated offline Verified PH Directory & Emergency Hotlines screen,
/// accessible from Settings so users can quickly verify official domains and
/// dial agencies without hunting through lessons.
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

  bool get _isTaglish => widget.settings.language == AppLanguage.taglish;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VerifiedInstitution> _filteredDirectory() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return RescueAndTrainerData.verifiedDirectory;
    return RescueAndTrainerData.verifiedDirectory.where((item) {
      return item.name.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q) ||
          item.officialDomain.toLowerCase().contains(q) ||
          item.hotline.toLowerCase().contains(q) ||
          item.commonFakeExample.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  Future<void> _copyText(String text, String message) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _dial(String? number, String label, String fallback) async {
    if (number == null || number.isEmpty) {
      await _copyText(
        fallback,
        _isTaglish ? 'Nakopya ang $label: $fallback' : 'Copied $label: $fallback',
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

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Clean circular back header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Row(
                    children: [
                      Tooltip(
                        message: isTaglish ? 'Bumalik' : 'Back',
                        child: SpringButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          haptic: haptics,
                          borderRadius: AppRadius.borderPill,
                          semanticLabel: isTaglish ? 'Bumalik' : 'Back',
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: palette.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: palette.line,
                                width: palette.cardBorderWidth,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              'arrow-right',
                              size: 18,
                              color: palette.ink,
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.h2.copyWith(
                            fontSize: 20,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Official Emergency Hotlines
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                          child: Text(
                            isTaglish
                                ? 'OPISYAL NA PH HOTLINES'
                                : 'OFFICIAL PH HOTLINES',
                            style: AppTypography.eyebrow.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ),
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
                                  _HotlineRow(
                                    hotline: LearnContent.officialHotlines[i],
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
                        const SizedBox(height: 22),

                        // 2. Searchable Verified PH Directory
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isTaglish
                                      ? 'VERIFIED NA PH DIRECTORY'
                                      : 'VERIFIED PH DIRECTORY',
                                  style: AppTypography.eyebrow.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                              ),
                              Text(
                                '${RescueAndTrainerData.verifiedDirectory.length} offline',
                                style: AppTypography.monoSmall.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          textInputAction: TextInputAction.search,
                          style: AppTypography.body.copyWith(
                            fontSize: 16,
                            color: palette.ink,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: palette.surface,
                            hintText: isTaglish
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
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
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

                        SurfaceCard(
                          padding: EdgeInsets.zero,
                          radius: AppRadius.lg,
                          child: ClipRRect(
                            borderRadius: AppRadius.borderLg,
                            child: directory.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Text(
                                      isTaglish
                                          ? 'Walang nahanap para sa "$_query".'
                                          : 'No verified match for "$_query".',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.meta.copyWith(
                                        color: palette.muted,
                                      ),
                                    ),
                                  )
                                : Column(
                                    children: [
                                      for (var i = 0;
                                          i < directory.length;
                                          i++) ...[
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
                ),
              ),
            ),
          ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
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
                    color: palette.brandDark,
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
            ),
          ),
          const SizedBox(width: 8),
          SpringButton(
            onPressed: onCopy,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: isTaglish ? 'Kopyahin' : 'Copy',
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.tint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: PixelIcon('copy', size: 16, color: palette.inkSoft),
            ),
          ),
          if (hotline.dialNumber != null) ...[
            const SizedBox(width: 8),
            SpringButton(
              onPressed: onCall,
              haptic: hapticsEnabled,
              borderRadius: AppRadius.borderPill,
              semanticLabel: isTaglish ? 'Tawagan' : 'Call',
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.brandTint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PixelIcon('phone-call', size: 16, color: palette.brand),
              ),
            ),
          ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.brandTint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: PixelIcon(inst.iconName, size: 17, color: palette.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  inst.name,
                  style: AppTypography.label.copyWith(
                    fontSize: 14.5,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${inst.officialDomain} · ${inst.hotline}',
                  style: AppTypography.monoSmall.copyWith(
                    color: palette.brandDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isTaglish
                      ? 'Karaniwang peke: ${inst.commonFakeExample}'
                      : 'Common fake: ${inst.commonFakeExample}',
                  style: AppTypography.meta.copyWith(
                    fontSize: 12,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SpringButton(
            onPressed: onCopyDomain,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: 'Copy ${inst.officialDomain}',
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: palette.tint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: PixelIcon('copy', size: 15, color: palette.inkSoft),
            ),
          ),
          if (inst.dialNumber != null) ...[
            const SizedBox(width: 6),
            SpringButton(
              onPressed: onCall,
              haptic: hapticsEnabled,
              borderRadius: AppRadius.borderPill,
              semanticLabel: 'Call ${inst.name}',
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.brandTint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PixelIcon('phone-call', size: 15, color: palette.brand),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
