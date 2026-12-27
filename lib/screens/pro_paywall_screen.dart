// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/pro/pro_entitlement.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';

bool _openingPaywall = false;

/// Opens the Guardia Lifetime paywall. Returns `true` when Pro was unlocked
/// (purchase completed or already owned), `false` otherwise.
Future<bool> showProPaywall(
  BuildContext context, {
  bool isTaglish = false,
}) async {
  final pro = ProEntitlement.instance;
  if (pro.isPro) return true;
  await pro.ensureInitialized();
  if (pro.isPro) return true;
  if (_openingPaywall || !context.mounted) return false;
  _openingPaywall = true;
  try {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProPaywallScreen(isTaglish: isTaglish),
      ),
    );
    return result ?? pro.isPro;
  } finally {
    _openingPaywall = false;
  }
}

/// Guardia Lifetime paywall — one-time unlock for Deepfake Call Guard,
/// on-device AI brains, Adware Cleaner, extended scan history (and Web Guard
/// online filterlists on Direct Edition only).
class ProPaywallScreen extends StatefulWidget {
  const ProPaywallScreen({
    super.key,
    this.isTaglish = false,
    this.isDirectEditionOverride,
  });

  final bool isTaglish;
  final bool? isDirectEditionOverride;

  @override
  State<ProPaywallScreen> createState() => _ProPaywallScreenState();
}

class _ProPaywallScreenState extends State<ProPaywallScreen> {
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    ProEntitlement.instance.addListener(_onEntitlementChanged);
  }

  @override
  void dispose() {
    ProEntitlement.instance.removeListener(_onEntitlementChanged);
    super.dispose();
  }

  void _onEntitlementChanged() {
    if (!mounted) return;
    if (ProEntitlement.instance.isPro) {
      if (_popped) return;
      _popped = true;
      final nav = Navigator.of(context);
      if (nav.canPop()) {
        nav.pop(true);
      }
    } else {
      setState(() {});
    }
  }

  List<({String icon, String title, String subtitle})> _features(
    bool tl, {
    required bool isDirectEdition,
  }) => [
    (
      icon: 'scan-face',
      title: 'Deepfake Call Guard',
      subtitle: tl
          ? 'Unlimited live video-call deepfake scan at photo scan (10 libre bawat araw)'
          : 'Unlimited live video-call deepfake detection + photo scans (10 free/day)',
    ),
    (
      icon: 'cpu-ai',
      title: 'On-Device AI Brains',
      subtitle: tl
          ? 'I-download ang local LLM (Qwen / Gemma) — 100% offline at pribado'
          : 'Download local LLM brains (Qwen / Gemma) — 100% offline & private',
    ),
    if (isDirectEdition)
      (
        icon: 'globe',
        title: 'Web Guard Filterlists',
        subtitle: tl
            ? 'Online blocklists, custom URLs, at auto-refresh'
            : 'Online blocklists, custom URLs & auto-refresh',
      ),
    (
      icon: 'shield-search',
      title: 'Adware Cleaner',
      subtitle: tl
          ? 'Scan at tanggalin ang OEM bloat at pop-up apps'
          : 'Scan & remove OEM bloat and pop-up apps',
    ),
    (
      icon: 'history',
      title: 'Extended History',
      subtitle: tl
          ? '1,000 scans at 500 call records (libre: 150 at 100)'
          : '1,000 scans & 500 call records kept (free: 150 & 100)',
    ),
  ];

  String _errorMessage(String errorCode, bool isTl) {
    if (errorCode == 'store_unavailable') {
      return isTl
          ? 'Hindi ma-connect sa Play Store. Kailangan ng Play Store account ang purchase.'
          : 'Could not reach the Play Store. A Play Store account is required to purchase.';
    }
    if (errorCode == 'product_not_found' ||
        errorCode == 'product_unavailable') {
      return isTl
          ? 'Hindi pa available ang Guardia Lifetime sa Play Store ngayon. Subukan ulit mamaya.'
          : 'Guardia Lifetime is temporarily unavailable on Google Play. Please try again shortly.';
    }
    if (errorCode == 'restore_failed') {
      return isTl
          ? 'Hindi ma-restore ang purchase. Suriin ang internet connection at subukan ulit.'
          : 'Could not restore your purchase. Check your connection and try again.';
    }
    return isTl
        ? 'May nagkaproblema sa purchase. Subukan ulit.'
        : 'Something went wrong with the purchase. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.isTaglish;
    final pro = ProEntitlement.instance;
    final isDirect = widget.isDirectEditionOverride ?? pro.isDirectEdition;
    final price = pro.priceLabel ?? '₱249';
    final features = _features(isTl, isDirectEdition: isDirect);
    final isBusy = pro.purchasing || pro.restoring;

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        backgroundColor: palette.canvas,
        elevation: 0,
        leading: IconButton(
          tooltip: isTl ? 'Isara' : 'Close',
          onPressed: () {
            if (_popped) return;
            _popped = true;
            Navigator.of(context).pop(false);
          },
          icon: PixelIcon('x-circle', size: 22, color: palette.muted),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: palette.brandTint,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: palette.brand.withValues(alpha: 0.3),
                  ),
                ),
                alignment: Alignment.center,
                child: PixelIcon('sparkles', size: 36, color: palette.brand),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Guardia Lifetime',
              textAlign: TextAlign.center,
              style: AppTypography.title.copyWith(
                fontSize: 26,
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isTl
                  ? "Isang beses lang. Sa'yo na forever."
                  : 'One-time purchase. Yours forever.',
              textAlign: TextAlign.center,
              style: AppTypography.meta.copyWith(
                fontSize: 13.5,
                color: palette.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isTl
                  ? 'I-support mo ang Guardia sa pag-avail ng Lifetime.'
                  : 'Show your support by availing Guardia Lifetime.',
              textAlign: TextAlign.center,
              style: AppTypography.meta.copyWith(
                fontSize: 12.5,
                color: palette.brand,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 22),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < features.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: palette.brandTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              features[i].icon,
                              size: 17,
                              color: palette.brand,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  features[i].title,
                                  style: AppTypography.label.copyWith(
                                    fontSize: 14.5,
                                    color: palette.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  features[i].subtitle,
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12.5,
                                    color: palette.muted,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < features.length - 1)
                      Divider(height: 1, color: palette.line),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (pro.purchasePending)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  isTl
                      ? 'Pending pa ang bayad sa Google Play. Kusang maa-unlock ang Guardia Lifetime kapag nakumpirma na ang payment.'
                      : 'Your payment is pending confirmation on Google Play. Guardia Lifetime will unlock automatically once confirmed.',
                  textAlign: TextAlign.center,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.brand,
                  ),
                ),
              ),
            if (pro.lastError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _errorMessage(pro.lastError!, isTl),
                  textAlign: TextAlign.center,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.riskHigh,
                  ),
                ),
              ),
            if (pro.restoreMessage == 'nothing_to_restore')
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  isTl
                      ? 'Walang nakitang Guardia Lifetime purchase sa Play Store account na ito.'
                      : 'No previous Guardia Lifetime purchase was found for this Google Play account.',
                  textAlign: TextAlign.center,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.muted,
                  ),
                ),
              ),
            PrimaryButton(
              label: pro.purchasing
                  ? (isTl ? 'Pinoproseso...' : 'Processing...')
                  : (isTl
                        ? 'I-unlock ang Lifetime — $price'
                        : 'Unlock Lifetime — $price'),
              leadingIcon: 'sparkles',
              minHeight: 52,
              onPressed: isBusy || pro.isPro ? null : pro.purchase,
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: isBusy ? null : pro.restorePurchases,
                child: Text(
                  pro.restoring
                      ? (isTl ? 'Sinusuri...' : 'Checking purchases...')
                      : (isTl ? 'I-restore ang purchase' : 'Restore purchase'),
                  style: AppTypography.label.copyWith(
                    fontSize: 13,
                    color: palette.muted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isTl
                  ? 'Secure ang payment sa Google Play. Walang subscription — bayad ka lang isang beses.'
                  : 'Payments are handled securely by Google Play. No subscription — pay once.',
              textAlign: TextAlign.center,
              style: AppTypography.meta.copyWith(
                fontSize: 11.5,
                color: palette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
