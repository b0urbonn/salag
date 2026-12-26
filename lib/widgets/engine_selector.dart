import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ai/guardia_ai_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Live on-device RAM & active-selection state published to [EngineSelectorPill]
/// so an open picker updates spinners, RAM badges, and active checkmarks live.
typedef EngineRamState = ({
  String? loadedId,
  bool busy,
  String? busyId,
  String? activeId,
  AiEngineMode? activeMode,
});

/// Compact engine selector pill for the Guardia Scam Check header.
/// Tapping opens a crisp floating sheet to switch between:
/// - **Offline** (Rules Engine + Link X-Ray + Deepfake Photo Scan, zero network)
/// - **Cloud** (Gemini REST API with user's own key, Text & Vision)
/// - **On-Device** -> drills into downloaded `.litertlm` brains (Text / Vision)
class EngineSelectorPill extends StatelessWidget {
  const EngineSelectorPill({
    super.key,
    required this.currentMode,
    required this.activeModelId,
    required this.downloadedModelIds,
    required this.isLoading,
    required this.onSelect,
    required this.onOpenBrainSettings,
    this.onOpenEngineSettings,
    this.hasPendingImage = false,
    this.isTaglish = false,
    this.hapticsEnabled = true,
    this.ramState,
    this.onToggleModelRam,
  });

  final AiEngineMode currentMode;
  final String activeModelId;
  final List<String> downloadedModelIds;
  final bool isLoading;
  final void Function(AiEngineMode mode, {String? modelId}) onSelect;
  final VoidCallback onOpenBrainSettings;
  final VoidCallback? onOpenEngineSettings;
  final bool hasPendingImage;
  final bool isTaglish;
  final bool hapticsEnabled;

  /// Live on-device RAM state (`loadedId` = resident brain, `busy` = a
  /// load/unload is in flight, `busyId` = specific target brain, `activeId` &
  /// `activeMode` = latest active selection) so the open picker refreshes live.
  final ValueListenable<EngineRamState>? ramState;
  final void Function(String modelId)? onToggleModelRam;

  String get _currentLabel {
    if (isLoading) return isTaglish ? 'Nilo-load...' : 'Loading...';
    return switch (currentMode) {
      AiEngineMode.offline => 'Offline',
      AiEngineMode.cloud => 'Cloud',
      AiEngineMode.local =>
        findLocalModelSpec(activeModelId)?.name.split(' ').first ?? 'On-Device',
    };
  }

  String get _iconName => switch (currentMode) {
        AiEngineMode.offline => 'wifi-off',
        AiEngineMode.local => 'cpu',
        AiEngineMode.cloud => 'cloud',
      };

  void _openSheet(BuildContext context) {
    if (hapticsEnabled) HapticFeedback.selectionClick();
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) => _EngineSelectorDialog(
        currentMode: currentMode,
        activeModelId: activeModelId,
        downloadedModelIds: downloadedModelIds,
        hasPendingImage: hasPendingImage,
        isTaglish: isTaglish,
        ramState: ramState,
        onToggleModelRam: onToggleModelRam,
        onSelect: (mode, {modelId}) {
          Navigator.of(dialogContext).pop();
          onSelect(mode, modelId: modelId);
        },
        onOpenBrainSettings: () {
          Navigator.of(dialogContext).pop();
          onOpenBrainSettings();
        },
        onOpenEngineSettings: onOpenEngineSettings == null
            ? null
            : () {
                Navigator.of(dialogContext).pop();
                onOpenEngineSettings!();
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: 'AI engine: $_currentLabel. Tap to switch.',
      child: Material(
        color: palette.brandTint,
        borderRadius: AppRadius.borderPill,
        child: InkWell(
          onTap: () => _openSheet(context),
          borderRadius: AppRadius.borderPill,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: AppRadius.borderPill,
              border: Border.all(
                color: palette.brand.withValues(alpha: 0.28),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.brand,
                    ),
                  )
                else
                  PixelIcon(_iconName, size: 14, color: palette.brand),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 96),
                  child: Text(
                    _currentLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 12.5,
                      color: palette.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                PixelIcon('chevron-down', size: 12, color: palette.brand),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EngineSelectorDialog extends StatefulWidget {
  const _EngineSelectorDialog({
    required this.currentMode,
    required this.activeModelId,
    required this.downloadedModelIds,
    required this.hasPendingImage,
    required this.isTaglish,
    required this.onSelect,
    required this.onOpenBrainSettings,
    this.onOpenEngineSettings,
    this.ramState,
    this.onToggleModelRam,
  });

  final AiEngineMode currentMode;
  final String activeModelId;
  final List<String> downloadedModelIds;
  final bool hasPendingImage;
  final bool isTaglish;
  final void Function(AiEngineMode mode, {String? modelId}) onSelect;
  final VoidCallback onOpenBrainSettings;
  final VoidCallback? onOpenEngineSettings;
  final ValueListenable<EngineRamState>? ramState;
  final void Function(String modelId)? onToggleModelRam;

  @override
  State<_EngineSelectorDialog> createState() => _EngineSelectorDialogState();
}

class _EngineSelectorDialogState extends State<_EngineSelectorDialog> {
  bool _showingModels = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.isTaglish;
    final downloadedSpecs = kGuardiaLocalModels
        .where((m) => widget.downloadedModelIds.contains(m.id))
        .toList(growable: false);
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.78;

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 86, 16, 16),
        child: Material(
          color: palette.surface,
          borderRadius: BorderRadius.circular(22),
          elevation: 14,
          shadowColor: Colors.black.withValues(alpha: 0.28),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: maxDialogHeight,
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: palette.line, width: 1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
                    child: Row(
                      children: [
                        if (_showingModels)
                          InkWell(
                            onTap: () => setState(() => _showingModels = false),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: palette.brandTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: PixelIcon(
                                'arrow-right',
                                size: 16,
                                color: palette.brand,
                                flipX: true,
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: palette.brandTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              'cpu-ai',
                              size: 16,
                              color: palette.brand,
                            ),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _showingModels
                                ? (isTl ? 'On-Device Brain' : 'On-device brain')
                                : (isTl ? 'Pumili ng AI Engine' : 'Choose AI engine'),
                            style: AppTypography.title.copyWith(
                              fontSize: 16,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.of(context).pop(),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: palette.surfaceMuted,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              'x-circle',
                              size: 16,
                              color: palette.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: palette.line),

                  // Scrollable Body
                  Flexible(
                    child: ValueListenableBuilder<EngineRamState>(
                      valueListenable: widget.ramState ?? _kIdleRamState,
                      builder: (context, ram, _) {
                        final effectiveMode =
                            ram.activeMode ?? widget.currentMode;
                        final effectiveActiveId =
                            ram.activeId ?? widget.activeModelId;
                        final activeSpec =
                            findLocalModelSpec(effectiveActiveId);
                        final textVisionTag =
                            isTl ? 'Text at Vision' : 'Text & Vision';
                        final textOnlyTag = isTl ? 'Text lang' : 'Text only';

                        return SingleChildScrollView(
                          padding: const EdgeInsets.all(10),
                          child: !_showingModels
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _EngineOptionRow(
                                      icon: 'wifi-off',
                                      label: 'Offline',
                                      tag: isTl
                                          ? 'Rules + Deepfake'
                                          : 'Instant · Zero Net',
                                      subtitle: isTl
                                          ? 'Scam rules, Link X-Ray at photo deepfake · walang internet'
                                          : 'Scam rules, Link X-Ray & face check · zero network',
                                      selected:
                                          effectiveMode == AiEngineMode.offline,
                                      onTap: () =>
                                          widget.onSelect(AiEngineMode.offline),
                                    ),
                                    const SizedBox(height: 8),
                                    _EngineOptionRow(
                                      icon: 'cpu',
                                      label: 'On-Device',
                                      tag: activeSpec != null &&
                                              widget.downloadedModelIds
                                                  .contains(activeSpec.id)
                                          ? (activeSpec.supportsVision
                                              ? textVisionTag
                                              : textOnlyTag)
                                          : (isTl
                                              ? '${downloadedSpecs.length} naka-install'
                                              : '${downloadedSpecs.length} installed'),
                                      subtitle: effectiveMode ==
                                                  AiEngineMode.local &&
                                              activeSpec != null &&
                                              widget.downloadedModelIds
                                                  .contains(activeSpec.id)
                                          ? (isTl
                                              ? 'Aktibo: ${activeSpec.name} (${activeSpec.modelFamily})'
                                              : 'Active: ${activeSpec.name} (${activeSpec.modelFamily})')
                                          : (isTl
                                              ? 'Local AI brains sa phone mo · 100% pribado'
                                              : 'Run AI models locally & privately on this phone'),
                                      selected:
                                          effectiveMode == AiEngineMode.local,
                                      showChevron: true,
                                      onTap: () =>
                                          setState(() => _showingModels = true),
                                    ),
                                    const SizedBox(height: 8),
                                    _EngineOptionRow(
                                      icon: 'cloud',
                                      label: 'Cloud',
                                      tag: textVisionTag,
                                      subtitle: isTl
                                          ? 'Gemini · gamit ang sarili mong API key'
                                          : 'Gemini · sends prompt to Google with your key',
                                      selected:
                                          effectiveMode == AiEngineMode.cloud,
                                      onTap: () =>
                                          widget.onSelect(AiEngineMode.cloud),
                                    ),
                                    if (widget.onOpenEngineSettings != null) ...[
                                      const SizedBox(height: 10),
                                      Divider(height: 1, color: palette.line),
                                      const SizedBox(height: 4),
                                      SizedBox(
                                        width: double.infinity,
                                        child: TextButton.icon(
                                          onPressed:
                                              widget.onOpenEngineSettings,
                                          icon: PixelIcon(
                                            'sliders',
                                            size: 15,
                                            color: palette.ink,
                                          ),
                                          label: Text(
                                            isTl
                                                ? 'Buksan ang Guardia AI Engine'
                                                : 'Open Guardia AI Engine',
                                            style: AppTypography.label.copyWith(
                                              fontSize: 13,
                                              color: palette.ink,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (downloadedSpecs.isEmpty)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 18,
                                          horizontal: 12,
                                        ),
                                        child: Column(
                                          children: [
                                            PixelIcon(
                                              'download',
                                              size: 26,
                                              color: palette.muted,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              isTl
                                                  ? 'Wala pang naka-download na brain'
                                                  : 'No on-device brains downloaded',
                                              textAlign: TextAlign.center,
                                              style:
                                                  AppTypography.label.copyWith(
                                                color: palette.ink,
                                                fontSize: 14.5,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              isTl
                                                  ? 'Mag-download ng on-device brain (Qwen / Gemma 4 Vision) sa AI Settings.'
                                                  : 'Download an on-device brain (Qwen or Gemma 4 Vision) in AI Settings.',
                                              textAlign: TextAlign.center,
                                              style:
                                                  AppTypography.meta.copyWith(
                                                color: palette.muted,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            TextButton.icon(
                                              onPressed:
                                                  widget.onOpenBrainSettings,
                                              icon: PixelIcon(
                                                'download',
                                                size: 16,
                                                color: palette.brand,
                                              ),
                                              label: Text(
                                                isTl
                                                    ? 'Buksan ang AI Brains'
                                                    : 'Manage AI Brains',
                                                style: AppTypography.label
                                                    .copyWith(
                                                  color: palette.brand,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    else ...[
                                      for (var i = 0;
                                          i < downloadedSpecs.length;
                                          i++) ...[
                                        if (i > 0) const SizedBox(height: 8),
                                        Builder(
                                          builder: (_) {
                                            final spec = downloadedSpecs[i];
                                            final isDisabled =
                                                widget.hasPendingImage &&
                                                    !spec.supportsVision;
                                            final isThisModelBusy = ram.busy &&
                                                ram.busyId == spec.id;
                                            return _EngineOptionRow(
                                              icon: 'cpu',
                                              label: spec.name,
                                              tag: spec.supportsVision
                                                  ? textVisionTag
                                                  : textOnlyTag,
                                              subtitle: isTl
                                                  ? 'Na-download · ${spec.sizeLabel}'
                                                  : 'Downloaded · ${spec.sizeLabel}',
                                              selected: effectiveMode ==
                                                      AiEngineMode.local &&
                                                  effectiveActiveId == spec.id,
                                              disabled: isDisabled,
                                              ramLoaded:
                                                  spec.id == ram.loadedId,
                                              ramBusy: isThisModelBusy,
                                              ramAnyBusy: ram.busy,
                                              isTaglish: isTl,
                                              onToggleRam: (isDisabled ||
                                                      widget.onToggleModelRam ==
                                                          null)
                                                  ? null
                                                  : () =>
                                                      widget.onToggleModelRam!(
                                                        spec.id,
                                                      ),
                                              onTap: () => widget.onSelect(
                                                AiEngineMode.local,
                                                modelId: spec.id,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: widget.onOpenBrainSettings,
                                        child: Text(
                                          isTl
                                              ? 'Mag-download o i-manage ang mga brains'
                                              : 'Download or manage brains',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.label.copyWith(
                                            fontSize: 13,
                                            color: palette.brand,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        );
                      },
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

final ValueNotifier<EngineRamState> _kIdleRamState = ValueNotifier((
  loadedId: null,
  busy: false,
  busyId: null,
  activeId: null,
  activeMode: null,
));

class _EngineOptionRow extends StatelessWidget {
  const _EngineOptionRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.tag,
    this.disabled = false,
    this.showChevron = false,
    this.ramLoaded,
    this.ramBusy = false,
    this.ramAnyBusy = false,
    this.isTaglish = false,
    this.onToggleRam,
  });

  final String icon;
  final String label;
  final String? tag;
  final String subtitle;
  final bool selected;
  final bool disabled;
  final bool showChevron;
  final VoidCallback onTap;

  /// RAM residency for on-device brains: true = loaded, false = stored only,
  /// null = not applicable (engine rows).
  final bool? ramLoaded;
  final bool ramBusy;
  final bool ramAnyBusy;
  final bool isTaglish;
  final VoidCallback? onToggleRam;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackRamControl = onToggleRam != null && textScale >= 1.45;

    Widget? buildRamControl() {
      if (onToggleRam == null) return null;
      if (ramBusy) {
        return const SizedBox(
          width: 30,
          height: 30,
          child: Padding(
            padding: EdgeInsets.all(7),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      final canTap = !ramAnyBusy;
      return Opacity(
        opacity: canTap ? 1.0 : 0.45,
        child: Material(
          color: ramLoaded == true ? palette.surfaceMuted : palette.brandTint,
          borderRadius: AppRadius.borderPill,
          child: InkWell(
            onTap: canTap ? onToggleRam : null,
            borderRadius: AppRadius.borderPill,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              child: Text(
                ramLoaded == true
                    ? (isTaglish ? 'I-unload' : 'Unload')
                    : (isTaglish ? 'I-load' : 'Load'),
                style: AppTypography.label.copyWith(
                  fontSize: 11.5,
                  color: ramLoaded == true ? palette.ink : palette.brand,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final ramControl = buildRamControl();

    return Opacity(
      opacity: disabled ? 0.45 : 1.0,
      child: Material(
        color: selected ? palette.brandTint : palette.canvas,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? palette.brand.withValues(alpha: 0.45)
                    : palette.line,
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: stackRamControl
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: selected
                        ? palette.brand.withValues(alpha: 0.14)
                        : palette.surface,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    icon,
                    size: 17,
                    color: selected ? palette.brand : palette.muted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            label,
                            style: AppTypography.label.copyWith(
                              fontSize: 14.5,
                              color: palette.ink,
                            ),
                          ),
                          if (tag != null && tag!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceMuted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                tag!,
                                style: AppTypography.meta.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: textScale >= 1.45 ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: palette.muted,
                        ),
                      ),
                      if (ramLoaded != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: ramLoaded!
                                    ? palette.brand
                                    : palette.muted.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                ramLoaded!
                                    ? (isTaglish
                                        ? 'Naka-load sa RAM'
                                        : 'Loaded in RAM')
                                    : (isTaglish
                                        ? 'Naka-save sa storage'
                                        : 'Stored · not loaded'),
                                maxLines: textScale >= 1.45 ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.meta.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: ramLoaded!
                                      ? palette.brand
                                      : palette.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (stackRamControl && ramControl != null) ...[
                        const SizedBox(height: 8),
                        ramControl,
                      ],
                    ],
                  ),
                ),
                if (!stackRamControl && ramControl != null) ...[
                  const SizedBox(width: 6),
                  ramControl,
                ],
                const SizedBox(width: 8),
                if (selected)
                  PixelIcon('check-circle', size: 18, color: palette.brand)
                else if (showChevron)
                  PixelIcon('chevron-right', size: 16, color: palette.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
