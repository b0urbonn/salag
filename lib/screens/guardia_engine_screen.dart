import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ai/guardia_ai_models.dart';
import '../core/ai/guardia_chat_engine.dart';
import '../core/ai/local_model_manager.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/pro/pro_entitlement.dart';
import '../theme/app_tokens.dart';
import 'pro_paywall_screen.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

enum _BrainLibraryFilter { all, text, vision }

/// Dedicated, cleanly organized **Guardia AI Engine** Control Center.
///
/// Replaces the crowded nested-tab modal with a clear top-down hierarchy:
/// 1. **Matte Carbon Telemetry Canopy** (live engine, network posture, RAM/disk)
/// 2. **Choose Engine** (3 clean radio cards: Offline Rules · On-Device AI · Cloud Gemini)
/// 3. **Active Engine Setup** (context-aware panel showing ONLY what belongs to
///    the selected engine — zero irrelevant fields or stacked segmented bars)
class GuardiaEngineScreen extends StatefulWidget {
  const GuardiaEngineScreen({
    super.key,
    required this.settings,
    required this.config,
    required this.onUpdateConfig,
    required this.androidBridge,
    this.modelManager,
    this.initialDownloadedModelIds,
    this.initialDeviceInfo,
    this.downloadState,
    this.onStartDownload,
    this.onCancelDownload,
    this.onDeleteModel,
    this.initialFocusMode,
  });

  final AppSettings settings;
  final GuardiaAiConfig config;
  final ValueChanged<GuardiaAiConfig> onUpdateConfig;
  final AndroidBridge androidBridge;
  final LocalModelManager? modelManager;
  final List<String>? initialDownloadedModelIds;
  final LlmDeviceInfo? initialDeviceInfo;
  final ValueListenable<({String? modelId, double fraction})>? downloadState;
  final Future<void> Function(LocalLlmModelSpec spec)? onStartDownload;
  final VoidCallback? onCancelDownload;
  final Future<void> Function(LocalLlmModelSpec spec)? onDeleteModel;

  /// Optional mode to focus immediately (e.g. when opened from "Manage Brains").
  final AiEngineMode? initialFocusMode;

  @override
  State<GuardiaEngineScreen> createState() => _GuardiaEngineScreenState();
}

class _GuardiaEngineScreenState extends State<GuardiaEngineScreen> {
  late final LocalModelManager _modelManager;
  late GuardiaChatEngine _chatEngine;
  late final TextEditingController _geminiKeyCtrl;
  late final TextEditingController _hfTokenCtrl;

  // Fallback internal download state when opened standalone from Settings
  final ValueNotifier<({String? modelId, double fraction})>
  _ownedDownloadState = ValueNotifier((modelId: null, fraction: 0.0));
  ModelDownloadTask? _ownedDownloadTask;

  late GuardiaAiConfig _draft;
  late AiEngineMode _selectedPanel;
  List<String> _downloaded = const [];
  LlmDeviceInfo _deviceInfo = const LlmDeviceInfo();

  _BrainLibraryFilter _brainFilter = _BrainLibraryFilter.all;
  bool _obscureGeminiKey = true;
  bool _obscureHfToken = true;
  bool _hfSectionExpanded = false;
  String? _loadedModelId;
  bool _modelRamBusy = false;
  String? _ramBusySpecId;

  ValueListenable<({String? modelId, double fraction})> get _activeDownload =>
      widget.downloadState ?? _ownedDownloadState;

  @override
  void initState() {
    super.initState();
    _modelManager = widget.modelManager ?? LocalModelManager();
    _chatEngine = GuardiaChatEngine(
      androidBridge: widget.androidBridge,
      modelManager: _modelManager,
    );
    _draft = widget.config;
    _selectedPanel = widget.initialFocusMode ?? _draft.engineMode;
    _downloaded = List<String>.of(widget.initialDownloadedModelIds ?? const []);
    _deviceInfo = widget.initialDeviceInfo ?? const LlmDeviceInfo();
    _geminiKeyCtrl = TextEditingController(text: _draft.geminiApiKey);
    _hfTokenCtrl = TextEditingController(text: _draft.hfToken);
    _activeDownload.addListener(_handleDownloadTick);
    unawaited(_refreshHardwareAndBrains());
  }

  @override
  void didUpdateWidget(covariant GuardiaEngineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.androidBridge != widget.androidBridge) {
      _chatEngine = GuardiaChatEngine(
        androidBridge: widget.androidBridge,
        modelManager: _modelManager,
      );
      unawaited(_refreshHardwareAndBrains());
    }
    if (widget.config != oldWidget.config) {
      final prevSavedGemini = oldWidget.config.geminiApiKey;
      final prevSavedHf = oldWidget.config.hfToken;
      _draft = widget.config;
      if (_geminiKeyCtrl.text == prevSavedGemini &&
          widget.config.geminiApiKey != prevSavedGemini) {
        _geminiKeyCtrl.text = widget.config.geminiApiKey;
      }
      if (_hfTokenCtrl.text == prevSavedHf &&
          widget.config.hfToken != prevSavedHf) {
        _hfTokenCtrl.text = widget.config.hfToken;
      }
    }
  }

  Future<void> _refreshHardwareAndBrains() async {
    final results = await Future.wait<Object?>([
      _modelManager.listDownloadedModelIds(),
      widget.androidBridge.llmGetDeviceInfo(),
      widget.androidBridge.llmGetLoadedModelPath(),
    ]);
    if (!mounted) return;
    final ids = List<String>.of(results[0] as List<String>);
    final loadedPath = results[2] as String?;
    String? loadedId;
    if (loadedPath != null) {
      for (final spec in kGuardiaLocalModels) {
        if (!ids.contains(spec.id)) continue;
        try {
          if (await _modelManager.getModelPath(spec) == loadedPath) {
            loadedId = spec.id;
            break;
          }
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() {
      _downloaded = ids;
      _deviceInfo = results[1] as LlmDeviceInfo;
      _loadedModelId = loadedId;
    });
  }

  void _handleDownloadTick() {
    if (!mounted) return;
    if (_activeDownload.value.modelId == null) {
      unawaited(
        _modelManager.listDownloadedModelIds().then((ids) {
          if (mounted) setState(() => _downloaded = List<String>.of(ids));
        }),
      );
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _activeDownload.removeListener(_handleDownloadTick);
    _ownedDownloadTask?.cancel();
    _ownedDownloadState.dispose();
    _geminiKeyCtrl.dispose();
    _hfTokenCtrl.dispose();
    super.dispose();
  }

  void _apply(GuardiaAiConfig next) {
    setState(() => _draft = next);
    widget.onUpdateConfig(next);
  }

  void _selectEngineMode(AiEngineMode mode) {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() => _selectedPanel = mode);
    final canActivate = switch (mode) {
      AiEngineMode.offline => true,
      AiEngineMode.local => _downloaded.isNotEmpty,
      AiEngineMode.cloud => _draft.hasGeminiKey && _draft.cloudConsentAccepted,
    };
    if (canActivate && _draft.engineMode != mode) {
      if (mode == AiEngineMode.local &&
          !_downloaded.contains(_draft.activeModelId)) {
        _apply(
          _draft.copyWith(engineMode: mode, activeModelId: _downloaded.first),
        );
      } else {
        _apply(_draft.copyWith(engineMode: mode));
      }
    }
  }

  ({
    String icon,
    String title,
    String subtitle,
    String badge,
    GuardiaTone badgeTone,
  })
  _engineMeta(AiEngineMode mode, bool isTl, bool isCloudReady) {
    return switch (mode) {
      AiEngineMode.offline => (
        icon: 'wifi-off',
        title: 'Offline Rules',
        subtitle: isTl ? 'Laging handa · 0 KB' : 'Instant rules · Zero net',
        badge: isTl ? '0 KB Net' : 'Zero Net',
        badgeTone: GuardiaTone.success,
      ),
      AiEngineMode.local => (
        icon: 'cpu',
        title: 'On-Device AI',
        subtitle: isTl ? 'Lokal sa phone mo' : 'Private local models',
        badge: _downloaded.isEmpty
            ? (isTl ? '0 naka-install' : '0 installed')
            : '${_downloaded.length} ${isTl ? 'handa' : 'ready'}',
        badgeTone: _downloaded.isNotEmpty
            ? GuardiaTone.success
            : GuardiaTone.neutral,
      ),
      AiEngineMode.cloud => (
        icon: 'cloud',
        title: 'Cloud Gemini',
        subtitle: isTl ? 'Live streaming · BYOK' : 'Live streaming · BYOK',
        badge: isCloudReady
            ? (isTl ? 'Handa' : 'Ready')
            : (isTl ? 'I-setup' : 'Set Up'),
        badgeTone: isCloudReady ? GuardiaTone.success : GuardiaTone.warning,
      ),
    };
  }

  void _showEnginePicker(AppPalette palette, bool isTl) {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final isCloudReady = _draft.hasGeminiKey && _draft.cloudConsentAccepted;
    const modes = [
      AiEngineMode.offline,
      AiEngineMode.local,
      AiEngineMode.cloud,
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final mode in modes)
                  _EngineOptionTile(
                    meta: _engineMeta(mode, isTl, isCloudReady),
                    selected: _selectedPanel == mode,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _selectEngineMode(mode);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startDownload(LocalLlmModelSpec spec) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    if (widget.onStartDownload != null) {
      await widget.onStartDownload!(spec);
      return;
    }
    if (!await showProPaywall(context, isTaglish: isTl)) return;
    if (!mounted) return;
    if (_ownedDownloadState.value.modelId != null) return;
    _ownedDownloadState.value = (modelId: spec.id, fraction: 0.0);
    final task = _modelManager.startDownload(
      spec,
      hfToken: spec.requiresToken ? _draft.hfToken : null,
      onProgress: (p) {
        if (mounted) {
          _ownedDownloadState.value = (modelId: spec.id, fraction: p.fraction);
        }
      },
    );
    _ownedDownloadTask = task;
    try {
      await task.future;
      if (!mounted) return;
      final ids = await _modelManager.listDownloadedModelIds();
      if (!mounted) return;
      setState(() => _downloaded = List<String>.of(ids));
      _apply(
        _draft.copyWith(engineMode: AiEngineMode.local, activeModelId: spec.id),
      );
      _showToast('${spec.name} (${spec.modelFamily}) ready offline!');
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!msg.toLowerCase().contains('cancel')) {
        _showToast(msg);
      }
    } finally {
      if (mounted) {
        _ownedDownloadState.value = (modelId: null, fraction: 0.0);
        _ownedDownloadTask = null;
      }
    }
  }

  Future<void> _cancelDownload() async {
    final dl = _activeDownload.value;
    if (dl.modelId == null) return;
    if (dl.fraction > 0.02) {
      final isTl = widget.settings.language == AppLanguage.taglish;
      final pct = (dl.fraction * 100).round();
      final specName = findLocalModelSpec(dl.modelId)?.name ?? 'model';
      final confirmed = await showConfirmModal(
        context: context,
        title: isTl ? 'Kanselahin ang download?' : 'Cancel model download?',
        message: isTl
            ? 'Mawawala ang $pct% na na-download na para sa $specName at kailangan itong simulan ulit mula 0%.'
            : 'Downloaded progress ($pct%) for $specName will be discarded and you will need to restart from 0%.',
        confirmLabel: isTl ? 'Kanselahin ang Download' : 'Cancel Download',
        cancelLabel: isTl ? 'Ituloy' : 'Keep Downloading',
        iconName: 'x-circle',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
      if (_activeDownload.value.modelId != dl.modelId) return;
    }
    if (widget.onCancelDownload != null) {
      widget.onCancelDownload!();
      return;
    }
    _ownedDownloadTask?.cancel();
    _ownedDownloadState.value = (modelId: null, fraction: 0.0);
  }

  Future<void> _deleteModel(LocalLlmModelSpec spec) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang local model?' : 'Delete local model?',
      message: isTl
          ? 'Mabubura ang ${spec.name} (${spec.sizeLabel}) sa iyong device. Kakailanganin mo itong i-download ulit para magamit nang offline.'
          : 'This removes ${spec.name} (${spec.sizeLabel}) from your device. You will need to re-download it to use it offline again.',
      confirmLabel: isTl ? 'Burahin' : 'Delete',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final wasActiveModel = spec.id == _draft.activeModelId;
    final loadedPath = await widget.androidBridge.llmGetLoadedModelPath();
    final specPath = await _modelManager.getModelPath(spec);
    if (!mounted) return;
    final wasLoadedModel =
        spec.id == _loadedModelId ||
        (loadedPath != null && loadedPath == specPath);
    if (widget.onDeleteModel != null) {
      await widget.onDeleteModel!(spec);
    } else {
      if (wasLoadedModel) {
        await _chatEngine.unloadLocalModel();
      }
      await _modelManager.deleteModel(spec);
      if (wasActiveModel && _draft.engineMode == AiEngineMode.local) {
        _apply(_draft.copyWith(engineMode: AiEngineMode.offline));
      }
    }
    if (!mounted) return;
    setState(() {
      _downloaded.remove(spec.id);
      if (wasLoadedModel) _loadedModelId = null;
    });
    _showToast(
      isTl
          ? 'Nabura ang ${spec.name} (${spec.sizeLabel})'
          : 'Removed ${spec.name} (${spec.sizeLabel})',
    );
  }

  Future<void> _confirmClearGeminiKey() async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang Gemini API key?' : 'Clear Gemini API key?',
      message: isTl
          ? 'Tatanggalin ang naka-save mong API key at babalik ang Cloud mode sa Offline Rules hanggang mag-save ka ng bagong key.'
          : 'This removes your saved API key and switches Cloud mode back to Offline Rules until a new key is saved.',
      confirmLabel: isTl ? 'Burahin' : 'Clear Key',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    _geminiKeyCtrl.clear();
    _apply(
      _draft.copyWith(
        geminiApiKey: '',
        engineMode: _draft.engineMode == AiEngineMode.cloud
            ? AiEngineMode.offline
            : _draft.engineMode,
      ),
    );
    _showToast(isTl ? 'Nabura ang Gemini API key.' : 'Gemini API key cleared.');
  }

  Future<void> _confirmClearHfToken() async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl
          ? 'Burahin ang Hugging Face token?'
          : 'Clear Hugging Face token?',
      message: isTl
          ? 'Tatanggalin ang naka-save mong Hugging Face token sa device na ito.'
          : 'This removes your saved Hugging Face token from this device.',
      confirmLabel: isTl ? 'Burahin' : 'Clear Token',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    _hfTokenCtrl.clear();
    _apply(_draft.copyWith(hfToken: ''));
    _showToast(
      isTl ? 'Nabura ang Hugging Face token.' : 'Hugging Face token cleared.',
    );
  }

  Future<void> _unloadLocalModelFromRam() async {
    if (_modelRamBusy) return;
    final isTl = widget.settings.language == AppLanguage.taglish;
    setState(() {
      _modelRamBusy = true;
      _ramBusySpecId = _loadedModelId;
    });
    try {
      await _chatEngine.unloadLocalModel();
      if (!mounted) return;
      setState(() => _loadedModelId = null);
      _showToast(
        isTl
            ? 'Na-unload ang local model mula sa RAM.'
            : 'Local model unloaded from RAM.',
      );
    } catch (_) {
      await _refreshHardwareAndBrains();
    } finally {
      if (mounted) {
        setState(() {
          _modelRamBusy = false;
          _ramBusySpecId = null;
        });
      }
    }
  }

  /// Loads [spec] into native RAM (making it the active on-device brain) or
  /// unloads it when it is the model already resident. Loading a different
  /// brain while another is resident asks for confirmation first.
  Future<void> _toggleModelRam(LocalLlmModelSpec spec) async {
    if (_modelRamBusy) return;
    final isTl = widget.settings.language == AppLanguage.taglish;
    setState(() => _modelRamBusy = true);
    try {
      if (_loadedModelId == spec.id) {
        if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
        setState(() => _ramBusySpecId = spec.id);
        await _chatEngine.unloadLocalModel();
        if (!mounted) return;
        setState(() => _loadedModelId = null);
        _showToast(
          isTl
              ? 'Na-unload ang ${spec.name} sa RAM.'
              : '${spec.name} unloaded from RAM.',
        );
        return;
      }
      if (_loadedModelId != null) {
        final currentName =
            findLocalModelSpec(_loadedModelId)?.name ?? _loadedModelId!;
        final ok = await showConfirmModal(
          context: context,
          title: isTl ? 'May naka-load na sa RAM' : 'Model already in RAM',
          message: isTl
              ? 'Naka-load na ang $currentName. I-load ang ${spec.name} instead? Aalisin muna sa RAM ang nauna (mananatili sa storage).'
              : '$currentName is loaded in RAM. Load ${spec.name} instead? The current one will be removed from RAM.',
          confirmLabel: isTl ? 'I-load' : 'Load',
          cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
          iconName: 'download',
          destructive: false,
        );
        if (!mounted || !ok) return;
      }
      if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
      setState(() => _ramBusySpecId = spec.id);
      await _chatEngine.preloadLocalModel(
        spec: spec,
        preferredBackend: _draft.backend,
      );
      if (!mounted) return;
      _apply(
        _draft.copyWith(engineMode: AiEngineMode.local, activeModelId: spec.id),
      );
      setState(() => _loadedModelId = spec.id);
      _showToast(
        isTl
            ? 'Naka-load na ang ${spec.name} sa RAM — handa na sa chat.'
            : '${spec.name} loaded into RAM — ready for chat.',
      );
    } catch (e) {
      await _refreshHardwareAndBrains();
      if (mounted) {
        _showToast(
          isTl ? 'Hindi ma-load ang model: $e' : 'Could not load model: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _modelRamBusy = false;
          _ramBusySpecId = null;
        });
      }
    }
  }

  Future<void> _pasteGeminiKey() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (pasted.isEmpty) {
      _showToast(
        widget.settings.language == AppLanguage.taglish
            ? 'Walang laman ang clipboard.'
            : 'Clipboard is empty.',
      );
      return;
    }
    _geminiKeyCtrl.text = pasted;
    setState(() {});
  }

  void _showToast(String message) {
    if (!mounted) return;
    showGuardiaSnackBar(context, SnackBar(content: Text(message)));
  }

  String _activeEngineTitle(bool isTl) {
    return switch (_draft.engineMode) {
      AiEngineMode.offline => 'Offline Rules',
      AiEngineMode.cloud => 'Cloud Gemini',
      AiEngineMode.local =>
        _downloaded.contains(_draft.activeModelId)
            ? (findLocalModelSpec(_draft.activeModelId)?.modelFamily ??
                  'On-Device')
            : (isTl ? 'Walang Brain' : 'No Brain Yet'),
    };
  }

  String _networkPostureLabel(bool isTl) {
    return switch (_draft.engineMode) {
      AiEngineMode.offline => isTl ? 'Walang Net' : 'Zero Net',
      AiEngineMode.local => isTl ? 'Lokal Lang' : 'Local Only',
      AiEngineMode.cloud =>
        _draft.hasGeminiKey && _draft.cloudConsentAccepted
            ? 'BYOK Active'
            : (isTl ? 'Kailangan ng Key' : 'Key Required'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;

    final ramStr = _deviceInfo.totalRamGb > 0
        ? '${_deviceInfo.totalRamGb.toStringAsFixed(1)} GB'
        : '—';
    final diskStr = _deviceInfo.availableDiskGb > 0
        ? '${_deviceInfo.availableDiskGb.toStringAsFixed(1)} GB'
        : '—';

    final bool isCloudReady =
        _draft.hasGeminiKey && _draft.cloudConsentAccepted;
    final bool isLocalReady = _downloaded.contains(_draft.activeModelId);
    final bool activeEngineNeedsSetup =
        (_draft.engineMode == AiEngineMode.cloud && !isCloudReady) ||
        (_draft.engineMode == AiEngineMode.local && !isLocalReady);

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: palette.canvas,
      systemNavigationBarIconBrightness: palette.isDark
          ? Brightness.light
          : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Matte Carbon Telemetry Canopy
              GuardiaHeroCanopy(
                showRadarRings: true,
                radarCenter: const Alignment(0.86, -0.25),
                bottomRadius: 26,
                includeSafeAreaTop: true,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top Nav Row
                        Row(
                          children: [
                            Semantics(
                              button: true,
                              label: strings.back,
                              child: InkWell(
                                onTap: () => Navigator.of(context).maybePop(),
                                borderRadius: AppRadius.borderPill,
                                child: Container(
                                  width: 40,
                                  height: 40,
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
                                    size: 17,
                                    color: GuardiaHeroCanopy.ink,
                                    flipX: true,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Guardia AI Engine',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.h1.copyWith(
                                  fontSize: 22,
                                  color: GuardiaHeroCanopy.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: GuardiaHeroCanopy.glassFill,
                                borderRadius: AppRadius.borderPill,
                                border: Border.all(
                                  color: GuardiaHeroCanopy.glassBorder,
                                  width: 0.75,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: activeEngineNeedsSetup
                                          ? palette.riskMedium
                                          : palette.riskLow,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    switch (_draft.engineMode) {
                                      AiEngineMode.offline => 'Offline',
                                      AiEngineMode.local => 'Local',
                                      AiEngineMode.cloud => 'Cloud',
                                    },
                                    style: AppTypography.label.copyWith(
                                      fontSize: 12,
                                      color: GuardiaHeroCanopy.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // 3-Cell Telemetry Strip
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: GuardiaHeroCanopy.glassFill,
                            borderRadius: AppRadius.borderLg,
                            border: Border.all(
                              color: GuardiaHeroCanopy.glassBorder,
                              width: 0.75,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _TelemetryCell(
                                  label: isTl ? 'AKTIBO' : 'ACTIVE',
                                  value: _activeEngineTitle(isTl),
                                ),
                              ),
                              _CanopyDivider(),
                              Expanded(
                                child: _TelemetryCell(
                                  label: isTl ? 'PRIVACY' : 'NETWORK',
                                  value: _networkPostureLabel(isTl),
                                ),
                              ),
                              _CanopyDivider(),
                              Expanded(
                                child: _TelemetryCell(
                                  label: 'RAM · FREE',
                                  value: '$ramStr · $diskStr',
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

              // Body
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 2. CHOOSE ENGINE — 3 Clean Inset Radio Tiers
                        StaggeredBlurReveal(
                          index: 0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EditorialSectionHeader(
                                title: isTl
                                    ? 'PUMILI NG ENGINE'
                                    : 'CHOOSE ENGINE',
                                leadingIcon: 'cpu-ai',
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  right: 4,
                                  bottom: 8,
                                ),
                              ),
                              Builder(
                                builder: (context) {
                                  final meta = _engineMeta(
                                    _selectedPanel,
                                    isTl,
                                    isCloudReady,
                                  );
                                  return SurfaceCard(
                                    key: const ValueKey('enginePickerCard'),
                                    padding: EdgeInsets.zero,
                                    child: InkWell(
                                      onTap: () =>
                                          _showEnginePicker(palette, isTl),
                                      borderRadius: AppRadius.borderLg,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 13,
                                        ),
                                        child: Row(
                                          children: [
                                            TintedIconBadge(
                                              iconName: meta.icon,
                                              size: 40,
                                              iconSize: 19,
                                              tone: GuardiaTone.brand,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    meta.title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTypography.label
                                                        .copyWith(
                                                          fontSize: 14.5,
                                                          color: palette.ink,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    meta.subtitle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTypography.meta
                                                        .copyWith(
                                                          fontSize: 12,
                                                          color: palette.muted,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            _StatusChip(
                                              label: meta.badge,
                                              tone: meta.badgeTone,
                                            ),
                                            const SizedBox(width: 6),
                                            PixelIcon(
                                              'chevron-down',
                                              size: 16,
                                              color: palette.muted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        // 3. CONTEXT-AWARE CONFIGURATION PANEL
                        AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          child: KeyedSubtree(
                            key: ValueKey(_selectedPanel),
                            child: switch (_selectedPanel) {
                              AiEngineMode.offline => _buildOfflinePanel(
                                palette,
                                isTl,
                              ),
                              AiEngineMode.local => _buildOnDevicePanel(
                                palette,
                                isTl,
                                haptics,
                              ),
                              AiEngineMode.cloud => _buildCloudPanel(
                                palette,
                                isTl,
                                haptics,
                              ),
                            },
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
      ),
    );
  }

  /// Panel A: Offline Rules Engine — clean verification of active local modules.
  Widget _buildOfflinePanel(AppPalette palette, bool isTl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialSectionHeader(
          title: isTl ? 'AKTIBONG OFFLINE PIPELINE' : 'ACTIVE OFFLINE PIPELINE',
          leadingIcon: 'shield-check',
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
        ),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _PipelineStatusRow(
                iconName: 'text-scan-ai',
                title: isTl ? 'PH Scam Rules Engine' : 'PH Scam Rules Engine',
                subtitle: isTl
                    ? 'GCash, Maya, bangko, parcel, OTP & pekeng trabaho'
                    : 'GCash, Maya, bank, parcel, OTP & job scam patterns',
                statusLabel: 'Active',
              ),
              Divider(height: 1, indent: 56, color: palette.line),
              _PipelineStatusRow(
                iconName: 'link',
                title: 'Offline Link X-Ray',
                subtitle: isTl
                    ? 'Sinusuri ang lookalike domains nang hindi nagbubukas ng browser'
                    : 'Inspects phishing domains without ever opening a browser',
                statusLabel: 'Active',
              ),
              Divider(height: 1, indent: 56, color: palette.line),
              _PipelineStatusRow(
                iconName: 'scan-face',
                title: isTl
                    ? 'Face Deepfake Detector'
                    : 'Face Deepfake Detector',
                subtitle: isTl
                    ? 'On-device LiteRT neural face check sa mga larawan at tawag'
                    : 'On-device LiteRT neural check for attached photos & calls',
                statusLabel: 'Active',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SurfaceCard(
          padding: const EdgeInsets.all(14),
          color: palette.surfaceMuted,
          noBorder: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: PixelIcon('info', size: 16, color: palette.muted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isTl
                      ? 'Gusto mo ng malayang AI chat o magbasa ng GCash receipt screenshots? Piliin ang On-Device AI (pribado) o Cloud Gemini sa itaas.'
                      : 'Want open-ended chat or full screenshot reading? Switch to On-Device AI (private) or Cloud Gemini above.',
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.muted,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Panel B: On-Device AI Brains — installed section + filtered library + optional HF token.
  Widget _buildOnDevicePanel(AppPalette palette, bool isTl, bool haptics) {
    final installedSpecs = kGuardiaLocalModels
        .where((m) => _downloaded.contains(m.id))
        .toList(growable: false);

    final filteredSpecs = kGuardiaLocalModels
        .where((spec) {
          return switch (_brainFilter) {
            _BrainLibraryFilter.all => true,
            _BrainLibraryFilter.text => !spec.supportsVision,
            _BrainLibraryFilter.vision => spec.supportsVision,
          };
        })
        .toList(growable: false);

    final totalInstalledBytes = installedSpecs.fold<int>(
      0,
      (sum, m) => sum + m.sizeBytes,
    );
    final installedSizeGb = (totalInstalledBytes / (1024 * 1024 * 1024))
        .toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Installed Brains Quick Summary (only when >= 1 installed)
        if (installedSpecs.isNotEmpty) ...[
          EditorialSectionHeader(
            title: isTl
                ? 'NAKA-INSTALL ($installedSizeGb GB)'
                : 'INSTALLED ($installedSizeGb GB)',
            leadingIcon: 'check-circle',
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          ),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < installedSpecs.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, indent: 16, color: palette.line),
                  _buildInstalledBrainRow(installedSpecs[i], palette, isTl),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Model Library Header + Clean All / Text / Vision Filter
        EditorialSectionHeader(
          title: isTl
              ? 'MODEL LIBRARY (LITERT-LM)'
              : 'MODEL LIBRARY (LITERT-LM)',
          leadingIcon: 'download',
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
        ),
        GuardiaSegmentedControl<_BrainLibraryFilter>(
          selected: _brainFilter,
          hapticsEnabled: haptics,
          onChanged: (f) => setState(() => _brainFilter = f),
          segments: [
            GuardiaSegment(
              value: _BrainLibraryFilter.all,
              label: isTl ? 'Lahat' : 'All',
              badgeCount: kGuardiaLocalModels.length,
            ),
            GuardiaSegment(
              value: _BrainLibraryFilter.text,
              label: 'Text',
              badgeCount: kGuardiaLocalModels
                  .where((m) => !m.supportsVision)
                  .length,
            ),
            GuardiaSegment(
              value: _BrainLibraryFilter.vision,
              label: 'Vision',
              badgeCount: kGuardiaLocalModels
                  .where((m) => m.supportsVision)
                  .length,
            ),
          ],
        ),
        const SizedBox(height: 12),

        for (var i = 0; i < filteredSpecs.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _buildLibraryModelCard(filteredSpecs[i], palette, isTl),
        ],
        const SizedBox(height: 14),

        // Optional Hugging Face Token (clean collapsible row)
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () =>
                    setState(() => _hfSectionExpanded = !_hfSectionExpanded),
                borderRadius: AppRadius.borderLg,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      TintedIconBadge(
                        iconName: 'key',
                        size: 34,
                        iconSize: 16,
                        tone: _draft.hasHfToken
                            ? GuardiaTone.success
                            : GuardiaTone.neutral,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hugging Face Token',
                              style: AppTypography.label.copyWith(
                                fontSize: 14,
                                color: palette.ink,
                              ),
                            ),
                            Text(
                              _draft.hasHfToken
                                  ? (isTl
                                        ? 'Naka-save · Para sa Lighter (Gemma 3 1B)'
                                        : 'Saved · Only needed for Lighter (Gemma 3 1B)')
                                  : (isTl
                                        ? 'Opsyonal · Para lang sa Lighter (Gemma 3 1B)'
                                        : 'Optional · Only needed for Lighter (Gemma 3 1B)'),
                              style: AppTypography.meta.copyWith(
                                fontSize: 12,
                                color: palette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Transform.rotate(
                        angle: _hfSectionExpanded ? 3.14159 : 0,
                        child: PixelIcon(
                          'chevron-down',
                          size: 15,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_hfSectionExpanded) ...[
                Divider(height: 1, color: palette.line),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isTl
                            ? 'Hindi kailangan ng token para sa Balanced, Higher, at Higher+.'
                            : 'Balanced, Higher, and Higher+ are public and need no token.',
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _hfTokenCtrl,
                        obscureText: _obscureHfToken,
                        enableSuggestions: false,
                        autocorrect: false,
                        style: AppTypography.monoSmall.copyWith(
                          color: palette.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: 'hf_...',
                          filled: true,
                          fillColor: palette.canvas,
                          isDense: true,
                          suffixIcon: IconButton(
                            tooltip: _obscureHfToken ? 'Show' : 'Hide',
                            onPressed: () => setState(
                              () => _obscureHfToken = !_obscureHfToken,
                            ),
                            icon: PixelIcon(
                              'eye',
                              size: 17,
                              color: palette.muted,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: PrimaryButton(
                              label: isTl ? 'I-save ang Token' : 'Save Token',
                              minHeight: 42,
                              onPressed: () {
                                _apply(
                                  _draft.copyWith(
                                    hfToken: _hfTokenCtrl.text.trim(),
                                  ),
                                );
                                FocusScope.of(context).unfocus();
                                _showToast(
                                  isTl
                                      ? 'Na-save ang HF token.'
                                      : 'HF token saved.',
                                );
                              },
                            ),
                          ),
                          if (_draft.hasHfToken) ...[
                            const SizedBox(width: 8),
                            SecondaryButton(
                              label: isTl ? 'Burahin' : 'Clear',
                              fullWidth: false,
                              minHeight: 42,
                              onPressed: _confirmClearHfToken,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildComputeCard(palette, isTl, haptics),
        const SizedBox(height: 14),
        _buildResponseStyleCard(palette, isTl, haptics),
      ],
    );
  }

  Widget _buildInstalledBrainRow(
    LocalLlmModelSpec spec,
    AppPalette palette,
    bool isTl,
  ) {
    final isActive =
        _draft.engineMode == AiEngineMode.local &&
        _draft.activeModelId == spec.id;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackControls = textScale >= 1.5;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${spec.name} · ${spec.modelFamily}',
          maxLines: stackControls ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.label.copyWith(fontSize: 14, color: palette.ink),
        ),
        Text(
          '${spec.sizeLabel} · ${spec.supportsVision ? (isTl ? 'Text at Vision' : 'Text & Vision') : (isTl ? 'Text lang' : 'Text only')}',
          style: AppTypography.meta.copyWith(
            fontSize: 12,
            color: palette.muted,
          ),
        ),
      ],
    );

    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isActive)
          _StatusChip(
            label: isTl ? 'Aktibo' : 'Active',
            tone: GuardiaTone.success,
          )
        else
          SecondaryButton(
            label: isTl ? 'Gamitin' : 'Use',
            fullWidth: false,
            minHeight: 36,
            onPressed: _modelRamBusy
                ? null
                : () => _apply(
                    _draft.copyWith(
                      engineMode: AiEngineMode.local,
                      activeModelId: spec.id,
                    ),
                  ),
          ),
        IconButton(
          tooltip: isTl ? 'Burahin' : 'Delete',
          onPressed: _modelRamBusy ? null : () => _deleteModel(spec),
          icon: PixelIcon(
            'trash',
            size: 17,
            color: _modelRamBusy ? palette.disabledInk : palette.riskHigh,
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: stackControls
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TintedIconBadge(
                      iconName: 'cpu',
                      size: 38,
                      iconSize: 18,
                      tone: isActive
                          ? GuardiaTone.success
                          : GuardiaTone.neutral,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: infoColumn),
                  ],
                ),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: controls),
              ],
            )
          : Row(
              children: [
                TintedIconBadge(
                  iconName: 'cpu',
                  size: 38,
                  iconSize: 18,
                  tone: isActive ? GuardiaTone.success : GuardiaTone.neutral,
                ),
                const SizedBox(width: 12),
                Expanded(child: infoColumn),
                const SizedBox(width: 8),
                controls,
              ],
            ),
    );
  }

  Widget _buildLibraryModelCard(
    LocalLlmModelSpec spec,
    AppPalette palette,
    bool isTl,
  ) {
    final dl = _activeDownload.value;
    final isDownloaded = _downloaded.contains(spec.id);
    final isActive =
        isDownloaded &&
        _draft.engineMode == AiEngineMode.local &&
        _draft.activeModelId == spec.id;
    final isDownloading = dl.modelId == spec.id;
    final compat = _modelManager.checkCompatibility(spec, _deviceInfo);

    final bool hasRamWarning = compat.warning.isNotEmpty;
    final String ramPillText = hasRamWarning
        ? (isTl
              ? 'Kailangan ${spec.minRamGb} GB+ RAM'
              : 'Recommends ${spec.minRamGb} GB+ RAM')
        : (isTl
              ? 'Kasya sa RAM (${spec.minRamGb} GB+)'
              : 'Fits device (${spec.minRamGb} GB+ RAM)');

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      borderColor: isActive ? palette.brand : null,
      borderWidth: isActive ? 1.5 : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Tier Name + Real Architecture + File Size
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.name,
                      style: AppTypography.title.copyWith(
                        fontSize: 15.5,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${spec.modelFamily} · ${spec.license}',
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  spec.sizeLabel,
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Row 2: Scannable Capability & Compatibility Chips
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _StatusChip(
                label: spec.supportsVision ? 'Text & Vision' : 'Text only',
                tone: spec.supportsVision
                    ? GuardiaTone.brand
                    : GuardiaTone.neutral,
              ),
              if (spec.recommended)
                _StatusChip(
                  label: isTl ? 'Rekomendado' : 'Recommended',
                  tone: GuardiaTone.brand,
                ),
              _StatusChip(
                label: ramPillText,
                tone: hasRamWarning ? GuardiaTone.warning : GuardiaTone.success,
              ),
              if (isActive)
                _StatusChip(
                  label: isTl ? 'Aktibo' : 'Active',
                  tone: GuardiaTone.brand,
                ),
              if (_loadedModelId == spec.id)
                _StatusChip(
                  label: isTl ? 'Naka-load sa RAM' : 'In RAM',
                  tone: GuardiaTone.success,
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Row 3: Concise Description
          Text(
            spec.description,
            style: AppTypography.meta.copyWith(
              fontSize: 12.5,
              color: palette.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),

          // Row 4: Action Bar
          if (isDownloading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: dl.fraction > 0 ? dl.fraction : null,
                minHeight: 6,
                color: palette.brand,
                backgroundColor: palette.surfaceMuted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${(dl.fraction * 100).round()}% · ${spec.sizeLabel}',
                  style: AppTypography.meta.copyWith(
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _cancelDownload,
                  child: Text(
                    isTl ? 'Kanselahin' : 'Cancel',
                    style: AppTypography.label.copyWith(
                      color: palette.riskHigh,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (isDownloaded)
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: _ramBusySpecId == spec.id
                        ? (isTl ? 'Pinoproseso...' : 'Working...')
                        : (_loadedModelId == spec.id
                              ? (isTl ? 'I-unload sa RAM' : 'Unload from RAM')
                              : (isTl ? 'I-load sa RAM' : 'Load to RAM')),
                    minHeight: 42,
                    isLoading: _ramBusySpecId == spec.id,
                    onPressed: _modelRamBusy
                        ? null
                        : () => _toggleModelRam(spec),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: isTl ? 'Burahin ang file' : 'Delete brain',
                  onPressed: _modelRamBusy ? null : () => _deleteModel(spec),
                  icon: PixelIcon(
                    'trash',
                    size: 18,
                    color: _modelRamBusy
                        ? palette.disabledInk
                        : palette.riskHigh,
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label:
                        '${isTl ? 'I-download' : 'Download'} (${spec.sizeLabel})',
                    leadingIcon: 'download',
                    minHeight: 42,
                    onPressed: (!compat.canRun || dl.modelId != null)
                        ? null
                        : () => _startDownload(spec),
                  ),
                ),
                ListenableBuilder(
                  listenable: ProEntitlement.instance,
                  builder: (context, _) => ProEntitlement.instance.isPro
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Tooltip(
                            message: isTl
                                ? 'Guardia Lifetime feature'
                                : 'Guardia Lifetime feature',
                            child: PixelIcon(
                              'lock',
                              size: 15,
                              color: palette.muted,
                            ),
                          ),
                        ),
                ),
                IconButton(
                  tooltip: 'Model card & license',
                  onPressed: () =>
                      widget.androidBridge.openExternalUrl(spec.licenseUrl),
                  icon: PixelIcon(
                    'external-link',
                    size: 17,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Panel C: Cloud Gemini BYOK Setup — clean, focused, zero clutter.
  Widget _buildCloudPanel(AppPalette palette, bool isTl, bool haptics) {
    final isReady = _draft.hasGeminiKey && _draft.cloudConsentAccepted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialSectionHeader(
          title: isTl ? 'CLOUD GEMINI SETUP' : 'CLOUD GEMINI SETUP',
          leadingIcon: 'cloud',
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status Header + Get Key Link
              Row(
                children: [
                  _StatusChip(
                    label: isReady
                        ? (isTl ? 'Handa ang Key' : 'Key Ready')
                        : (!_draft.hasGeminiKey
                              ? (isTl ? 'Kailangan API Key' : 'API Key Needed')
                              : (isTl
                                    ? 'Pahintulot Kailangan'
                                    : 'Consent Needed')),
                    tone: isReady ? GuardiaTone.success : GuardiaTone.warning,
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => widget.androidBridge.openExternalUrl(
                      'https://aistudio.google.com/apikey',
                    ),
                    borderRadius: AppRadius.borderPill,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isTl ? 'Libreng Key' : 'Get free key',
                            style: AppTypography.label.copyWith(
                              fontSize: 12.5,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(width: 4),
                          PixelIcon(
                            'external-link',
                            size: 13,
                            color: palette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Privacy Consent Switch
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.canvas,
                  borderRadius: AppRadius.borderMd,
                  border: Border.all(color: palette.line, width: 0.75),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTl
                                ? 'Payagan ang Cloud Gemini'
                                : 'Allow Cloud Gemini',
                            style: AppTypography.label.copyWith(
                              fontSize: 13.5,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isTl
                                ? 'Ipinapadala lang ang chat at larawan kapag naka-Cloud mode.'
                                : 'Sends prompts & images to Google ONLY while Cloud mode is active.',
                            style: AppTypography.meta.copyWith(
                              fontSize: 12,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch.adaptive(
                      value: _draft.cloudConsentAccepted,
                      onChanged: (v) => _apply(
                        _draft.copyWith(
                          cloudConsentAccepted: v,
                          engineMode:
                              (v &&
                                  _draft.hasGeminiKey &&
                                  _selectedPanel == AiEngineMode.cloud)
                              ? AiEngineMode.cloud
                              : _draft.engineMode,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // API Key Field with Eye Toggle + Paste
              TextField(
                controller: _geminiKeyCtrl,
                obscureText: _obscureGeminiKey,
                enableSuggestions: false,
                autocorrect: false,
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 14,
                  color: palette.ink,
                ),
                decoration: InputDecoration(
                  labelText: 'Gemini API Key',
                  hintText: 'AIza...',
                  filled: true,
                  fillColor: palette.canvas,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: isTl ? 'I-paste' : 'Paste',
                        onPressed: _pasteGeminiKey,
                        icon: PixelIcon(
                          'clipboard-paste',
                          size: 17,
                          color: palette.muted,
                        ),
                      ),
                      IconButton(
                        tooltip: _obscureGeminiKey ? 'Show' : 'Hide',
                        onPressed: () => setState(
                          () => _obscureGeminiKey = !_obscureGeminiKey,
                        ),
                        icon: PixelIcon('eye', size: 17, color: palette.muted),
                      ),
                    ],
                  ),
                  border: OutlineInputBorder(borderRadius: AppRadius.borderMd),
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: isTl ? 'I-save ang Key' : 'Save API Key',
                      minHeight: 46,
                      onPressed: () {
                        final key = _geminiKeyCtrl.text.trim();
                        if (key.isEmpty) {
                          _showToast(
                            isTl
                                ? 'Walang nilagay na key.'
                                : 'Enter an API key first.',
                          );
                          return;
                        }
                        _apply(
                          _draft.copyWith(
                            geminiApiKey: key,
                            engineMode:
                                (_draft.cloudConsentAccepted &&
                                    _selectedPanel == AiEngineMode.cloud)
                                ? AiEngineMode.cloud
                                : _draft.engineMode,
                          ),
                        );
                        FocusScope.of(context).unfocus();
                        if (!_draft.cloudConsentAccepted) {
                          _showToast(
                            isTl
                                ? 'Na-save ang key. I-on ang "Payagan ang Cloud Gemini" para ma-activate ang Cloud mode.'
                                : 'API key saved locally. Toggle "Allow Cloud Gemini" above to activate Cloud mode.',
                          );
                        } else {
                          _showToast(
                            isTl
                                ? 'Na-save ang Gemini API key.'
                                : 'Gemini API key saved locally.',
                          );
                        }
                      },
                    ),
                  ),
                  if (_draft.hasGeminiKey) ...[
                    const SizedBox(width: 8),
                    SecondaryButton(
                      label: isTl ? 'Burahin' : 'Clear',
                      fullWidth: false,
                      minHeight: 46,
                      onPressed: _confirmClearGeminiKey,
                    ),
                  ],
                ],
              ),
              if (_draft.hasGeminiKey && !_draft.cloudConsentAccepted) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: palette.riskMediumTint,
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(
                      color: palette.riskMediumBorder,
                      width: 0.75,
                    ),
                  ),
                  child: Text(
                    isTl
                        ? 'Naka-save na ang key mo. I-on ang "Payagan ang Cloud Gemini" sa itaas para ma-activate ang Cloud mode.'
                        : 'Your API key is saved locally. Toggle "Allow Cloud Gemini" above to activate Cloud mode.',
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: palette.ink,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Divider(height: 1, color: palette.line),
              const SizedBox(height: 10),
              Text(
                isTl
                    ? 'Live SSE streaming · Auto-fallback: gemini-2.5-flash → 2.5-flash-lite → 2.0-flash → 2.0-flash-lite'
                    : 'Live SSE streaming · Auto-fallback: gemini-2.5-flash → 2.5-flash-lite → 2.0-flash → 2.0-flash-lite',
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 11,
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildResponseStyleCard(palette, isTl, haptics),
      ],
    );
  }

  /// On-Device only: LiteRT compute backend + hardware diagnostics.
  Widget _buildComputeCard(AppPalette palette, bool isTl, bool haptics) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialSectionHeader(
          title: isTl ? 'PERFORMANCE' : 'PERFORMANCE',
          leadingIcon: 'zap',
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isTl
                    ? 'Compute Accelerator (On-Device)'
                    : 'Compute Accelerator (On-Device)',
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 8),
              GuardiaSegmentedControl<AiComputeBackend>(
                selected: _draft.backend,
                hapticsEnabled: haptics,
                onChanged: (b) => _apply(_draft.copyWith(backend: b)),
                segments: const [
                  GuardiaSegment(value: AiComputeBackend.auto, label: 'Auto'),
                  GuardiaSegment(value: AiComputeBackend.cpu, label: 'CPU'),
                  GuardiaSegment(value: AiComputeBackend.gpu, label: 'GPU'),
                  GuardiaSegment(value: AiComputeBackend.npu, label: 'NPU'),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isTl
                    ? 'Pinipili ng Auto ang CPU para sa matatag at ligtas na compatibility sa lahat ng Android device.'
                    : 'Auto selects CPU for rock-solid compatibility across Android devices.',
                style: AppTypography.meta.copyWith(
                  fontSize: 12,
                  color: palette.muted,
                ),
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: palette.line),
              const SizedBox(height: 10),
              Text(
                'Hardware: ${_deviceInfo.cpuCores} cores · '
                '${_deviceInfo.totalRamGb > 0 ? '${_deviceInfo.totalRamGb.toStringAsFixed(1)} GB RAM' : 'RAM N/A'} · '
                '${_deviceInfo.availableDiskGb > 0 ? '${_deviceInfo.availableDiskGb.toStringAsFixed(1)} GB free' : 'Disk N/A'} · LiteRT-LM',
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 11,
                  color: palette.muted,
                ),
              ),
              if (_loadedModelId != null) ...[
                const SizedBox(height: 10),
                SecondaryButton(
                  label: isTl ? 'I-unload ang Model sa RAM' : 'Unload from RAM',
                  minHeight: 40,
                  onPressed: _modelRamBusy ? null : _unloadLocalModelFromRam,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Shared by On-Device and Cloud panels: response temperature presets + slider.
  Widget _buildResponseStyleCard(AppPalette palette, bool isTl, bool haptics) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialSectionHeader(
          title: isTl ? 'ESTILO NG SAGOT' : 'RESPONSE STYLE',
          leadingIcon: 'sliders',
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isTl ? 'Estilo ng Sagot' : 'Response Style',
                      style: AppTypography.label.copyWith(
                        fontSize: 13.5,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  Text(
                    'Temp ${_draft.temperature.toStringAsFixed(2)}',
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 12,
                      color: palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in [
                    (isTl ? 'Eksakto · 0.2' : 'Strict · 0.2', 0.2),
                    (isTl ? 'Balanse · 0.4' : 'Balanced · 0.4', 0.4),
                    (isTl ? 'Detalyado · 0.7' : 'Detailed · 0.7', 0.7),
                  ])
                    _PresetPill(
                      label: preset.$1,
                      selected: (_draft.temperature - preset.$2).abs() < 0.06,
                      hapticsEnabled: haptics,
                      onTap: () =>
                          _apply(_draft.copyWith(temperature: preset.$2)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Slider(
                value: _draft.temperature.clamp(0.0, 1.2),
                min: 0.0,
                max: 1.2,
                divisions: 12,
                activeColor: palette.brand,
                onChanged: (v) => _apply(
                  _draft.copyWith(
                    temperature: double.parse(v.toStringAsFixed(2)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TelemetryCell extends StatelessWidget {
  const _TelemetryCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.eyebrow.copyWith(
            fontSize: 9.5,
            letterSpacing: 0.9,
            color: GuardiaHeroCanopy.inkMuted,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.label.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: GuardiaHeroCanopy.ink,
          ),
        ),
      ],
    );
  }
}

class _CanopyDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: GuardiaHeroCanopy.glassBorder,
    );
  }
}

class _EngineOptionTile extends StatelessWidget {
  const _EngineOptionTile({
    required this.meta,
    required this.selected,
    required this.onTap,
  });

  final ({
    String icon,
    String title,
    String subtitle,
    String badge,
    GuardiaTone badgeTone,
  })
  meta;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? palette.brand.withValues(alpha: palette.isDark ? 0.14 : 0.05)
            : palette.surfaceMuted.withValues(alpha: 0.5),
        borderRadius: AppRadius.borderLg,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.borderLg,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selected ? palette.brand : palette.surface,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    meta.icon,
                    size: 18,
                    color: selected ? palette.onBrand : palette.ink,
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
                            meta.title,
                            style: AppTypography.label.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.ink,
                            ),
                          ),
                          _StatusChip(label: meta.badge, tone: meta.badgeTone),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: palette.muted,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (selected)
                  PixelIcon('check', size: 18, color: palette.brand)
                else
                  PixelIcon('chevron-right', size: 16, color: palette.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PipelineStatusRow extends StatelessWidget {
  const _PipelineStatusRow({
    required this.iconName,
    required this.title,
    required this.subtitle,
    required this.statusLabel,
  });

  final String iconName;
  final String title;
  final String subtitle;
  final String statusLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          TintedIconBadge(
            iconName: iconName,
            size: 36,
            iconSize: 17,
            tone: GuardiaTone.neutral,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.label.copyWith(
                    fontSize: 14,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StatusChip(label: statusLabel, tone: GuardiaTone.success),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.tone});

  final String label;
  final GuardiaTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (Color fg, Color bg) = switch (tone) {
      GuardiaTone.success => (palette.riskLow, palette.riskLowTint),
      GuardiaTone.warning => (palette.riskMedium, palette.riskMediumTint),
      GuardiaTone.danger => (palette.riskHigh, palette.riskHighTint),
      GuardiaTone.brand => (palette.ink, palette.brandTint),
      GuardiaTone.neutral => (palette.muted, palette.surfaceMuted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppTypography.meta.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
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
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.brand : palette.canvas,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: selected ? palette.brand : palette.line,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.label.copyWith(
            fontSize: 12.5,
            color: selected ? palette.onBrand : palette.ink,
          ),
        ),
      ),
    );
  }
}
