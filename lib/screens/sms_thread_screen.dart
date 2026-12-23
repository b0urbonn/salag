import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/scam_analyzer.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';

/// Full SMS conversation thread viewer with automatic inline scam risk banners
/// on every incoming message, 1-tap Inspect X-Ray handoff, and real SMS reply.
class SmsThreadScreen extends StatefulWidget {
  const SmsThreadScreen({
    super.key,
    required this.address,
    required this.settings,
    required this.analyzer,
    required this.androidBridge,
    required this.onInspectAnalysis,
  });

  final String address;
  final AppSettings settings;
  final ScamAnalyzer analyzer;
  final AndroidBridge androidBridge;
  final ValueChanged<AnalysisResult> onInspectAnalysis;

  @override
  State<SmsThreadScreen> createState() => _SmsThreadScreenState();
}

class _SmsThreadScreenState extends State<SmsThreadScreen> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<SmsChatMessage> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  StreamSubscription<LiveSmsAlert>? _liveSub;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _liveSub = widget.androidBridge.liveSmsEventStream.listen((event) {
      if (event.sender.trim() == widget.address.trim()) {
        _loadMessages();
      }
    });
  }

  Future<void> _loadMessages() async {
    final loaded =
        await widget.androidBridge.loadSmsThreadMessages(widget.address);
    if (!mounted) return;
    setState(() {
      _messages = loaded;
      _loading = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sending) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();

    setState(() => _sending = true);
    final ok = await widget.androidBridge.sendSms(
      address: widget.address,
      body: text,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (ok) {
      _replyController.clear();
      // Optimistically show sent message + refresh from Telephony provider
      setState(() {
        _messages = [
          ..._messages,
          SmsChatMessage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            address: widget.address,
            body: text,
            timestamp: DateTime.now(),
            isIncoming: false,
          ),
        ];
      });
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) await _loadMessages();
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Could not send SMS. Make sure SMS permissions are granted.',
            ),
          ),
        );
    }
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 14, 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(bottom: BorderSide(color: palette.line)),
              ),
              child: Row(
                children: [
                  SpringButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    borderRadius: AppRadius.borderPill,
                    semanticLabel: isTl ? 'Bumalik' : 'Back',
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: PixelIcon('arrow-right', size: 20, flipX: true),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title.copyWith(
                            color: palette.ink,
                          ),
                        ),
                        Text(
                          isTl
                              ? 'Awtomatikong sinuri offline'
                              : 'Auto-scanned offline by Hinto Muna',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta.copyWith(
                            fontSize: 12,
                            color: palette.brand,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SpringButton(
                    onPressed: () =>
                        widget.androidBridge.openDialer(widget.address),
                    borderRadius: AppRadius.borderPill,
                    semanticLabel: 'Call sender',
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: palette.tint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'phone-call',
                        size: 18,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Message bubbles
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              isTl
                                  ? 'Walang mensahe sa thread na ito.'
                                  : 'No messages in this thread yet.',
                              style: AppTypography.bodyMuted.copyWith(
                                color: palette.muted,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final msg = _messages[index];
                            final analysis = msg.isIncoming
                                ? widget.analyzer.analyze(
                                    msg.body,
                                    source: 'sms',
                                    now: msg.timestamp,
                                  )
                                : null;
                            return _SmsBubble(
                              message: msg,
                              analysis: analysis,
                              isTaglish: isTl,
                              onInspect: analysis == null
                                  ? null
                                  : () => widget.onInspectAnalysis(analysis),
                            );
                          },
                        ),
            ),

            // Reply bar
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: BorderSide(color: palette.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      minLines: 1,
                      maxLines: 4,
                      style: AppTypography.body.copyWith(color: palette.ink),
                      decoration: InputDecoration(
                        hintText: isTl ? 'Mag-reply ng SMS...' : 'Text message...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringButton(
                    onPressed: _sending ? null : _sendReply,
                    borderRadius: AppRadius.borderPill,
                    semanticLabel: 'Send SMS',
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: palette.brand,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: _sending
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.ctaInk,
                              ),
                            )
                          : PixelIcon(
                              'arrow-right',
                              size: 20,
                              color: palette.isDark
                                  ? palette.canvas
                                  : palette.surface,
                            ),
                    ),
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

class _SmsBubble extends StatelessWidget {
  const _SmsBubble({
    required this.message,
    required this.analysis,
    required this.isTaglish,
    this.onInspect,
  });

  final SmsChatMessage message;
  final AnalysisResult? analysis;
  final bool isTaglish;
  final VoidCallback? onInspect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isIncoming = message.isIncoming;
    final flagged = analysis != null && analysis!.riskLevel != RiskLevel.low;
    final riskPalette =
        flagged ? RiskPalette.of(analysis!.riskLevel, palette) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: isIncoming ? Alignment.centerLeft : Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
          ),
          child: Column(
            crossAxisAlignment:
                isIncoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: isIncoming
                      ? (flagged ? riskPalette!.tint : palette.surface)
                      : palette.brand,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isIncoming ? 6 : 18),
                    bottomRight: Radius.circular(isIncoming ? 18 : 6),
                  ),
                  border: flagged
                      ? Border.all(color: riskPalette!.border, width: 1.2)
                      : null,
                  boxShadow: palette.cardShadows,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (flagged)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        color: riskPalette!.accent.withValues(alpha: 0.14),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              riskPalette.iconName,
                              size: 14,
                              color: riskPalette.accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${analysis!.riskLevel == RiskLevel.high ? (isTaglish ? 'MATAAS ANG RED FLAGS' : 'HIGH SCAM RISK') : (isTaglish ? 'KAHINA-HINALA' : 'SUSPICIOUS')} · ${analysis!.score}/100',
                                style: AppTypography.monoSmall.copyWith(
                                  color: riskPalette.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Text(
                        message.body,
                        style: AppTypography.body.copyWith(
                          fontSize: 15,
                          color: isIncoming
                              ? palette.ink
                              : (palette.isDark
                                  ? palette.canvas
                                  : palette.surface),
                        ),
                      ),
                    ),
                    if (isIncoming && onInspect != null)
                      InkWell(
                        onTap: onInspect,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: flagged
                                    ? riskPalette!.border
                                    : palette.line,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PixelIcon(
                                'shield-alert',
                                size: 14,
                                color: flagged
                                    ? riskPalette!.accent
                                    : palette.brand,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  flagged
                                      ? (isTaglish
                                          ? 'Suriin ang Red Flags at Link X-Ray'
                                          : 'Inspect Red Flags & Link X-Ray')
                                      : (isTaglish
                                          ? 'Tingnan ang scan details'
                                          : 'View scan details'),
                                  style: AppTypography.label.copyWith(
                                    fontSize: 12.5,
                                    color: flagged
                                        ? riskPalette!.accent
                                        : palette.brand,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              PixelIcon(
                                'chevron-right',
                                size: 14,
                                color: flagged
                                    ? riskPalette!.accent
                                    : palette.brand,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatTime(message.timestamp),
                style: AppTypography.meta.copyWith(
                  fontSize: 11,
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ampm';
  }
}
