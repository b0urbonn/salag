// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ai/guardia_ai_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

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
    this.modelRamLoaded = false,
    this.modelRamBusy = false,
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

  /// On-device brain RAM state + toggle, surfaced inside the brain picker
  /// only while the On-Device engine is selected.
  final bool modelRamLoaded;
  final bool modelRamBusy;
  final VoidCallback? onToggleModelRam;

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
        modelRamLoaded: modelRamLoaded,
        modelRamBusy: modelRamBusy,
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
    this.modelRamLoaded = false,
    this.modelRamBusy = false,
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
  final bool modelRamLoaded;
  final bool modelRamBusy;
  final VoidCallback? onToggleModelRam;

  @override
  State<_EngineSelectorDialog> createState() => _EngineSelectorDialogState();
}

class _EngineSelectorDialogState extends State<_EngineSelectorDialog> {
  bool _showingModels = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.isTaglish;
    final activeSpec = findLocalModelSpec(widget.activeModelId);
    final downloadedSpecs = kGuardiaLocalModels
        .where((m) => widget.downloadedModelIds.contains(m.id))
        .toList(growable: false);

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
            constraints: const BoxConstraints(maxWidth: 440),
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

                  // Body
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: !_showingModels
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _EngineOptionRow(
                                icon: 'wifi-off',
                                label: 'Offline',
                                tag: isTl ? 'Rules + Deepfake' : 'Instant · Zero Net',
                                subtitle: isTl
                                    ? 'Scam rules, Link X-Ray at photo deepfake · walang internet'
                                    : 'Scam rules, Link X-Ray & face check · zero network',
                                selected:
                                    widget.currentMode == AiEngineMode.offline,
                                onTap: () => widget.onSelect(AiEngineMode.offline),
                              ),
                              const SizedBox(height: 8),
                              _EngineOptionRow(
                                icon: 'cpu',
                                label: 'On-Device',
                                tag: activeSpec != null &&
                                        widget.downloadedModelIds
                                            .contains(activeSpec.id)
                                    ? (activeSpec.supportsVision
                                        ? 'Text & Vision'
                                        : 'Text only')
                                    : '${downloadedSpecs.length} installed',
                                subtitle: widget.currentMode ==
                                            AiEngineMode.local &&
                                        activeSpec != null &&
                                        widget.downloadedModelIds
                                            .contains(activeSpec.id)
                                    ? 'Active: ${activeSpec.name} (${activeSpec.modelFamily})'
                                    : (isTl
                                        ? 'Local AI brains sa phone mo · 100% pribado'
                                        : 'Run AI models locally & privately on this phone'),
                                selected:
                                    widget.currentMode == AiEngineMode.local,
                                showChevron: true,
                                onTap: () => setState(() => _showingModels = true),
                              ),
                              const SizedBox(height: 8),
                              _EngineOptionRow(
                                icon: 'cloud',
                                label: 'Cloud',
                                tag: 'Text & Vision',
                                subtitle: isTl
                                    ? 'Gemini · gamit ang sarili mong API key'
                                    : 'Gemini · sends prompt to Google with your key',
                                selected:
                                    widget.currentMode == AiEngineMode.cloud,
                                onTap: () => widget.onSelect(AiEngineMode.cloud),
                              ),
                              if (widget.onOpenEngineSettings != null) ...[
                                const SizedBox(height: 10),
                                Divider(height: 1, color: palette.line),
                                const SizedBox(height: 4),
                                SizedBox(
                                  width: double.infinity,
                                  child: TextButton.icon(
                                    onPressed: widget.onOpenEngineSettings,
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
                                        style: AppTypography.label.copyWith(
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
                                        style: AppTypography.meta.copyWith(
                                          color: palette.muted,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      TextButton.icon(
                                        onPressed: widget.onOpenBrainSettings,
                                        icon: PixelIcon(
                                          'download',
                                          size: 16,
                                          color: palette.brand,
                                        ),
                                        label: Text(
                                          isTl
                                              ? 'Buksan ang AI Brains'
                                              : 'Manage AI Brains',
                                          style: AppTypography.label.copyWith(
                                            color: palette.brand,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else ...[
                                for (var i = 0; i < downloadedSpecs.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 8),
                                  _EngineOptionRow(
                                    icon: 'cpu',
                                    label: downloadedSpecs[i].name,
                                    tag: downloadedSpecs[i].supportsVision
                                        ? 'Text & Vision'
                                        : 'Text only',
                                    subtitle:
                                        'Downloaded · ${downloadedSpecs[i].sizeLabel}',
                                    selected:
                                        widget.currentMode == AiEngineMode.local &&
                                            widget.activeModelId ==
                                                downloadedSpecs[i].id,
                                    disabled: widget.hasPendingImage &&
                                        !downloadedSpecs[i].supportsVision,
                                    onTap: () => widget.onSelect(
                                      AiEngineMode.local,
                                      modelId: downloadedSpecs[i].id,
                                    ),
                                  ),
                                ],
                                // Load/Unload the active brain in RAM — only
                                // while the On-Device engine is selected.
                                if (widget.currentMode == AiEngineMode.local &&
                                    activeSpec != null &&
                                    widget.downloadedModelIds
                                        .contains(activeSpec.id) &&
                                    widget.onToggleModelRam != null) ...[
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: widget.modelRamBusy
                                          ? null
                                          : widget.onToggleModelRam,
                                      icon: widget.modelRamBusy
                                          ? SizedBox(
                                              width: 14,
                                              height: 14,
                                              child:
                                                  CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: palette.brand,
                                              ),
                                            )
                                          : PixelIcon(
                                              widget.modelRamLoaded
                                                  ? 'zap'
                                                  : 'download',
                                              size: 15,
                                              color: palette.brand,
                                            ),
                                      label: Text(
                                        widget.modelRamBusy
                                            ? (isTl
                                                ? 'Pinoproseso...'
                                                : 'Working...')
                                            : (widget.modelRamLoaded
                                                ? (isTl
                                                    ? 'I-unload sa RAM'
                                                    : 'Unload Model')
                                                : (isTl
                                                    ? 'I-load sa RAM'
                                                    : 'Load Model')),
                                        style: AppTypography.label.copyWith(
                                          fontSize: 12.5,
                                          color: palette.ink,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                          color: palette.lineStrong,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              AppRadius.borderPill,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: widget.onOpenBrainSettings,
                                  child: Text(
                                    isTl
                                        ? 'Mag-download o i-manage ang mga brains'
                                        : 'Download or manage brains',
                                    style: AppTypography.label.copyWith(
                                      fontSize: 13,
                                      color: palette.brand,
                                    ),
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
      ),
    );
  }
}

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
  });

  final String icon;
  final String label;
  final String? tag;
  final String subtitle;
  final bool selected;
  final bool disabled;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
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
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label.copyWith(
                                fontSize: 14.5,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (tag != null && tag!.isNotEmpty) ...[
                            const SizedBox(width: 6),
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
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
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
