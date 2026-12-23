// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';

/// Full-screen Google Messages / iMessage style SMS composer.
/// Loads device contacts offline via [AndroidBridge.loadContacts], supports
/// typing arbitrary phone numbers with 1-tap quick-select, locks the chosen
/// recipient into a removable pill chip, and returns
/// `({String address, String? contactName})` after sending via [AndroidBridge.sendSms].
class NewMessageScreen extends StatefulWidget {
  const NewMessageScreen({
    super.key,
    required this.settings,
    required this.androidBridge,
    this.initialRecipient,
  });

  final AppSettings settings;
  final AndroidBridge androidBridge;
  final String? initialRecipient;

  @override
  State<NewMessageScreen> createState() => _NewMessageScreenState();
}

class _NewMessageScreenState extends State<NewMessageScreen> {
  final TextEditingController _recipientController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _recipientFocus = FocusNode();
  final FocusNode _messageFocus = FocusNode();

  List<SmsContact> _contacts = const [];
  bool _loadingContacts = true;
  bool _sending = false;
  bool _numericKeyboard = false;

  String? _selectedAddress;
  String? _selectedContactName;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialRecipient?.trim();
    if (initial != null && initial.isNotEmpty) {
      _selectedAddress = initial;
    }
    _recipientController.addListener(_onInputChanged);
    _messageController.addListener(_onInputChanged);
    _loadContacts();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_selectedAddress != null) {
        _messageFocus.requestFocus();
      } else {
        _recipientFocus.requestFocus();
      }
    });
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadContacts() async {
    final loaded = await widget.androidBridge.loadContacts();
    if (!mounted) return;

    String? matchedName = _selectedContactName;
    if (_selectedAddress != null && matchedName == null) {
      final targetDigits = _digitsOnly(_selectedAddress!);
      for (final contact in loaded) {
        if (contact.phoneNumber.trim() == _selectedAddress ||
            (targetDigits.length >= 7 &&
                _digitsOnly(contact.phoneNumber).endsWith(
                  targetDigits.substring(targetDigits.length - 7),
                ))) {
          if (contact.name.isNotEmpty) {
            matchedName = contact.name;
            break;
          }
        }
      }
    }

    setState(() {
      _contacts = loaded;
      _loadingContacts = false;
      _selectedContactName = matchedName;
    });
  }

  @override
  void dispose() {
    _recipientController.removeListener(_onInputChanged);
    _messageController.removeListener(_onInputChanged);
    _recipientController.dispose();
    _messageController.dispose();
    _recipientFocus.dispose();
    _messageFocus.dispose();
    super.dispose();
  }

  void _selectRecipient({
    required String address,
    String? contactName,
  }) {
    final cleaned = address.trim();
    if (cleaned.isEmpty) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      _selectedAddress = cleaned;
      _selectedContactName =
          (contactName != null && contactName.trim().isNotEmpty)
              ? contactName.trim()
              : null;
      _recipientController.clear();
    });
    _messageFocus.requestFocus();
  }

  void _clearRecipient() {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      _selectedAddress = null;
      _selectedContactName = null;
    });
    _recipientFocus.requestFocus();
  }

  void _toggleKeyboardMode() {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() => _numericKeyboard = !_numericKeyboard);
    _recipientFocus.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recipientFocus.requestFocus();
    });
  }

  String? get _effectiveRecipient {
    if (_selectedAddress != null && _selectedAddress!.trim().isNotEmpty) {
      return _selectedAddress!.trim();
    }
    final raw = _recipientController.text.trim();
    if (raw.isEmpty) return null;
    final digitCount = _digitsOnly(raw).length;
    if (digitCount >= 3) return raw;
    return null;
  }

  List<SmsContact> get _filteredContacts {
    final q = _recipientController.text.trim().toLowerCase();
    if (q.isEmpty) return _contacts;
    final qDigits = _digitsOnly(q);
    return _contacts.where((c) {
      if (c.name.toLowerCase().contains(q)) return true;
      if (c.phoneNumber.toLowerCase().contains(q)) return true;
      if (qDigits.isNotEmpty && _digitsOnly(c.phoneNumber).contains(qDigits)) {
        return true;
      }
      return false;
    }).toList();
  }

  Future<void> _sendMessage() async {
    final address = _effectiveRecipient;
    final body = _messageController.text.trim();
    if (address == null || body.isEmpty || _sending) return;

    final isTl = widget.settings.language == AppLanguage.taglish;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();

    setState(() => _sending = true);
    final ok = await widget.androidBridge.sendSms(
      address: address,
      body: body,
    );
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop<({String address, String? contactName})>(
        (address: address, contactName: _selectedContactName),
      );
      return;
    }

    setState(() => _sending = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isTl
                ? 'Hindi naipadala ang SMS. I-check ang SMS permissions o signal.'
                : 'Could not send SMS. Check SMS permissions or SIM signal.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final typedRecipient = _recipientController.text.trim();
    final hasDigits = RegExp(r'\d').hasMatch(typedRecipient);
    final messageText = _messageController.text;
    final canSend = _effectiveRecipient != null &&
        messageText.trim().isNotEmpty &&
        !_sending;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(palette, isTl),
            _buildRecipientBar(palette, isTl, typedRecipient),
            Expanded(
              child: _selectedAddress != null
                  ? _buildReadyCanvas(palette)
                  : _buildContactsBody(palette, isTl, typedRecipient, hasDigits),
            ),
            _buildComposeBar(palette, isTl, messageText, canSend),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(AppPalette palette, bool isTl) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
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
            haptic: widget.settings.hapticsEnabled,
            child: SizedBox(
              width: 44,
              height: 44,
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
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              isTl ? 'Bagong mensahe' : 'New message',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.h2.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipientBar(
    AppPalette palette,
    bool isTl,
    String typedRecipient,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            isTl ? 'Para kay:' : 'To:',
            style: AppTypography.label.copyWith(
              color: palette.muted,
              fontSize: 15,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _selectedAddress != null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: _RecipientChip(
                      address: _selectedAddress!,
                      contactName: _selectedContactName,
                      hapticsEnabled: widget.settings.hapticsEnabled,
                      onRemove: _clearRecipient,
                    ),
                  )
                : TextField(
                    key: ValueKey('recipient_input_$_numericKeyboard'),
                    controller: _recipientController,
                    focusNode: _recipientFocus,
                    keyboardType: _numericKeyboard
                        ? TextInputType.phone
                        : TextInputType.text,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (value) {
                      final trimmed = value.trim();
                      if (RegExp(r'\d').hasMatch(trimmed)) {
                        _selectRecipient(address: trimmed);
                      }
                    },
                    style: AppTypography.body.copyWith(
                      fontSize: 16,
                      color: palette.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: isTl
                          ? 'Pangalan o mobile number'
                          : 'Name or phone number',
                      hintStyle: AppTypography.bodyMuted.copyWith(
                        fontSize: 15.5,
                        color: palette.muted,
                      ),
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
          ),
          if (_selectedAddress == null) ...[
            if (typedRecipient.isNotEmpty)
              SpringButton(
                onPressed: () => _recipientController.clear(),
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTl ? 'Burahin' : 'Clear recipient',
                haptic: widget.settings.hapticsEnabled,
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: PixelIcon(
                      'x-circle',
                      size: 18,
                      color: palette.muted,
                    ),
                  ),
                ),
              ),
            SpringButton(
              onPressed: _toggleKeyboardMode,
              borderRadius: AppRadius.borderPill,
              semanticLabel: _numericKeyboard
                  ? 'Switch to text keyboard'
                  : 'Switch to number keypad',
              haptic: widget.settings.hapticsEnabled,
              child: Container(
                constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.tint,
                  borderRadius: AppRadius.borderPill,
                ),
                alignment: Alignment.center,
                child: Text(
                  _numericKeyboard ? 'ABC' : '123',
                  style: AppTypography.monoSmall.copyWith(
                    color: palette.inkSoft,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReadyCanvas(AppPalette palette) {
    final displayName = _selectedContactName ?? _selectedAddress!;
    final showSubtitle = _selectedContactName != null;
    final avatarColors = _avatarPaletteFor(displayName, palette);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: avatarColors.bg,
                  shape: BoxShape.circle,
                  border: palette.id == AppThemeId.araw
                      ? Border.all(
                          color: avatarColors.fg.withValues(alpha: 0.4),
                          width: 1.4,
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  _initialsFor(displayName),
                  style: AppTypography.h2.copyWith(
                    color: avatarColors.fg,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                displayName,
                textAlign: TextAlign.center,
                style: AppTypography.title.copyWith(
                  color: palette.ink,
                  fontSize: 17,
                ),
              ),
              if (showSubtitle) ...[
                const SizedBox(height: 2),
                Text(
                  _selectedAddress!,
                  textAlign: TextAlign.center,
                  style: AppTypography.meta.copyWith(color: palette.muted),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                'SMS',
                style: AppTypography.meta.copyWith(
                  fontSize: 12,
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContactsBody(
    AppPalette palette,
    bool isTl,
    String typedRecipient,
    bool hasDigits,
  ) {
    final filtered = _filteredContacts;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        if (hasDigits)
          Material(
            color: palette.surface,
            child: InkWell(
              onTap: () => _selectRecipient(address: typedRecipient),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: palette.line)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: palette.brandTint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'message-square',
                        size: 19,
                        color: palette.brandDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTl
                                ? 'Ipadala kay $typedRecipient'
                                : 'Send to $typedRecipient',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title.copyWith(
                              fontSize: 15.5,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isTl
                                ? 'Pindutin para piliin ang number'
                                : 'Tap to message this number',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta.copyWith(
                              color: palette.brand,
                              fontSize: 12.5,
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
        if (_loadingContacts)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
          )
        else if (_contacts.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: palette.tint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'phone-call',
                        size: 20,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isTl
                          ? 'Mag-type ng kahit anong mobile number sa itaas (hal. 0917 123 4567)'
                          : 'Type any mobile number above (e.g. 0917 123 4567)',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySoft.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Center(
              child: Text(
                isTl
                    ? 'Walang tugmang contact. Mag-type ng number sa itaas.'
                    : 'No matching contacts. Type a mobile number above.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMuted.copyWith(color: palette.muted),
              ),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              isTl ? 'MGA CONTACT' : 'CONTACTS',
              style: AppTypography.eyebrow.copyWith(color: palette.muted),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border.symmetric(
                horizontal: BorderSide(color: palette.line),
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < filtered.length; i++) ...[
                  _ContactRow(
                    contact: filtered[i],
                    onTap: () => _selectRecipient(
                      address: filtered[i].phoneNumber,
                      contactName: filtered[i].name,
                    ),
                  ),
                  if (i < filtered.length - 1)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 70,
                      endIndent: 16,
                      color: palette.line,
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildComposeBar(
    AppPalette palette,
    bool isTl,
    String messageText,
    bool canSend,
  ) {
    final charLen = messageText.length;
    final showCounter = charLen > 120;
    final segments = charLen <= 160 ? 1 : (charLen / 153).ceil();
    final limit = segments == 1 ? 160 : segments * 153;
    final sendIconColor = canSend
        ? (palette.isDark ? palette.canvas : const Color(0xFFFFFFFF))
        : palette.disabledInk;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showCounter)
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 6),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '$charLen / $limit · $segments SMS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.monoSmall.copyWith(
                    color: segments > 1 ? palette.riskMedium : palette.muted,
                  ),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: palette.line,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  child: TextField(
                    controller: _messageController,
                    focusNode: _messageFocus,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    style: AppTypography.body.copyWith(
                      fontSize: 16,
                      color: palette.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: isTl ? 'Isulat ang mensahe' : 'Text message',
                      hintStyle: AppTypography.bodyMuted.copyWith(
                        fontSize: 15.5,
                        color: palette.muted,
                      ),
                      filled: false,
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
              const SizedBox(width: 10),
              SpringButton(
                onPressed: canSend ? _sendMessage : null,
                enabled: canSend,
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTl ? 'Ipadala ang SMS' : 'Send SMS',
                haptic: widget.settings.hapticsEnabled,
                child: AnimatedContainer(
                  duration: AppDurations.selection,
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: canSend ? palette.brand : palette.disabledFill,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: _sending
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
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
    );
  }
}

class _RecipientChip extends StatelessWidget {
  const _RecipientChip({
    required this.address,
    required this.contactName,
    required this.hapticsEnabled,
    required this.onRemove,
  });

  final String address;
  final String? contactName;
  final bool hapticsEnabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final display = contactName ?? address;
    final avatarColors = _avatarPaletteFor(display, palette);
    final chipText =
        contactName != null ? '$contactName · $address' : address;

    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.fromLTRB(5, 4, 6, 4),
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: palette.lineStrong,
          width: palette.cardBorderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: avatarColors.bg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              _initialsFor(display),
              style: AppTypography.label.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: avatarColors.fg,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              chipText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(
                fontSize: 13.5,
                color: palette.ink,
              ),
            ),
          ),
          const SizedBox(width: 4),
          SpringButton(
            onPressed: onRemove,
            borderRadius: AppRadius.borderPill,
            semanticLabel: 'Remove recipient',
            haptic: hapticsEnabled,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: PixelIcon('x-circle', size: 16, color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.contact,
    required this.onTap,
  });

  final SmsContact contact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final displayName =
        contact.name.isNotEmpty ? contact.name : contact.phoneNumber;
    final avatarColors = _avatarPaletteFor(displayName, palette);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: avatarColors.bg,
                    shape: BoxShape.circle,
                    border: palette.id == AppThemeId.araw
                        ? Border.all(
                            color: avatarColors.fg.withValues(alpha: 0.38),
                            width: 1.2,
                          )
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _initialsFor(displayName),
                    style: AppTypography.title.copyWith(
                      fontSize: 14.5,
                      color: avatarColors.fg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                      if (contact.name.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          contact.phoneNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ],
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

String _digitsOnly(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

String _initialsFor(String name) {
  final words = name
      .trim()
      .split(RegExp(r'[\s\-_]+'))
      .map((w) => w.replaceAll(RegExp(r'[^A-Za-z]'), ''))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.length >= 2) {
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
  if (words.length == 1) {
    final w = words.first;
    return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
  }
  final digits = _digitsOnly(name);
  if (digits.length >= 2) return digits.substring(digits.length - 2);
  if (digits.length == 1) return digits;
  return '#';
}

({Color bg, Color fg}) _avatarPaletteFor(String seed, AppPalette palette) {
  const lightSwatches = [
    (bg: Color(0xFFDCEEE9), fg: Color(0xFF0A5C4C)), // teal
    (bg: Color(0xFFE2E8F6), fg: Color(0xFF2B417A)), // indigo-slate
    (bg: Color(0xFFF6E3DA), fg: Color(0xFF8C3A1B)), // terracotta
    (bg: Color(0xFFE0EFE4), fg: Color(0xFF235B32)), // forest
    (bg: Color(0xFFF5E9D3), fg: Color(0xFF7B4A0C)), // amber-brown
    (bg: Color(0xFFF0E1EB), fg: Color(0xFF6D2E59)), // plum-slate
  ];
  const darkSwatches = [
    (bg: Color(0xFF173830), fg: Color(0xFF7CE2C8)),
    (bg: Color(0xFF1E2942), fg: Color(0xFFA8BEFA)),
    (bg: Color(0xFF3E2218), fg: Color(0xFFF5AE92)),
    (bg: Color(0xFF1A3521), fg: Color(0xFF8EE0A2)),
    (bg: Color(0xFF3B2B14), fg: Color(0xFFF5CA7A)),
    (bg: Color(0xFF351D2E), fg: Color(0xFFEFA6D5)),
  ];

  var hash = 0;
  for (final code in seed.trim().toLowerCase().codeUnits) {
    hash = (hash * 31 + code) & 0x7FFFFFFF;
  }
  final swatches = palette.isDark ? darkSwatches : lightSwatches;
  return swatches[hash % swatches.length];
}
