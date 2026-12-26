import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/scam_analyzer.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';

/// Extracts a 4-to-8 digit OTP code ONLY from verified-clean (`RiskLevel.low`
/// with zero red flags) incoming OTP messages. Returns `null` for any flagged
/// or suspicious SMS so users are never encouraged to copy scam codes.
String? extractSafeOtpCode(String body, AnalysisResult? analysis) {
  if (analysis == null ||
      analysis.riskLevel != RiskLevel.low ||
      analysis.flags.isNotEmpty) {
    return null;
  }
  final text = body.trim();
  if (text.isEmpty) return null;

  final hasOtpContext = RegExp(
    r'\b(?:otp|one[\s-]?time[\s-]?(?:pin|pass(?:word|code)?)|authentication\s+code|verification\s+code|security\s+code|login\s+code|confirmation\s+code|passcode|pin\s+code)\b',
    caseSensitive: false,
  ).hasMatch(text);
  if (!hasOtpContext) return null;

  // Prefer explicit `<otp keyword> (is|ay|:) <4-8 digits>` matches first.
  final directMatch = RegExp(
    r'\b(?:otp|one[\s-]?time[\s-]?(?:pin|pass(?:word|code)?)|authentication\s+code|verification\s+code|security\s+code|login\s+code|confirmation\s+code|passcode|code)\b[^0-9]{0,24}\b(\d{4,8})\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (directMatch != null) {
    return directMatch.group(1);
  }

  // Fallback: standalone 4-8 digit token not preceded by currency/phone markers.
  final fallback = RegExp(
    r'(?<![\d+./:-])(\d{4,8})(?![\d/:-])',
  ).allMatches(text);
  for (final match in fallback) {
    final code = match.group(1)!;
    // Skip phone-like prefixes and ordinary 4-digit calendar years (2020..2035).
    if (code.startsWith('09') && code.length >= 7) continue;
    final asInt = int.tryParse(code);
    if (code.length == 4 && asInt != null && asInt >= 2020 && asInt <= 2035) {
      continue;
    }
    return code;
  }
  return null;
}

/// Full two-way SMS conversation screen with Signal / Apple Messages craft,
/// trust-first header, collapsible calm scam advisory banner, inline threat
/// micro-cards on flagged messages, safe 1-tap Copy OTP pill on verified-clean
/// OTP texts, quick safe-verify reply chips, multi-select + Select All +
/// bulk delete, and a real SMS reply composer.
class SmsThreadScreen extends StatefulWidget {
  const SmsThreadScreen({
    super.key,
    required this.address,
    required this.settings,
    required this.analyzer,
    required this.androidBridge,
    required this.onInspectAnalysis,
    this.threadId,
    this.contactName,
    this.isDefaultSms = false,
    this.onThreadMutated,
  });

  final String address;
  final int? threadId;
  final String? contactName;
  final AppSettings settings;
  final ScamAnalyzer analyzer;
  final AndroidBridge androidBridge;
  final ValueChanged<AnalysisResult> onInspectAnalysis;
  final bool isDefaultSms;
  final VoidCallback? onThreadMutated;

  @override
  State<SmsThreadScreen> createState() => _SmsThreadScreenState();
}

class _ThreadEntry {
  const _ThreadEntry({
    required this.message,
    required this.analysis,
    this.safeOtpCode,
    this.isPending = false,
  });

  final SmsChatMessage message;
  final AnalysisResult? analysis;
  final String? safeOtpCode;
  final bool isPending;
}

class _SafeVerifyReplyOption {
  const _SafeVerifyReplyOption({
    required this.chipLabelEn,
    required this.chipLabelTl,
    required this.draftEn,
    required this.draftTl,
    required this.iconName,
  });

  final String chipLabelEn;
  final String chipLabelTl;
  final String draftEn;
  final String draftTl;
  final String iconName;
}

const List<_SafeVerifyReplyOption> _kSafeVerifyReplies = [
  _SafeVerifyReplyOption(
    chipLabelEn: 'Verify on voice call first',
    chipLabelTl: 'Tawagan muna sa boses',
    draftEn:
        'I will not click any links or send money yet. Please call me on my saved number first so I can verify.',
    draftTl:
        'Hindi muna ako magki-click ng link o magpapadala ng pera. Tawagan mo muna ako sa lumang number ko para ma-verify.',
    iconName: 'phone-call',
  ),
  _SafeVerifyReplyOption(
    chipLabelEn: 'Ask secret family question',
    chipLabelTl: 'Magtanong ng sikretong tanong',
    draftEn:
        'Before I reply, please answer something only my real family or contact would know.',
    draftTl:
        'Bago ako sumagot, magbigay ka muna ng detalye na totoong pamilya o kakilala ko lang ang nakakaalam.',
    iconName: 'shield-check',
  ),
  _SafeVerifyReplyOption(
    chipLabelEn: 'Checking via official app',
    chipLabelTl: 'Sa official app ko iche-check',
    draftEn:
        'I never share OTP codes or open SMS links. I will check directly inside the official app.',
    draftTl:
        'Hindi ako nagbibigay ng OTP o nagbubukas ng link sa SMS. Direkta kong iche-check sa official app.',
    iconName: 'lock',
  ),
];

class _SmsThreadScreenState extends State<SmsThreadScreen> {
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();

  List<_ThreadEntry> _entries = const [];
  final List<SmsChatMessage> _recentlySent = [];
  RiskLevel _highestRisk = RiskLevel.low;
  bool _loading = true;
  bool _sending = false;
  int _replyLength = 0;
  bool _composerFocused = false;
  bool _advisoryExpanded = false;
  bool _selectionMode = false;
  final Set<String> _selectedIds = <String>{};
  bool _busyDeleting = false;
  String? _copiedOtpMessageId;
  StreamSubscription<LiveSmsAlert>? _liveSub;

  String? get _trimmedContactName {
    final raw = widget.contactName?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  String get _displayName => _trimmedContactName ?? widget.address;

  bool get _hasDraft => _replyController.text.trim().isNotEmpty;

  _ThreadEntry? get _latestFlaggedEntry {
    for (var i = _entries.length - 1; i >= 0; i--) {
      final analysis = _entries[i].analysis;
      if (analysis != null && analysis.riskLevel != RiskLevel.low) {
        return _entries[i];
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _replyController.addListener(_onReplyChanged);
    _replyFocus.addListener(_onComposerFocusChanged);
    _markReadAndLoad(initialLoad: true);
    _liveSub = widget.androidBridge.liveSmsEventStream.listen((event) {
      if (_matchesThreadAddress(event.sender, widget.address)) {
        _markReadAndLoad(initialLoad: false);
      }
    });
  }

  void _onReplyChanged() {
    final nextLen = _replyController.text.length;
    if (nextLen != _replyLength) {
      setState(() => _replyLength = nextLen);
    }
  }

  void _onComposerFocusChanged() {
    if (mounted && _composerFocused != _replyFocus.hasFocus) {
      setState(() => _composerFocused = _replyFocus.hasFocus);
    }
  }

  void _prefillSafeReply(String draft) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _replyController.text = draft;
    _replyController.selection = TextSelection.fromPosition(
      TextPosition(offset: draft.length),
    );
    _replyFocus.requestFocus();
  }

  bool _matchesThreadAddress(String incomingSender, String threadAddress) {
    final a = incomingSender.trim().toLowerCase();
    final b = threadAddress.trim().toLowerCase();
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    final digitsA = a.replaceAll(RegExp(r'[^0-9]'), '');
    final digitsB = b.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsA.length >= 10 && digitsB.length >= 10) {
      return digitsA.substring(digitsA.length - 10) ==
          digitsB.substring(digitsB.length - 10);
    }
    return false;
  }

  Future<void> _markReadAndLoad({required bool initialLoad}) async {
    if (widget.isDefaultSms) {
      await widget.androidBridge.markThreadRead(
        widget.address,
        threadId: widget.threadId,
      );
    }
    await _loadMessages(animateScroll: !initialLoad, scrollToBottom: true);
  }

  List<_ThreadEntry> _buildEntries(
    List<SmsChatMessage> messages, {
    Set<String> pendingIds = const {},
  }) {
    var highest = RiskLevel.low;
    final built = <_ThreadEntry>[];
    for (final msg in messages) {
      final analysis = msg.isIncoming
          ? widget.analyzer.analyze(
              msg.body,
              source: 'sms',
              now: msg.timestamp,
            )
          : null;
      if (analysis != null) {
        if (analysis.riskLevel == RiskLevel.high) {
          highest = RiskLevel.high;
        } else if (analysis.riskLevel == RiskLevel.medium &&
            highest == RiskLevel.low) {
          highest = RiskLevel.medium;
        }
      }
      final safeOtp =
          msg.isIncoming ? extractSafeOtpCode(msg.body, analysis) : null;
      built.add(
        _ThreadEntry(
          message: msg,
          analysis: analysis,
          safeOtpCode: safeOtp,
          isPending: pendingIds.contains(msg.id),
        ),
      );
    }
    _highestRisk = highest;
    return built;
  }

  Future<void> _loadMessages({
    bool animateScroll = false,
    bool scrollToBottom = true,
  }) async {
    final loaded = await widget.androidBridge.loadSmsThreadMessages(
      widget.address,
      threadId: widget.threadId,
    );
    if (!mounted) return;

    final now = DateTime.now();
    _recentlySent.removeWhere(
      (sent) => now.difference(sent.timestamp).inSeconds > 10,
    );

    final merged = List<SmsChatMessage>.from(loaded);
    for (final sent in _recentlySent) {
      final alreadyPresent = merged.any(
        (m) =>
            !m.isIncoming &&
            m.body.trim() == sent.body.trim() &&
            m.timestamp.difference(sent.timestamp).inSeconds.abs() <= 15,
      );
      if (!alreadyPresent) {
        merged.add(sent);
      }
    }

    final built = _buildEntries(merged);
    final validIds = built.map((e) => e.message.id).toSet();
    _selectedIds.removeWhere((id) => !validIds.contains(id));
    if (built.isEmpty && _selectionMode) {
      _selectionMode = false;
      _selectedIds.clear();
    }

    setState(() {
      _entries = built;
      _loading = false;
    });

    if (scrollToBottom && !_selectionMode) {
      _scrollToBottom(animated: animateScroll);
    }
  }

  void _scrollToBottom({required bool animated}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((_scrollController.offset - target).abs() < 1.0) return;
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      if (!animated || disableAnimations) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _enterSelectionMode({String? initialId}) {
    if (_entries.isEmpty) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    setState(() {
      _selectionMode = true;
      if (initialId != null) {
        _selectedIds.add(initialId);
      }
    });
  }

  void _exitSelectionMode() {
    if (!_selectionMode && _selectedIds.isEmpty) return;
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleMessageSelection(String id) {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      if (!_selectedIds.add(id)) {
        _selectedIds.remove(id);
      }
    });
  }

  void _toggleSelectAllMessages() {
    if (_entries.isEmpty) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final allIds = _entries.map((e) => e.message.id).toList(growable: false);
    final allSelected = allIds.every((id) => _selectedIds.contains(id));
    setState(() {
      if (allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(allIds);
      }
    });
  }

  Future<void> _copySelectedMessages() async {
    if (_selectedIds.isEmpty) return;
    final selected = _entries
        .where((e) => _selectedIds.contains(e.message.id))
        .toList(growable: false);
    if (selected.isEmpty) return;
    final combined = selected.map((e) => e.message.body).join('\n\n');
    await Clipboard.setData(ClipboardData(text: combined));
    if (!mounted) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final count = selected.length;
    _exitSelectionMode();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            count == 1
                ? (isTl ? 'Nakopya ang mensahe.' : 'Copied to clipboard.')
                : (isTl
                    ? 'Nakopya ang $count mensahe.'
                    : 'Copied $count messages.'),
          ),
        ),
      );
  }

  Future<void> _copyOtpCode(String messageId, String otpCode) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: otpCode));
    if (!mounted) return;
    setState(() => _copiedOtpMessageId = messageId);
    final isTl = widget.settings.language == AppLanguage.taglish;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isTl ? 'Nakopya ang OTP: $otpCode' : 'Copied OTP: $otpCode',
          ),
        ),
      );
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sending) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();

    final optimistic = SmsChatMessage(
      id: 'pending_${DateTime.now().microsecondsSinceEpoch}',
      address: widget.address,
      body: text,
      timestamp: DateTime.now(),
      isIncoming: false,
    );

    _replyController.clear();
    setState(() {
      _sending = true;
      _replyLength = 0;
      _entries = [
        ..._entries,
        _ThreadEntry(message: optimistic, analysis: null, isPending: true),
      ];
    });
    _scrollToBottom(animated: true);

    final ok = await widget.androidBridge.sendSms(
      address: widget.address,
      body: text,
    );
    if (!mounted) return;

    if (ok) {
      _recentlySent.add(optimistic);
      setState(() {
        _sending = false;
        _entries = _entries
            .map(
              (entry) => entry.message.id == optimistic.id
                  ? _ThreadEntry(
                      message: entry.message,
                      analysis: entry.analysis,
                      isPending: false,
                    )
                  : entry,
            )
            .toList();
      });
      widget.onThreadMutated?.call();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) {
        await _loadMessages(animateScroll: true, scrollToBottom: true);
      }
    } else {
      setState(() {
        _sending = false;
        _entries =
            _entries.where((e) => e.message.id != optimistic.id).toList();
      });
      if (_replyController.text.isEmpty) {
        _replyController.text = text;
        _replyController.selection = TextSelection.fromPosition(
          TextPosition(offset: text.length),
        );
      }
      final isTl = widget.settings.language == AppLanguage.taglish;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Hindi naipadala ang SMS. I-check ang SMS permissions o signal.'
                  : 'Could not send SMS. Make sure SMS permissions are granted.',
            ),
          ),
        );
    }
  }

  Future<void> _deleteConversation() async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang usapang ito?' : 'Delete conversation?',
      message: isTl
          ? 'Mabubura ang lahat ng SMS mula kay $_displayName.'
          : 'All SMS messages with $_displayName will be permanently deleted.',
      confirmLabel: isTl ? 'Burahin' : 'Delete',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final ok = await widget.androidBridge.deleteSmsThread(
      widget.address,
      threadId: widget.threadId,
    );
    if (!mounted) return;
    if (ok) {
      widget.onThreadMutated?.call();
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Gawing Default SMS App muna ang Guardia para makabura.'
                  : 'Set Guardia as Default SMS App to delete conversations.',
            ),
          ),
        );
    }
  }

  Future<void> _deleteSingleMessage(_ThreadEntry entry) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang mensaheng ito?' : 'Delete message?',
      message: isTl
          ? 'Tuluyang mabubura ang SMS na ito sa phone mo.'
          : 'This SMS message will be permanently deleted from your device.',
      confirmLabel: isTl ? 'Burahin' : 'Delete',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final id = entry.message.id;
    final isLocalOnly = id.startsWith('pending_');
    final deleted = isLocalOnly
        ? true
        : await widget.androidBridge.deleteSmsMessage(id);
    if (!mounted) return;

    if (deleted) {
      _recentlySent.removeWhere((m) => m.id == id);
      final remaining = _entries
          .where((e) => e.message.id != id)
          .map((e) => e.message)
          .toList();
      final pendingIds = _entries
          .where((e) => e.isPending && e.message.id != id)
          .map((e) => e.message.id)
          .toSet();
      setState(() {
        _entries = _buildEntries(remaining, pendingIds: pendingIds);
      });
      widget.onThreadMutated?.call();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(isTl ? 'Nabura ang mensahe.' : 'Message deleted.'),
          ),
        );
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Gawing Default SMS App muna ang Guardia para makabura.'
                  : 'Set Guardia as Default SMS App to delete messages.',
            ),
          ),
        );
    }
  }

  Future<void> _deleteSelectedMessages() async {
    if (_busyDeleting || _selectedIds.isEmpty) return;
    final selected = _entries
        .where((e) => _selectedIds.contains(e.message.id))
        .toList(growable: false);
    if (selected.isEmpty) return;

    final isTl = widget.settings.language == AppLanguage.taglish;
    final count = selected.length;
    final confirmed = await showConfirmModal(
      context: context,
      title: count == 1
          ? (isTl ? 'Burahin ang mensaheng ito?' : 'Delete message?')
          : (isTl ? 'Burahin ang $count mensahe?' : 'Delete $count messages?'),
      message: count == 1
          ? (isTl
              ? 'Tuluyang mabubura ang SMS na ito sa phone mo.'
              : 'This SMS message will be permanently deleted from your device.')
          : (isTl
              ? 'Tuluyang mabubura ang $count napiling SMS sa phone mo.'
              : '$count selected SMS messages will be permanently deleted from your device.'),
      confirmLabel: count == 1
          ? (isTl ? 'Burahin' : 'Delete')
          : (isTl ? 'Burahin ($count)' : 'Delete ($count)'),
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    setState(() => _busyDeleting = true);
    try {
      final realIds = selected
          .map((e) => e.message.id)
          .where((id) => !id.startsWith('pending_'))
          .toList(growable: false);

      bool deletedOk = true;
      if (realIds.length == 1) {
        deletedOk = await widget.androidBridge.deleteSmsMessage(realIds.first);
      } else if (realIds.length > 1) {
        final deletedCount =
            await widget.androidBridge.deleteSmsMessages(realIds);
        deletedOk = deletedCount > 0;
      }

      if (!mounted) return;
      if (!deletedOk) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isTl
                    ? 'Gawing Default SMS App muna ang Guardia para makabura.'
                    : 'Set Guardia as Default SMS App to delete messages.',
              ),
            ),
          );
        return;
      }

      final removeSet = selected.map((e) => e.message.id).toSet();
      _recentlySent.removeWhere((m) => removeSet.contains(m.id));
      final remaining = _entries
          .where((e) => !removeSet.contains(e.message.id))
          .map((e) => e.message)
          .toList();
      final pendingIds = _entries
          .where((e) => e.isPending && !removeSet.contains(e.message.id))
          .map((e) => e.message.id)
          .toSet();

      setState(() {
        _entries = _buildEntries(remaining, pendingIds: pendingIds);
        _selectionMode = false;
        _selectedIds.clear();
      });
      widget.onThreadMutated?.call();

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              count == 1
                  ? (isTl ? 'Nabura ang mensahe.' : 'Message deleted.')
                  : (isTl
                      ? 'Nabura ang $count mensahe.'
                      : 'Deleted $count messages.'),
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _busyDeleting = false);
      }
    }
  }

  Future<void> _showMessageActions(_ThreadEntry entry) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;

    final action = await showModalBottomSheet<_MessageAction>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final sheetPalette = sheetCtx.palette;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: sheetPalette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    entry.message.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      color: sheetPalette.muted,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: sheetPalette.line),
                const SizedBox(height: 6),
                _SheetActionRow(
                  iconName: 'list-checks',
                  label: isTl ? 'Pumili ng mga mensahe' : 'Select messages',
                  color: sheetPalette.ink,
                  onTap: () =>
                      Navigator.of(sheetCtx).pop(_MessageAction.select),
                ),
                _SheetActionRow(
                  iconName: 'clipboard-copy',
                  label: isTl ? 'Kopyahin ang text' : 'Copy text',
                  color: sheetPalette.ink,
                  onTap: () => Navigator.of(sheetCtx).pop(_MessageAction.copy),
                ),
                _SheetActionRow(
                  iconName: 'shield-check',
                  label: isTl ? 'I-scan sa Guardia' : 'Scan with Guardia',
                  color: sheetPalette.brand,
                  onTap: () => Navigator.of(sheetCtx).pop(_MessageAction.scan),
                ),
                _SheetActionRow(
                  iconName: 'trash',
                  label: isTl ? 'Burahin ang mensahe' : 'Delete message',
                  color: sheetPalette.riskHigh,
                  onTap: () =>
                      Navigator.of(sheetCtx).pop(_MessageAction.delete),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    switch (action) {
      case _MessageAction.select:
        _enterSelectionMode(initialId: entry.message.id);
      case _MessageAction.copy:
        await Clipboard.setData(ClipboardData(text: entry.message.body));
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isTl ? 'Nakopya ang mensahe.' : 'Copied to clipboard.',
              ),
            ),
          );
      case _MessageAction.scan:
        final analysis = entry.analysis ??
            widget.analyzer.analyze(
              entry.message.body,
              source: 'sms',
              now: entry.message.timestamp,
            );
        widget.onInspectAnalysis(analysis);
      case _MessageAction.delete:
        await _deleteSingleMessage(entry);
    }
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    _replyController.removeListener(_onReplyChanged);
    _replyFocus.removeListener(_onComposerFocusChanged);
    _replyController.dispose();
    _replyFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final hasFlagged = _highestRisk != RiskLevel.low;
    final headerRiskPalette =
        hasFlagged ? RiskPalette.of(_highestRisk, palette) : null;
    final latestFlagged = hasFlagged ? _latestFlaggedEntry : null;

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionMode) {
          _exitSelectionMode();
        }
      },
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: SafeArea(
          child: Column(
            children: [
              if (_selectionMode)
                _buildSelectionHeader(palette: palette, isTaglish: isTl)
              else
                _buildHeader(
                  palette: palette,
                  isTaglish: isTl,
                  headerRiskPalette: headerRiskPalette,
                ),
              if (!_selectionMode &&
                  !_loading &&
                  hasFlagged &&
                  latestFlagged?.analysis != null)
                _buildScamAdvisoryBanner(
                  palette: palette,
                  isTaglish: isTl,
                  riskPalette: headerRiskPalette!,
                  latestAnalysis: latestFlagged!.analysis!,
                ),
              Expanded(
                child: _loading
                    ? Center(
                        child: CircularProgressIndicator(color: palette.brand),
                      )
                    : _entries.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(24),
                              child: GuardiaEmptyState(
                                iconName: 'message-square',
                                tone: GuardiaTone.brand,
                                title: isTl
                                    ? 'Wala pang mensahe dito.'
                                    : 'No messages yet.',
                                description: isTl
                                    ? 'Magpadala ng SMS sa ibaba para simulan ang usapan.'
                                    : 'Send a text below to start this conversation.',
                                compact: true,
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            scrollCacheExtent:
                                const ScrollCacheExtent.pixels(600),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                            itemCount: _entries.length,
                            itemBuilder: (context, index) {
                              final entry = _entries[index];
                              final prev =
                                  index > 0 ? _entries[index - 1] : null;
                              final showDateDivider = prev == null ||
                                  !_isSameCalendarDay(
                                    prev.message.timestamp,
                                    entry.message.timestamp,
                                  );
                              final next = index + 1 < _entries.length
                                  ? _entries[index + 1]
                                  : null;
                              final isGroupedWithNext = next != null &&
                                  next.message.isIncoming ==
                                      entry.message.isIncoming &&
                                  _isSameCalendarDay(
                                    entry.message.timestamp,
                                    next.message.timestamp,
                                  ) &&
                                  next.message.timestamp
                                          .difference(entry.message.timestamp)
                                          .inMinutes
                                          .abs() <=
                                      2 &&
                                  entry.safeOtpCode == null &&
                                  (entry.analysis == null ||
                                      entry.analysis!.riskLevel ==
                                          RiskLevel.low);
                              final isSelected =
                                  _selectedIds.contains(entry.message.id);

                              return Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 640),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (showDateDivider)
                                        _DateSectionPill(
                                          label: _formatDateSection(
                                            entry.message.timestamp,
                                            isTaglish: isTl,
                                          ),
                                        ),
                                      _SmsBubble(
                                        entry: entry,
                                        isTaglish: isTl,
                                        hapticsEnabled:
                                            widget.settings.hapticsEnabled,
                                        selectionMode: _selectionMode,
                                        selected: isSelected,
                                        otpCopied: _copiedOtpMessageId ==
                                            entry.message.id,
                                        showMeta: !isGroupedWithNext ||
                                            entry.isPending,
                                        bottomSpacing:
                                            isGroupedWithNext ? 4 : 10,
                                        onTapInSelection: () =>
                                            _toggleMessageSelection(
                                          entry.message.id,
                                        ),
                                        onCopyOtp: entry.safeOtpCode == null
                                            ? null
                                            : () => _copyOtpCode(
                                                  entry.message.id,
                                                  entry.safeOtpCode!,
                                                ),
                                        onInspect: (_selectionMode ||
                                                entry.analysis == null)
                                            ? null
                                            : () => widget.onInspectAnalysis(
                                                  entry.analysis!,
                                                ),
                                        onLongPress: () {
                                          if (_selectionMode) {
                                            _toggleMessageSelection(
                                              entry.message.id,
                                            );
                                          } else {
                                            _showMessageActions(entry);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              if (_selectionMode)
                _buildSelectionBottomBar(palette: palette, isTaglish: isTl)
              else ...[
                if (hasFlagged && !_hasDraft && !_loading)
                  _buildQuickSafeVerifyBar(
                    palette: palette,
                    isTaglish: isTl,
                  ),
                _buildComposer(palette: palette, isTaglish: isTl),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScamAdvisoryBanner({
    required AppPalette palette,
    required bool isTaglish,
    required RiskPalette riskPalette,
    required AnalysisResult latestAnalysis,
  }) {
    final isHigh = _highestRisk == RiskLevel.high;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final haptics = widget.settings.hapticsEnabled;
    final isLargeText = MediaQuery.textScalerOf(context).scale(14.0) >= 20.0;

    final inspectButton = SpringButton(
      onPressed: () => widget.onInspectAnalysis(latestAnalysis),
      borderRadius: AppRadius.borderPill,
      haptic: haptics,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: riskPalette.border,
            width: palette.cardBorderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(
              'eye',
              size: 12.5,
              color: riskPalette.accent,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                isTaglish ? 'Suriin' : 'Inspect latest',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label.copyWith(
                  fontSize: 11.5,
                  color: riskPalette.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final toggleButton = SpringButton(
      onPressed: () => setState(
        () => _advisoryExpanded = !_advisoryExpanded,
      ),
      borderRadius: AppRadius.borderPill,
      haptic: haptics,
      semanticLabel: _advisoryExpanded
          ? (isTaglish ? 'Itago ang payo' : 'Hide safety tips')
          : (isTaglish ? 'Ipakita ang payo' : 'Show safety tips'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: PixelIcon(
          'info',
          size: 15,
          color: riskPalette.accent,
        ),
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: riskPalette.tint,
        border: Border(
          bottom: BorderSide(
            color: riskPalette.border,
            width: palette.cardBorderWidth,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 5, 10, 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isLargeText)
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PixelIcon(
                            riskPalette.iconName,
                            size: 15,
                            color: riskPalette.accent,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isHigh
                                  ? (isTaglish
                                      ? 'May senyales ng scam'
                                      : 'High-risk scam signs')
                                  : (isTaglish
                                      ? 'May kahina-hinala'
                                      : 'Caution advised'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: riskPalette.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      inspectButton,
                      toggleButton,
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      PixelIcon(
                        riskPalette.iconName,
                        size: 15,
                        color: riskPalette.accent,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          isHigh
                              ? (isTaglish
                                  ? 'May senyales ng scam sa usapang ito'
                                  : 'High-risk scam signs in this thread')
                              : (isTaglish
                                  ? 'May kahina-hinalang mensahe dito'
                                  : 'Caution advised in this thread'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: riskPalette.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      inspectButton,
                      const SizedBox(width: 2),
                      toggleButton,
                    ],
                  ),
                AnimatedCrossFade(
                  duration: disableAnimations
                      ? Duration.zero
                      : AppDurations.selection,
                  crossFadeState: _advisoryExpanded
                      ? CrossFadeState.showFirst
                      : CrossFadeState.showSecond,
                  firstChild: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      isHigh
                          ? (isTaglish
                              ? 'Huwag mag-click ng link, huwag magbigay ng OTP, at huwag magpadala ng pera nang walang beripikasyon.'
                              : 'Avoid clicking links, sharing OTP codes, or sending money without verifying via an official channel.')
                          : (isTaglish
                              ? 'I-verify muna sa opisyal na app o tawag bago sumagot.'
                              : 'Double-check via the official app or a voice call before acting.'),
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        height: 1.35,
                        color: palette.inkSoft,
                      ),
                    ),
                  ),
                  secondChild: const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickSafeVerifyBar({
    required AppPalette palette,
    required bool isTaglish,
  }) {
    final haptics = widget.settings.hapticsEnabled;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 4),
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (var i = 0; i < _kSafeVerifyReplies.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  SpringButton(
                    onPressed: () => _prefillSafeReply(
                      isTaglish
                          ? _kSafeVerifyReplies[i].draftTl
                          : _kSafeVerifyReplies[i].draftEn,
                    ),
                    borderRadius: AppRadius.borderPill,
                    haptic: haptics,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: AppRadius.borderPill,
                        border: Border.all(
                          color: palette.lineStrong,
                          width: palette.cardBorderWidth,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PixelIcon(
                            _kSafeVerifyReplies[i].iconName,
                            size: 12.5,
                            color: palette.brand,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isTaglish
                                ? _kSafeVerifyReplies[i].chipLabelTl
                                : _kSafeVerifyReplies[i].chipLabelEn,
                            style: AppTypography.label.copyWith(
                              fontSize: 12,
                              color: palette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionHeader({
    required AppPalette palette,
    required bool isTaglish,
  }) {
    final count = _selectedIds.length;
    final allSelected = _entries.isNotEmpty &&
        _entries.every((e) => _selectedIds.contains(e.message.id));
    final haptics = widget.settings.hapticsEnabled;
    final brandTextInk =
        palette.isDark ? palette.brandLight : palette.brandDark;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpringButton(
                      onPressed: _exitSelectionMode,
                      borderRadius: AppRadius.borderPill,
                      semanticLabel:
                          isTaglish ? 'Isara ang pagpili' : 'Exit selection',
                      haptic: haptics,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: palette.tint,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: PixelIcon(
                          'x-circle',
                          size: 18,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        count == 0
                            ? (isTaglish
                                ? 'Pumili ng mensahe'
                                : 'Select messages')
                            : (isTaglish ? '$count napili' : '$count selected'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(
                          fontSize: 16,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                SpringButton(
                  onPressed: _entries.isEmpty ? null : _toggleSelectAllMessages,
                  enabled: _entries.isNotEmpty,
                  borderRadius: AppRadius.borderPill,
                  haptic: haptics,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: allSelected ? palette.brandTint : palette.tint,
                      borderRadius: AppRadius.borderPill,
                      border: Border.all(
                        color: allSelected ? palette.brandBorder : palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PixelIcon(
                          allSelected ? 'check-circle' : 'list-checks',
                          size: 14,
                          color: allSelected ? brandTextInk : palette.inkSoft,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            allSelected
                                ? (isTaglish ? 'Alisin lahat' : 'Deselect all')
                                : (isTaglish ? 'Piliin lahat' : 'Select all'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.label.copyWith(
                              fontSize: 12.5,
                              color: allSelected ? brandTextInk : palette.ink,
                            ),
                          ),
                        ),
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

  Widget _buildSelectionBottomBar({
    required AppPalette palette,
    required bool isTaglish,
  }) {
    final count = _selectedIds.length;
    final hasSelection = count > 0;
    final haptics = widget.settings.hapticsEnabled;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 8,
            children: [
              SpringButton(
                onPressed: hasSelection ? _copySelectedMessages : null,
                enabled: hasSelection,
                borderRadius: AppRadius.borderPill,
                haptic: haptics,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: hasSelection ? palette.tint : palette.disabledFill,
                    borderRadius: AppRadius.borderPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelIcon(
                        'clipboard-copy',
                        size: 15,
                        color: hasSelection
                            ? palette.ink
                            : palette.disabledInk,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          hasSelection
                              ? (isTaglish
                                  ? 'Kopyahin ($count)'
                                  : 'Copy ($count)')
                              : (isTaglish ? 'Kopyahin' : 'Copy'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label.copyWith(
                            fontSize: 13.5,
                            color: hasSelection
                                ? palette.ink
                                : palette.disabledInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SpringButton(
                onPressed: (hasSelection && !_busyDeleting)
                    ? _deleteSelectedMessages
                    : null,
                enabled: hasSelection && !_busyDeleting,
                borderRadius: AppRadius.borderPill,
                haptic: haptics,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: hasSelection
                        ? palette.riskHighTint
                        : palette.disabledFill,
                    borderRadius: AppRadius.borderPill,
                    border: hasSelection
                        ? Border.all(
                            color: palette.riskHighBorder,
                            width: palette.cardBorderWidth,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelIcon(
                        'trash',
                        size: 15,
                        color: hasSelection
                            ? palette.riskHigh
                            : palette.disabledInk,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          hasSelection
                              ? (isTaglish
                                  ? 'Burahin ($count)'
                                  : 'Delete ($count)')
                              : (isTaglish ? 'Burahin' : 'Delete'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label.copyWith(
                            fontSize: 13.5,
                            color: hasSelection
                                ? palette.riskHigh
                                : palette.disabledInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader({
    required AppPalette palette,
    required bool isTaglish,
    required RiskPalette? headerRiskPalette,
  }) {
    final hasContactName = _trimmedContactName != null;
    final GuardiaTone trustTone;
    final String trustLabel;
    switch (_highestRisk) {
      case RiskLevel.high:
        trustTone = GuardiaTone.danger;
        trustLabel = isTaglish ? 'Mataas Risk' : 'High Risk';
      case RiskLevel.medium:
        trustTone = GuardiaTone.warning;
        trustLabel = isTaglish ? 'Mag-ingat' : 'Caution';
      case RiskLevel.low:
        trustTone = GuardiaTone.brand;
        trustLabel = isTaglish ? 'Protektado' : 'Protected';
    }

    final isLargeText = MediaQuery.textScalerOf(context).scale(14.0) >= 20.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SpringButton(
                onPressed: () => Navigator.of(context).maybePop(),
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTaglish ? 'Bumalik' : 'Back',
                haptic: widget.settings.hapticsEnabled,
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: PixelIcon(
                      'arrow-right',
                      size: 20,
                      flipX: true,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _ThreadAvatar(
                label: _displayName,
                riskLevel: _highestRisk,
                riskPalette: headerRiskPalette,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLargeText) ...[
                      Text(
                        _displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(
                          fontSize: 16,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (hasContactName)
                            Text(
                              widget.address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.meta.copyWith(
                                fontSize: 12,
                                color: palette.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ProtectionStatusPill(
                            label: trustLabel,
                            tone: trustTone,
                            showDot: true,
                            compact: true,
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title.copyWith(
                                fontSize: 15.5,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ProtectionStatusPill(
                            label: trustLabel,
                            tone: trustTone,
                            showDot: true,
                            compact: true,
                          ),
                        ],
                      ),
                      if (hasContactName) ...[
                        const SizedBox(height: 1),
                        Text(
                          widget.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta.copyWith(
                            fontSize: 12,
                            color: palette.muted,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              if (_entries.isNotEmpty) ...[
                const SizedBox(width: 6),
                SpringButton(
                  onPressed: () => _enterSelectionMode(),
                  borderRadius: AppRadius.borderPill,
                  semanticLabel: isTaglish
                      ? 'Pumili ng mga mensahe'
                      : 'Select messages',
                  haptic: widget.settings.hapticsEnabled,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: palette.tint,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: PixelIcon(
                      'list-checks',
                      size: 16,
                      color: palette.ink,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              SpringButton(
                onPressed: () =>
                    widget.androidBridge.openDialer(widget.address),
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTaglish ? 'Tawagan' : 'Call',
                haptic: widget.settings.hapticsEnabled,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.tint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'phone-call',
                    size: 16,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SpringButton(
                onPressed: _deleteConversation,
                borderRadius: AppRadius.borderPill,
                semanticLabel:
                    isTaglish ? 'Burahin ang usapan' : 'Delete conversation',
                haptic: widget.settings.hapticsEnabled,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.tint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'trash',
                    size: 16,
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer({
    required AppPalette palette,
    required bool isTaglish,
  }) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final canSend = _hasDraft && !_sending;
    final showCounter = _replyLength > 100;
    final isMultipart = _replyLength > 160;
    final sendIconColor =
        (canSend || _sending) ? palette.onBrand : palette.disabledInk;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 7),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showCounter)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, right: 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isMultipart
                            ? palette.riskMediumTint
                            : palette.tint,
                        borderRadius: AppRadius.borderPill,
                        border: isMultipart
                            ? Border.all(color: palette.riskMediumBorder)
                            : null,
                      ),
                      child: Text(
                        _formatSmsCounter(_replyLength),
                        style: AppTypography.monoSmall.copyWith(
                          color: isMultipart
                              ? palette.riskMedium
                              : palette.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: AnimatedContainer(
                      duration: disableAnimations
                          ? Duration.zero
                          : AppDurations.selection,
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: palette.canvas,
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(
                          color: _composerFocused
                              ? palette.brand
                              : palette.line,
                          width: _composerFocused
                              ? 1.8
                              : palette.cardBorderWidth,
                        ),
                      ),
                      child: TextField(
                        controller: _replyController,
                        focusNode: _replyFocus,
                        minLines: 1,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: AppTypography.body.copyWith(
                          fontSize: 16,
                          color: palette.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: isTaglish ? 'Mensahe' : 'Text message',
                          hintStyle: AppTypography.bodyMuted.copyWith(
                            fontSize: 15,
                            color: palette.muted,
                          ),
                          filled: false,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringButton(
                    onPressed: canSend ? _sendReply : null,
                    enabled: canSend,
                    borderRadius: AppRadius.borderPill,
                    semanticLabel:
                        isTaglish ? 'Ipadala ang SMS' : 'Send SMS',
                    haptic: widget.settings.hapticsEnabled,
                    child: AnimatedContainer(
                      duration: disableAnimations
                          ? Duration.zero
                          : AppDurations.selection,
                      curve: Curves.easeOutCubic,
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (canSend || _sending)
                            ? palette.brand
                            : palette.disabledFill,
                        shape: BoxShape.circle,
                        boxShadow: canSend ? palette.cardShadows : const [],
                      ),
                      alignment: Alignment.center,
                      child: _sending
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: sendIconColor,
                              ),
                            )
                          : PixelIcon(
                              'arrow-right',
                              size: 20,
                              color: sendIconColor,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _formatDateSection(DateTime dt, {required bool isTaglish}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(date).inDays;

    if (diffDays == 0) return isTaglish ? 'Ngayon' : 'Today';
    if (diffDays == 1) return isTaglish ? 'Kahapon' : 'Yesterday';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[dt.month - 1];
    if (dt.year == now.year) return '$month ${dt.day}';
    return '$month ${dt.day}, ${dt.year}';
  }

  static String _formatSmsCounter(int length) {
    if (length <= 160) return '$length/160 · 1 SMS';
    final segments = (length / 153).ceil();
    return '$length · $segments SMS';
  }
}

enum _MessageAction { select, copy, scan, delete }

class _ThreadAvatar extends StatelessWidget {
  const _ThreadAvatar({
    required this.label,
    required this.riskLevel,
    required this.riskPalette,
  });

  final String label;
  final RiskLevel riskLevel;
  final RiskPalette? riskPalette;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (riskPalette != null) {
      return TintedIconBadge(
        iconName: riskPalette!.iconName,
        size: 40,
        iconSize: 19,
        tone: riskLevel == RiskLevel.high
            ? GuardiaTone.danger
            : GuardiaTone.warning,
        borderColor: riskPalette!.border,
        circular: true,
      );
    }

    final tone = _avatarToneFor(label, palette);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: tone.fill,
        shape: BoxShape.circle,
        border: palette.showDefaultCardBorder
            ? Border.all(color: palette.line, width: 1)
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        _initialsFor(label),
        style: AppTypography.label.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: tone.ink,
        ),
      ),
    );
  }

  static String _initialsFor(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '#';
    final words = trimmed
        .split(RegExp(r'\s+'))
        .where((w) => RegExp(r'[a-zA-Z]').hasMatch(w))
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    final letters = trimmed.replaceAll(RegExp(r'[^a-zA-Z]'), '');
    if (letters.length >= 2) return letters.substring(0, 2).toUpperCase();
    if (letters.length == 1) return letters.toUpperCase();
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 2) return digits.substring(digits.length - 2);
    return trimmed[0].toUpperCase();
  }

  static ({Color fill, Color ink}) _avatarToneFor(
    String seed,
    AppPalette palette,
  ) {
    if (palette.id == AppThemeId.araw) {
      return (fill: palette.brandTint, ink: palette.brandDark);
    }

    const lightTones = [
      (fill: Color(0xFFE4F2EE), ink: Color(0xFF0A5C4B)),
      (fill: Color(0xFFE8ECF7), ink: Color(0xFF2E447A)),
      (fill: Color(0xFFF8EAE4), ink: Color(0xFF8E3B20)),
      (fill: Color(0xFFF3EFE0), ink: Color(0xFF6B5314)),
      (fill: Color(0xFFEDE8F5), ink: Color(0xFF52397A)),
    ];
    const darkTones = [
      (fill: Color(0xFF17352D), ink: Color(0xFF7BEBD0)),
      (fill: Color(0xFF1D283E), ink: Color(0xFF9BB8F3)),
      (fill: Color(0xFF3A221A), ink: Color(0xFFF3A78E)),
      (fill: Color(0xFF352C17), ink: Color(0xFFEBD08A)),
      (fill: Color(0xFF2A203A), ink: Color(0xFFCBB2F2)),
    ];

    final hash = seed.codeUnits
        .fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    final list = palette.isDark ? darkTones : lightTones;
    return list[hash % list.length];
  }
}

class _DateSectionPill extends StatelessWidget {
  const _DateSectionPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 7),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: AppRadius.borderPill,
            border: palette.showDefaultCardBorder
                ? Border.all(color: palette.line)
                : null,
          ),
          child: Text(
            label,
            style: AppTypography.meta.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _SmsBubble extends StatelessWidget {
  const _SmsBubble({
    required this.entry,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.selectionMode,
    required this.selected,
    required this.otpCopied,
    required this.showMeta,
    required this.bottomSpacing,
    required this.onTapInSelection,
    required this.onLongPress,
    this.onInspect,
    this.onCopyOtp,
  });

  final _ThreadEntry entry;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool selectionMode;
  final bool selected;
  final bool otpCopied;
  final bool showMeta;
  final double bottomSpacing;
  final VoidCallback onTapInSelection;
  final VoidCallback onLongPress;
  final VoidCallback? onInspect;
  final VoidCallback? onCopyOtp;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final message = entry.message;
    final analysis = entry.analysis;
    final isIncoming = message.isIncoming;
    final flagged =
        isIncoming && analysis != null && analysis.riskLevel != RiskLevel.low;
    final riskPalette =
        flagged ? RiskPalette.of(analysis.riskLevel, palette) : null;
    final checkInk = palette.onBrand;
    final brandTextInk =
        palette.isDark ? palette.brandLight : palette.brandDark;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxBubbleWidth = (screenWidth * (selectionMode ? 0.72 : 0.82))
        .clamp(160.0, 440.0);
    final bubbleRadius = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(isIncoming ? 6 : 20),
      bottomRight: Radius.circular(isIncoming ? 20 : 6),
    );

    final outgoingInk = palette.onBrand;
    final timeText = _formatTime(message.timestamp);
    final metaLabel = isIncoming
        ? timeText
        : '$timeText · ${entry.isPending ? (isTaglish ? 'Ipinapadala...' : 'Sending...') : 'SMS'}';

    final topFlags =
        flagged ? analysis.flags.take(2).toList(growable: false) : const [];

    final bubbleBody = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxBubbleWidth),
      child: Column(
        crossAxisAlignment:
            isIncoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          if (!isIncoming)
            Container(
              decoration: BoxDecoration(
                color: palette.brand,
                borderRadius: bubbleRadius,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: selectionMode ? onTapInSelection : null,
                  onLongPress: onLongPress,
                  borderRadius: bubbleRadius,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Text(
                      message.body,
                      style: AppTypography.body.copyWith(
                        fontSize: 15,
                        height: 1.42,
                        color: outgoingInk,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (!flagged) ...[
            Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: bubbleRadius,
                border: palette.showDefaultCardBorder
                    ? Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      )
                    : null,
                boxShadow: palette.cardShadows,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: selectionMode ? onTapInSelection : null,
                  onLongPress: onLongPress,
                  borderRadius: bubbleRadius,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Text(
                      message.body,
                      style: AppTypography.body.copyWith(
                        fontSize: 15,
                        height: 1.42,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!selectionMode &&
                entry.safeOtpCode != null &&
                onCopyOtp != null) ...[
              const SizedBox(height: 7),
              SpringButton(
                onPressed: onCopyOtp,
                borderRadius: AppRadius.borderPill,
                haptic: hapticsEnabled,
                semanticLabel: isTaglish
                    ? 'Kopyahin OTP ${entry.safeOtpCode}'
                    : 'Copy OTP ${entry.safeOtpCode}',
                child: AnimatedContainer(
                  duration: disableAnimations
                      ? Duration.zero
                      : AppDurations.selection,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: otpCopied ? palette.brand : palette.brandTint,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(
                      color: otpCopied ? palette.brand : palette.brandBorder,
                      width: palette.cardBorderWidth,
                    ),
                    boxShadow: palette.cardShadows,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelIcon(
                        otpCopied ? 'check-circle' : 'smartphone-otp',
                        size: 14.5,
                        color: otpCopied ? palette.onBrand : brandTextInk,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          otpCopied
                              ? (isTaglish
                                  ? 'Nakopya ✓ · ${entry.safeOtpCode}'
                                  : 'Copied ✓ · ${entry.safeOtpCode}')
                              : (isTaglish
                                  ? 'Kopyahin OTP · ${entry.safeOtpCode}'
                                  : 'Copy OTP · ${entry.safeOtpCode}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.monoSmall.copyWith(
                            fontSize: 12,
                            color: otpCopied ? palette.onBrand : brandTextInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ] else ...[
            // Flagged incoming message bubble
            Container(
              decoration: BoxDecoration(
                color: riskPalette!.tint,
                borderRadius: bubbleRadius,
                border: Border.all(
                  color: riskPalette.border,
                  width: palette.showDefaultCardBorder ? 1.25 : 0.85,
                ),
                boxShadow: palette.cardShadows,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: selectionMode ? onTapInSelection : null,
                  onLongPress: onLongPress,
                  borderRadius: bubbleRadius,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    child: Text(
                      message.body,
                      style: AppTypography.body.copyWith(
                        fontSize: 14.5,
                        height: 1.38,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Attached Inline Threat Micro-Card
            const SizedBox(height: 4),
            Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.borderMd,
                border: Border.all(
                  color: riskPalette.border,
                  width: palette.showDefaultCardBorder ? 1.2 : 0.85,
                ),
                boxShadow: palette.cardShadows,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 10, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: riskPalette.accent,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              riskPalette.iconName,
                              size: 12,
                              color: riskPalette.accent.computeLuminance() >
                                      0.30
                                  ? palette.canvas
                                  : Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '${analysis.riskLevel == RiskLevel.high ? (isTaglish ? 'MATAAS ANG SCAM RISK' : 'HIGH SCAM RISK') : (isTaglish ? 'KAHINA-HINALA' : 'SUSPICIOUS')} · ${analysis.score}/100',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.monoSmall.copyWith(
                                  fontSize: 10.5,
                                  color: riskPalette.accent.computeLuminance() >
                                          0.30
                                      ? palette.canvas
                                      : Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (topFlags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(11, 2, 11, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < topFlags.length; i++) ...[
                            if (i > 0) const SizedBox(height: 2.5),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 5),
                                  child: Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: riskPalette.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    topFlags[i].title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.meta.copyWith(
                                      fontSize: 11.5,
                                      height: 1.25,
                                      color: palette.inkSoft,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  if (onInspect != null)
                    Material(
                      color: riskPalette.tint.withValues(
                        alpha: palette.isDark ? 0.45 : 0.55,
                      ),
                      child: InkWell(
                        onTap: onInspect,
                        onLongPress: onLongPress,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6.5,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: riskPalette.border,
                                width: 0.75,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              PixelIcon(
                                'shield-alert',
                                size: 13.5,
                                color: riskPalette.accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  isTaglish
                                      ? 'Suriin ang Red Flags at Link X-Ray →'
                                      : 'Inspect Red Flags & Link X-Ray →',
                                  style: AppTypography.label.copyWith(
                                    fontSize: 12.5,
                                    color: riskPalette.accent,
                                  ),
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
          ],
          if (showMeta) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                metaLabel,
                style: AppTypography.meta.copyWith(
                  fontSize: 11,
                  color: palette.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!selectionMode) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottomSpacing),
        child: Align(
          alignment: isIncoming ? Alignment.centerLeft : Alignment.centerRight,
          child: bubbleBody,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Material(
        color: selected
            ? palette.brandTint.withValues(alpha: palette.isDark ? 0.35 : 0.55)
            : Colors.transparent,
        borderRadius: AppRadius.borderMd,
        child: InkWell(
          onTap: onTapInSelection,
          borderRadius: AppRadius.borderMd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selected ? palette.brand : palette.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? palette.brand : palette.lineStrong,
                      width: 1.6,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: selected
                      ? PixelIcon('check', size: 13, color: checkInk)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: isIncoming
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    child: bubbleBody,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ampm';
  }
}

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.iconName,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.borderMd,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.borderMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              children: [
                PixelIcon(iconName, size: 19, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.label.copyWith(
                      fontSize: 15,
                      color: color,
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
