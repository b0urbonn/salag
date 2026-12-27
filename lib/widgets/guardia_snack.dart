import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// App-wide replacement for [ScaffoldMessenger.showSnackBar] that anchors the
/// message to the BOTTOM-CENTER of the screen, floating above the bottom nav
/// bar so it stays visible and centered instead of stretching edge-to-edge.
///
/// Accepts a regular [SnackBar] and re-hosts its content, action, and
/// duration inside a centered floating card above the bottom nav. Falls back to the
/// regular bottom SnackBar when no [Overlay] ancestor exists (e.g. calls made
/// with the Navigator's own context).
void showGuardiaSnackBar(BuildContext context, SnackBar snackBar) {
  if (!context.mounted) return;
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
    return;
  }

  final previous = _TopSnackBarHost._current;
  if (previous != null) {
    try {
      previous.remove();
    } catch (_) {}
  }
  var removed = false;
  late final OverlayEntry entry;
  void removeEntry() {
    if (removed) return;
    removed = true;
    try {
      entry.remove();
    } catch (_) {}
    if (identical(_TopSnackBarHost._current, entry)) {
      _TopSnackBarHost._current = null;
    }
  }

  entry = OverlayEntry(
    builder: (entryContext) =>
        _TopSnackBarCard(snackBar: snackBar, onDismissed: removeEntry),
  );
  _TopSnackBarHost._current = entry;
  overlay.insert(entry);
}

class _TopSnackBarHost {
  static OverlayEntry? _current;
}

class _TopSnackBarCard extends StatefulWidget {
  const _TopSnackBarCard({required this.snackBar, required this.onDismissed});

  final SnackBar snackBar;
  final VoidCallback onDismissed;

  @override
  State<_TopSnackBarCard> createState() => _TopSnackBarCardState();
}

class _TopSnackBarCardState extends State<_TopSnackBarCard> {
  bool _visible = false;
  Timer? _dismissTimer;
  Timer? _removeTimer;

  void _dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (!mounted) {
      widget.onDismissed();
      return;
    }
    setState(() => _visible = false);
    _removeTimer?.cancel();
    _removeTimer = Timer(const Duration(milliseconds: 180), widget.onDismissed);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
    _dismissTimer = Timer(widget.snackBar.duration, _dismiss);
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _removeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snackBar = widget.snackBar;
    final theme = Theme.of(context);
    final palette = context.palette;
    final hasCustomBg = snackBar.backgroundColor != null;
    final contentColor = hasCustomBg ? null : palette.surface;
    final cardColor = snackBar.backgroundColor ?? palette.ink;
    final maxCardHeight = MediaQuery.sizeOf(context).height * 0.35;
    final hasAction = snackBar.action != null;

    final card = IgnorePointer(
      // The whole card is IgnorePointer'd: a decorated Container hit-tests
      // itself via BoxDecoration.hitTest, so ignoring only the content would
      // still let the card claim touches. This lets taps pass straight
      // through to the UI beneath.
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxCardHeight),
        child: Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 12, hasAction ? 96 : 18, 12),
            child: SingleChildScrollView(
              child: DefaultTextStyle(
                style:
                    (theme.snackBarTheme.contentTextStyle ??
                            theme.textTheme.bodyMedium ??
                            const TextStyle())
                        .copyWith(color: contentColor),
                child: IconTheme.merge(
                  data: IconThemeData(color: contentColor),
                  child: snackBar.content,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final maxCardWidth = MediaQuery.sizeOf(context).width * 0.86;

    return Positioned(
      bottom: bottomInset + 96,
      left: 0,
      right: 0,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 1.5),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _visible ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxCardWidth),
              child: Stack(
                children: [
                  card,
                  if (hasAction)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 8,
                      child: Center(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            snackBar.action!.onPressed();
                            _dismiss();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Text(
                              snackBar.action!.label,
                              style: TextStyle(
                                color:
                                    theme.snackBarTheme.actionTextColor ??
                                    palette.surface,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
