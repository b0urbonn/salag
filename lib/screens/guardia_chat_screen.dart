import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ai/guardia_ai_models.dart';
import '../core/ai/guardia_chat_engine.dart';
import '../core/ai/local_model_manager.dart';
import '../core/data/app_changelog.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/link_xray.dart';
import '../core/rules/scam_analyzer.dart';
import '../core/storage/local_store.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/engine_selector.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';
import 'guardia_engine_screen.dart';
import 'pro_paywall_screen.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Unified **Scam Check** screen combining instant offline Text & Link X-Ray
/// scanning, Deepfake photo inspection, and Offline / On-Device / Cloud AI
/// conversation in one clean, zero-redundancy flow.
class GuardiaChatScreen extends StatefulWidget {
  const GuardiaChatScreen({
    super.key,
    required this.settings,
    required this.aiConfig,
    required this.onUpdateAiConfig,
    required this.store,
    required this.androidBridge,
    required this.analyzer,
    required this.onOpenAnalysisResult,
    this.onSaveAnalysis,
    this.onOpenFullScan,
    this.onOpenSettings,
    this.pendingForward,
    this.onConsumeForward,
    this.modelManager,
    this.aiConfigListenable,
    this.downloadState,
    this.downloadedModelsRevision,
    this.onStartDownload,
    this.onCancelDownload,
    this.onDeleteModel,
  });

  final AppSettings settings;
  final GuardiaAiConfig aiConfig;
  final ValueListenable<GuardiaAiConfig>? aiConfigListenable;
  final ValueChanged<GuardiaAiConfig> onUpdateAiConfig;
  final LocalStore store;
  final AndroidBridge androidBridge;
  final ScamAnalyzer? analyzer;
  final ValueChanged<AnalysisResult> onOpenAnalysisResult;
  final ValueChanged<AnalysisResult>? onSaveAnalysis;
  final ValueChanged<String>? onOpenFullScan;
  final VoidCallback? onOpenSettings;
  final GuardiaChatForward? pendingForward;
  final VoidCallback? onConsumeForward;
  final LocalModelManager? modelManager;
  final ValueListenable<({String? modelId, double fraction})>? downloadState;
  final ValueListenable<int>? downloadedModelsRevision;
  final Future<void> Function(LocalLlmModelSpec)? onStartDownload;
  final VoidCallback? onCancelDownload;
  final Future<void> Function(LocalLlmModelSpec spec)? onDeleteModel;

  @override
  State<GuardiaChatScreen> createState() => _GuardiaChatScreenState();
}

class _GuardiaChatScreenState extends State<GuardiaChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final LocalModelManager _modelManager;
  late final GuardiaChatEngine _chatEngine;

  List<GuardiaChatMessage> _messages = const [];
  List<String> _downloadedModelIds = const [];
  LlmDeviceInfo _deviceInfo = const LlmDeviceInfo();

  // Multi-conversation sidebar state
  List<GuardiaChatConversation> _conversations = const [];
  String _activeConvId = '';
  String? _loadedModelId;
  bool _modelRamBusy = false;
  String? _busyModelId;
  late final ValueNotifier<EngineRamState> _ramState;
  Future<void> _persistChain = Future<void>.value();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String? _pendingImagePath;
  bool _isGenerating = false;
  bool _isModelLoading = false;
  String _streamingBuffer = '';
  String? _lastHandledForwardId;

  // Active brain download state (uses app-scoped shared notifier when provided)
  ValueNotifier<({String? modelId, double fraction})>? _ownedDownloadState;
  ModelDownloadTask? _activeDownloadTask;

  ValueListenable<({String? modelId, double fraction})>
  get _effectiveDownloadState => widget.downloadState ?? _ownedDownloadState!;

  @override
  void initState() {
    super.initState();
    _modelManager = widget.modelManager ?? LocalModelManager();
    _ramState = ValueNotifier((
      loadedId: null,
      busy: false,
      busyId: null,
      activeId: widget.aiConfig.activeModelId,
      activeMode: widget.aiConfig.engineMode,
    ));
    if (widget.downloadState == null) {
      _ownedDownloadState = ValueNotifier((modelId: null, fraction: 0.0));
    }
    widget.downloadedModelsRevision?.addListener(_onDownloadedModelsRevision);
    _chatEngine = GuardiaChatEngine(
      androidBridge: widget.androidBridge,
      modelManager: _modelManager,
    );
    unawaited(_bootstrap());
  }

  void _syncRamState({String? activeId, AiEngineMode? activeMode}) {
    _ramState.value = (
      loadedId: _loadedModelId,
      busy: _modelRamBusy,
      busyId: _busyModelId,
      activeId: activeId ?? widget.aiConfig.activeModelId,
      activeMode: activeMode ?? widget.aiConfig.engineMode,
    );
  }

  void _onDownloadedModelsRevision() {
    unawaited(_refreshDownloadedModels());
  }

  Future<void> _bootstrap() async {
    final convs = await widget.store.loadChatConversations();
    if (!mounted) return;
    final String activeId;
    final List<GuardiaChatMessage> history;
    if (convs.isEmpty) {
      activeId = _newConvId();
      history = const [];
    } else {
      activeId = convs.first.id;
      history = convs.first.messages;
    }
    setState(() {
      _conversations = convs;
      _activeConvId = activeId;
      _messages = List<GuardiaChatMessage>.of(history);
    });
    _handlePendingForwardIfAny();
    _scrollToBottom(jump: true);

    unawaited(
      _modelManager.listDownloadedModelIds().then((ids) {
        if (!mounted) return;
        setState(() => _downloadedModelIds = ids);
        unawaited(_refreshModelRamState());
      }),
    );
    unawaited(
      widget.androidBridge.llmGetDeviceInfo().then((info) {
        if (!mounted) return;
        setState(() => _deviceInfo = info);
      }),
    );
  }

  String _newConvId() => 'conv_${DateTime.now().microsecondsSinceEpoch}';

  /// Persists the active conversation into the recents list (empty chats are
  /// dropped by the store upsert), serialized so rapid back-to-back saves
  /// cannot overwrite newer turns.
  Future<void> _persistActiveConversation() {
    if (_activeConvId.isEmpty) return Future<void>.value();
    final conv = GuardiaChatConversation(
      id: _activeConvId,
      title: LocalStore.chatConversationTitle(_messages),
      updatedAt: DateTime.now(),
      messages: List<GuardiaChatMessage>.of(_messages),
    );
    final nextSave = _persistChain.then((_) async {
      final next = await widget.store.upsertChatConversation(conv);
      if (!mounted) return;
      setState(() => _conversations = next);
    });
    _persistChain = nextSave.catchError((_) {});
    return nextSave;
  }

  Future<void> _startNewChat() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    await _persistActiveConversation();
    if (!mounted) return;
    setState(() {
      _activeConvId = _newConvId();
      _messages = const [];
      _streamingBuffer = '';
      _pendingImagePath = null;
      _inputController.clear();
    });
    _scrollToBottom(jump: true);
    unawaited(widget.androidBridge.llmResetConversation());
    _scaffoldKey.currentState?.closeDrawer();
  }

  Future<void> _openConversation(String id) async {
    if (id == _activeConvId) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    await _persistActiveConversation();
    final conv = _conversations.where((c) => c.id == id).firstOrNull;
    if (conv == null || !mounted) return;
    setState(() {
      _activeConvId = id;
      _messages = List<GuardiaChatMessage>.of(conv.messages);
      _streamingBuffer = '';
      _pendingImagePath = null;
      _inputController.clear();
    });
    _scrollToBottom(jump: true);
    unawaited(widget.androidBridge.llmResetConversation());
    _scaffoldKey.currentState?.closeDrawer();
  }

  Future<void> _deleteConversation(String id) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final ok = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang chat?' : 'Delete this chat?',
      message: isTl
          ? 'Mabubura ang conversation na ito sa iyong device.'
          : 'This removes the conversation from your device.',
      confirmLabel: isTl ? 'Burahin' : 'Delete',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final wasActive = id == _activeConvId;
    await widget.store.deleteChatConversation(id);
    if (!mounted) return;
    setState(() {
      _conversations = _conversations
          .where((c) => c.id != id)
          .toList(growable: false);
      if (wasActive) {
        _activeConvId = _newConvId();
        _messages = const [];
        _streamingBuffer = '';
      }
    });
    if (wasActive) {
      unawaited(widget.androidBridge.llmResetConversation());
    }
  }

  Future<void> _refreshModelRamState() async {
    final loadedPath = await widget.androidBridge.llmGetLoadedModelPath();
    String? loadedId;
    if (loadedPath != null) {
      for (final spec in kGuardiaLocalModels) {
        if (!_downloadedModelIds.contains(spec.id)) continue;
        try {
          if (await _modelManager.getModelPath(spec) == loadedPath) {
            loadedId = spec.id;
            break;
          }
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() => _loadedModelId = loadedId);
    _syncRamState();
  }

  /// Loads [modelId] into RAM as the active on-device brain, or unloads it
  /// when it is the model already in RAM. Loading a different brain while
  /// another is resident asks for confirmation first.
  Future<void> _toggleModelInRam(String modelId) async {
    if (_modelRamBusy || _isGenerating) return;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final spec = findLocalModelSpec(modelId);
    if (spec == null || !_downloadedModelIds.contains(spec.id)) {
      _showToast(
        isTl
            ? 'Wala pang na-download na on-device brain.'
            : 'No on-device brain downloaded yet.',
      );
      return;
    }
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    var nextActiveId = widget.aiConfig.activeModelId;
    var nextActiveMode = widget.aiConfig.engineMode;
    setState(() => _modelRamBusy = true);
    _syncRamState(activeId: nextActiveId, activeMode: nextActiveMode);
    try {
      if (_loadedModelId == spec.id) {
        setState(() => _busyModelId = spec.id);
        _syncRamState(activeId: nextActiveId, activeMode: nextActiveMode);
        await _chatEngine.unloadLocalModel();
        if (!mounted) return;
        setState(() => _loadedModelId = null);
        _syncRamState(activeId: nextActiveId, activeMode: nextActiveMode);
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
      setState(() => _busyModelId = spec.id);
      _syncRamState(activeId: nextActiveId, activeMode: nextActiveMode);
      await _chatEngine.preloadLocalModel(
        spec: spec,
        preferredBackend: widget.aiConfig.backend,
      );
      if (!mounted) return;
      nextActiveId = spec.id;
      nextActiveMode = AiEngineMode.local;
      widget.onUpdateAiConfig(
        widget.aiConfig.copyWith(
          engineMode: AiEngineMode.local,
          activeModelId: spec.id,
        ),
      );
      setState(() => _loadedModelId = spec.id);
      _syncRamState(activeId: nextActiveId, activeMode: nextActiveMode);
      _showToast(
        isTl
            ? 'Naka-load na ang ${spec.name} sa RAM — handa na sa chat.'
            : '${spec.name} loaded into RAM — ready for chat.',
      );
    } catch (e) {
      await _refreshModelRamState();
      if (mounted) {
        _showToast(
          isTl ? 'Hindi ma-load ang model: $e' : 'Could not load model: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _modelRamBusy = false;
          _busyModelId = null;
        });
        _syncRamState(activeId: nextActiveId, activeMode: nextActiveMode);
      }
    }
  }

  @override
  void didUpdateWidget(covariant GuardiaChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.downloadedModelsRevision != widget.downloadedModelsRevision) {
      oldWidget.downloadedModelsRevision?.removeListener(
        _onDownloadedModelsRevision,
      );
      widget.downloadedModelsRevision?.addListener(_onDownloadedModelsRevision);
    }
    if (oldWidget.aiConfig != widget.aiConfig) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncRamState();
      });
      if (oldWidget.aiConfig.activeModelId != widget.aiConfig.activeModelId ||
          oldWidget.aiConfig.engineMode != widget.aiConfig.engineMode) {
        unawaited(_refreshDownloadedModels());
      } else {
        unawaited(_refreshModelRamState());
      }
    }
    if (widget.pendingForward != null &&
        widget.pendingForward!.id != _lastHandledForwardId) {
      _handlePendingForwardIfAny();
    }
  }

  void _handlePendingForwardIfAny() {
    final fwd = widget.pendingForward;
    if (fwd == null || fwd.id == _lastHandledForwardId) return;
    _lastHandledForwardId = fwd.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onConsumeForward?.call();
      if (fwd.autoSend) {
        unawaited(
          _sendMessage(
            overrideText: fwd.text,
            overrideImagePath: fwd.imagePath,
            precomputedAnalysis: fwd.precomputedAnalysis,
          ),
        );
      } else {
        setState(() {
          if (fwd.text != null && fwd.text!.trim().isNotEmpty) {
            _inputController.text = fwd.text!.trim();
          }
          if (fwd.imagePath != null && fwd.imagePath!.trim().isNotEmpty) {
            _pendingImagePath = fwd.imagePath!.trim();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    widget.downloadedModelsRevision?.removeListener(
      _onDownloadedModelsRevision,
    );
    _activeDownloadTask?.cancel();
    unawaited(_chatEngine.stopActiveGeneration());
    _ownedDownloadState?.dispose();
    _ramState.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (jump || MediaQuery.disableAnimationsOf(context)) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _refreshDownloadedModels() async {
    final ids = await _modelManager.listDownloadedModelIds();
    if (!mounted) return;
    setState(() => _downloadedModelIds = ids);
    await _refreshModelRamState();
  }

  Future<void> _pickImage() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final path = await widget.androidBridge.pickChatImage();
    if (!mounted || path == null || path.isEmpty) return;
    setState(() => _pendingImagePath = path);
  }

  void _handleEngineSelection(AiEngineMode mode, {String? modelId}) {
    final isTl = widget.settings.language == AppLanguage.taglish;
    if (mode == AiEngineMode.cloud &&
        (!widget.aiConfig.cloudConsentAccepted ||
            !widget.aiConfig.hasGeminiKey)) {
      _openEngineScreen(focusMode: AiEngineMode.cloud);
      return;
    }
    if (mode == AiEngineMode.local && _downloadedModelIds.isEmpty) {
      _openEngineScreen(focusMode: AiEngineMode.local);
      return;
    }

    final nextModelId =
        modelId ??
        (_downloadedModelIds.contains(widget.aiConfig.activeModelId)
            ? widget.aiConfig.activeModelId
            : (_downloadedModelIds.isNotEmpty
                  ? _downloadedModelIds.first
                  : widget.aiConfig.activeModelId));

    widget.onUpdateAiConfig(
      widget.aiConfig.copyWith(engineMode: mode, activeModelId: nextModelId),
    );

    final label = switch (mode) {
      AiEngineMode.offline => 'Offline',
      AiEngineMode.cloud => 'Cloud (Gemini)',
      AiEngineMode.local =>
        findLocalModelSpec(nextModelId)?.name ?? 'On-Device',
    };
    _showToast(isTl ? 'Ginagamit na: $label' : 'Switched engine to $label');
  }

  Future<void> _sendMessage({
    String? overrideText,
    String? overrideImagePath,
    AnalysisResult? precomputedAnalysis,
  }) async {
    if (_isGenerating) return;
    final text = (overrideText ?? _inputController.text).trim();
    final imagePath = overrideImagePath ?? _pendingImagePath;
    if (text.isEmpty && (imagePath == null || imagePath.isEmpty)) return;

    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();

    final isTl = widget.settings.language == AppLanguage.taglish;
    final userMsg = GuardiaChatMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: text.isNotEmpty
          ? text
          : (isTl ? 'Suriin ang larawang ito' : 'Analyze this image'),
      imagePath: imagePath,
      createdAt: DateTime.now(),
    );

    final priorHistory = List<GuardiaChatMessage>.of(_messages);
    setState(() {
      _messages = [..._messages, userMsg];
      _inputController.clear();
      _pendingImagePath = null;
      _isGenerating = true;
      _isModelLoading = false;
      _streamingBuffer = '';
    });
    unawaited(_persistActiveConversation());
    _scrollToBottom();

    final result = await _chatEngine.reply(
      prompt: text,
      config: widget.aiConfig,
      language: widget.settings.language,
      history: priorHistory,
      analyzer: widget.analyzer,
      precomputedAnalysis: precomputedAnalysis,
      imagePath: imagePath,
      onModelLoadingChanged: (isLoadingModel) {
        if (!mounted || _isModelLoading == isLoadingModel) return;
        setState(() => _isModelLoading = isLoadingModel);
      },
      onPartialToken: (partial) {
        if (!mounted) return;
        setState(() {
          _isModelLoading = false;
          _streamingBuffer = partial;
        });
        _scrollToBottom();
      },
    );

    if (!mounted) return;
    final botMsg = GuardiaChatMessage(
      id: 'b_${DateTime.now().microsecondsSinceEpoch}',
      isUser: false,
      text: result.text,
      engineTag: result.engineTag,
      analysis: result.analysis,
      isError: result.isError,
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages = [..._messages, botMsg];
      _isGenerating = false;
      _isModelLoading = false;
      _streamingBuffer = '';
      if (widget.aiConfig.engineMode == AiEngineMode.local && !result.isError) {
        _loadedModelId = widget.aiConfig.activeModelId;
        _syncRamState();
      }
    });
    if (result.analysis != null &&
        (result.analysis!.flags.isNotEmpty ||
            result.analysis!.detectedUrls.isNotEmpty)) {
      widget.onSaveAnalysis?.call(result.analysis!);
    }
    unawaited(_persistActiveConversation());
    _scrollToBottom();
  }

  Future<void> _stopGeneration() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    await _chatEngine.stopActiveGeneration();
  }

  Future<void> _confirmClearChat() async {
    if (_messages.isEmpty) return;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final ok = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang usapan?' : 'Clear chat history?',
      message: isTl
          ? 'Mabubura ang conversation na ito. Mananatili ang iba pang recent chats sa sidebar.'
          : 'This removes the current conversation. Other recent chats stay in the sidebar.',
      confirmLabel: isTl ? 'Burahin' : 'Clear',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await widget.store.deleteChatConversation(_activeConvId);
    unawaited(widget.androidBridge.clearChatImages());
    unawaited(widget.androidBridge.llmResetConversation());
    setState(() {
      _conversations = _conversations
          .where((c) => c.id != _activeConvId)
          .toList(growable: false);
      _activeConvId = _newConvId();
      _messages = const [];
    });
  }

  Future<void> _dialOrCopy(String number, String label) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final opened = await widget.androidBridge.openDialer(number);
    if (!mounted) return;
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: number));
      _showToast(
        isTl
            ? 'Hindi mabuksan ang dialer. Nakopya ang $number ($label).'
            : 'Could not open dialer. Copied $number ($label).',
      );
    }
  }

  String _buildRedactedScamSummary(
    AnalysisResult analysis, {
    required bool isTaglish,
  }) {
    final utcDate = DateTime.now().toUtc().toIso8601String().split('T').first;
    final buf = StringBuffer()
      ..writeln(
        'Guardia ${AppReleaseInfo.appVersionLabel} — Scam Incident Summary (Redacted · Zero PII)',
      )
      ..writeln('Date (UTC): $utcDate')
      ..writeln(
        'Risk Verdict: ${analysis.riskLevel.name.toUpperCase()} (${analysis.score}/100)',
      );
    if (analysis.detectedBrand != null && analysis.detectedBrand!.isNotEmpty) {
      buf.writeln('Mentioned Brand: ${analysis.detectedBrand}');
    }
    if (analysis.flags.isNotEmpty) {
      buf.writeln('Red Flags:');
      for (final f in analysis.flags.take(5)) {
        final label = f.safeCardLabel.trim().isNotEmpty
            ? f.safeCardLabel.trim()
            : f.title;
        buf.writeln('- $label');
      }
    }
    if (analysis.detectedUrls.isNotEmpty) {
      buf.writeln('Defanged Links (do not tap):');
      for (final u in analysis.detectedUrls.take(3)) {
        final x = LinkXray.inspect(u);
        buf.writeln(
          '- ${x.defangedHost} (${isTaglish ? x.verdictTaglish : x.verdictEn})',
        );
      }
    }
    buf.write(
      'Report to: CICC Hotline 1326 · NTC Anti-Spam 1682 · PNP-ACG (02) 8414-1560',
    );
    return buf.toString().trim();
  }

  Future<void> _showReportScamSheet(AnalysisResult analysis) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final haptics = widget.settings.hapticsEnabled;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final riskPalette = RiskPalette.of(analysis.riskLevel, palette);
        final riskLabel = isTl
            ? analysis.riskLevel.labelTaglish
            : switch (analysis.riskLevel) {
                RiskLevel.high => 'High scam risk',
                RiskLevel.medium => 'Looks suspicious',
                RiskLevel.low => 'Low scam signal',
              };

        return Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: palette.line, width: 1)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.paddingOf(sheetContext).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: riskPalette.tint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: riskPalette.border, width: 1),
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'shield-alert',
                        size: 20,
                        color: riskPalette.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTl
                                ? 'I-report ang Scam na Ito'
                                : 'Report This Scam',
                            style: AppTypography.h2.copyWith(
                              fontSize: 18,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$riskLabel · ${analysis.score}/100',
                            style: AppTypography.meta.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: riskPalette.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: isTl ? 'Isara' : 'Close',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: Icon(Icons.close, size: 20, color: palette.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _ReportSheetActionTile(
                  iconName: 'phone-call',
                  iconColor: palette.riskHigh,
                  iconTint: palette.riskHighTint,
                  title: isTl
                      ? 'Tawagan ang CICC Hotline (1326)'
                      : 'Call CICC Cybercrime Hotline (1326)',
                  subtitle: isTl
                      ? '24/7 opisyal na cybercrime hotline sa Pilipinas'
                      : '24/7 official Philippine cybercrime reporting hotline',
                  hapticsEnabled: haptics,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_dialOrCopy('1326', 'CICC Cybercrime Hotline'));
                  },
                ),
                const SizedBox(height: 10),
                _ReportSheetActionTile(
                  iconName: 'phone-call',
                  iconColor: palette.brand,
                  iconTint: palette.brandTint,
                  title: isTl
                      ? 'Tawagan ang NTC Anti-Spam (1682)'
                      : 'Call NTC Anti-Spam (1682)',
                  subtitle: isTl
                      ? 'I-report ang scam SMS, gambling links, at spoofed numbers'
                      : 'Report scam SMS, gambling blasts & spoofed numbers',
                  hapticsEnabled: haptics,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_dialOrCopy('1682', 'NTC Anti-Spam Hotline'));
                  },
                ),
                const SizedBox(height: 10),
                _ReportSheetActionTile(
                  iconName: 'share-2',
                  iconColor: palette.brand,
                  iconTint: palette.brandTint,
                  title: isTl
                      ? 'Buong Detalye at Family Warning Card'
                      : 'Full Breakdown & Family Warning Card',
                  subtitle: isTl
                      ? 'Tingnan ang Link X-Ray at mag-share ng zero-PII warning card'
                      : 'Inspect Link X-Ray and share a zero-PII warning card',
                  hapticsEnabled: haptics,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    widget.onOpenAnalysisResult(analysis);
                  },
                ),
                const SizedBox(height: 10),
                _ReportSheetActionTile(
                  iconName: 'clipboard-copy',
                  iconColor: palette.brand,
                  iconTint: palette.brandTint,
                  title: isTl
                      ? 'Kopyahin ang Redacted Summary'
                      : 'Copy Redacted Incident Summary',
                  subtitle: isTl
                      ? 'Walang personal data — handang i-paste sa CICC, NTC, o bangko'
                      : 'Zero-PII score, flags & defanged link for CICC, NTC, or bank chat',
                  hapticsEnabled: haptics,
                  onTap: () {
                    final summary = _buildRedactedScamSummary(
                      analysis,
                      isTaglish: isTl,
                    );
                    Clipboard.setData(ClipboardData(text: summary));
                    Navigator.of(sheetContext).pop();
                    _showToast(
                      isTl
                          ? 'Nakopya ang zero-PII incident summary.'
                          : 'Copied zero-PII incident summary.',
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _flagAiMessage(GuardiaChatMessage msg) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final categories = <({String key, String label})>[
      (
        key: 'Inaccurate scam verdict',
        label: isTl ? 'Maling hatol sa scam' : 'Inaccurate scam verdict',
      ),
      (
        key: 'Unsafe or harmful advice',
        label: isTl
            ? 'Delikado o nakakasamang payo'
            : 'Unsafe or harmful advice',
      ),
      (
        key: 'Offensive or inappropriate content',
        label: isTl
            ? 'Hindi angkop na nilalaman'
            : 'Offensive or inappropriate content',
      ),
      (key: 'Other issue', label: isTl ? 'Ibang isyu' : 'Other issue'),
    ];

    String selectedKey = categories.first.key;
    final outcome = await showDialog<({String reason, _FlagAiAction action})>(
      context: context,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: palette.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.borderXl,
                side: BorderSide(color: palette.line, width: 1),
              ),
              title: Row(
                children: [
                  PixelIcon(
                    'alert-triangle',
                    size: 20,
                    color: palette.riskHigh,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isTl
                          ? 'I-flag ang Sagot ng AI'
                          : 'Flag / Report AI Output',
                      style: AppTypography.title.copyWith(
                        fontSize: 17,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isTl
                          ? 'Piliin ang dahilan. Puwede mo itong itago agad, lumipat sa Offline Rules, o magpadala ng redacted feedback email (walang pribadong mensahe).'
                          : 'Choose a reason below. Hide this AI reply locally, switch back to deterministic Offline Rules, or email redacted feedback (zero private text).',
                      style: AppTypography.meta.copyWith(
                        fontSize: 13,
                        height: 1.45,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final cat in categories) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: selectedKey == cat.key
                              ? palette.brandTint
                              : palette.canvas,
                          borderRadius: AppRadius.borderMd,
                          child: InkWell(
                            borderRadius: AppRadius.borderMd,
                            onTap: () =>
                                setDialogState(() => selectedKey = cat.key),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: AppRadius.borderMd,
                                border: Border.all(
                                  color: selectedKey == cat.key
                                      ? palette.brand
                                      : palette.line,
                                  width: selectedKey == cat.key ? 1.25 : 0.75,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selectedKey == cat.key
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    size: 18,
                                    color: selectedKey == cat.key
                                        ? palette.brand
                                        : palette.muted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      cat.label,
                                      style: AppTypography.label.copyWith(
                                        fontSize: 13.5,
                                        color: palette.ink,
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
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              actions: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrimaryButton(
                      label: isTl ? 'Itago at I-flag' : 'Hide & Flag Locally',
                      minHeight: 44,
                      onPressed: () => Navigator.of(dialogContext).pop((
                        reason: selectedKey,
                        action: _FlagAiAction.hideLocally,
                      )),
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: isTl
                          ? 'Lumipat sa Offline Rules'
                          : 'Switch to Offline Rules',
                      minHeight: 42,
                      onPressed: () => Navigator.of(dialogContext).pop((
                        reason: selectedKey,
                        action: _FlagAiAction.switchOffline,
                      )),
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: isTl
                          ? 'Magpadala ng Redacted Feedback'
                          : 'Send Redacted Feedback via Email',
                      minHeight: 42,
                      onPressed: () => Navigator.of(dialogContext).pop((
                        reason: selectedKey,
                        action: _FlagAiAction.sendEmail,
                      )),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(
                        isTl ? 'Kanselahin' : 'Cancel',
                        style: AppTypography.label.copyWith(
                          fontSize: 13.5,
                          color: palette.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );

    if (outcome == null || !mounted) return;

    final updated = _messages
        .map(
          (m) => m.id == msg.id
              ? m.copyWith(isFlagged: true, flagReason: outcome.reason)
              : m,
        )
        .toList(growable: false);
    setState(() => _messages = updated);
    unawaited(_persistActiveConversation());

    final engineTag =
        (msg.engineTag != null && msg.engineTag!.trim().isNotEmpty)
        ? msg.engineTag!.trim()
        : 'AI';
    final utcDate = DateTime.now().toUtc().toIso8601String().split('T').first;
    final redactedReport =
        'Guardia ${AppReleaseInfo.appVersionLabel} AI Flag Report (Redacted · Zero PII)\n'
        'Category: ${outcome.reason}\n'
        'Engine: $engineTag\n'
        'Date (UTC): $utcDate\n'
        'Notes (optional): ';

    if (outcome.action == _FlagAiAction.switchOffline) {
      _handleEngineSelection(AiEngineMode.offline);
      return;
    }

    if (outcome.action == _FlagAiAction.sendEmail) {
      final mailtoUri = Uri(
        scheme: 'mailto',
        path: 'infotech.dale03@gmail.com',
        query:
            'subject=${Uri.encodeComponent('Guardia AI Feedback')}'
            '&body=${Uri.encodeComponent(redactedReport)}',
      );
      final opened = await widget.androidBridge.openExternalUrl(
        mailtoUri.toString(),
      );
      if (!mounted) return;
      if (opened) {
        _showToast(
          isTl
              ? 'Na-flag ang sagot at binuksan ang email feedback.'
              : 'Reply hidden & email feedback opened.',
        );
      } else {
        await Clipboard.setData(ClipboardData(text: redactedReport));
        _showToast(
          isTl
              ? 'Walang email app — nakopya ang redacted feedback sa clipboard.'
              : 'No email app found — redacted feedback copied to clipboard.',
        );
      }
      return;
    }

    showGuardiaSnackBar(
      context,
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          isTl
              ? 'Na-flag at itinago ang sagot sa device na ito.'
              : 'Response flagged & hidden locally.',
        ),
        action: SnackBarAction(
          label: isTl ? 'Kopyahin ang ulat' : 'Copy redacted report',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: redactedReport));
          },
        ),
      ),
    );
  }

  void _openEngineScreen({AiEngineMode? focusMode}) {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    Navigator.of(context)
        .push(
          PageRouteBuilder<void>(
            transitionDuration: AppDurations.pageTransition,
            reverseTransitionDuration: const Duration(milliseconds: 220),
            pageBuilder: (context, animation, secondaryAnimation) {
              Widget buildScreen(GuardiaAiConfig liveConfig) {
                return GuardiaEngineScreen(
                  settings: widget.settings,
                  config: liveConfig,
                  onUpdateConfig: widget.onUpdateAiConfig,
                  androidBridge: widget.androidBridge,
                  modelManager: _modelManager,
                  initialDownloadedModelIds: _downloadedModelIds,
                  initialDeviceInfo: _deviceInfo,
                  downloadState: _effectiveDownloadState,
                  initialFocusMode: focusMode,
                  onStartDownload: (spec) async {
                    if (widget.onStartDownload != null) {
                      widget.onStartDownload!(spec);
                    } else {
                      await _startBrainDownload(spec);
                    }
                  },
                  onCancelDownload: () {
                    if (widget.onCancelDownload != null) {
                      widget.onCancelDownload!();
                    } else {
                      _activeDownloadTask?.cancel();
                      _ownedDownloadState?.value = (
                        modelId: null,
                        fraction: 0.0,
                      );
                    }
                  },
                  onDeleteModel: (spec) async {
                    if (widget.onDeleteModel != null) {
                      await widget.onDeleteModel!(spec);
                    } else {
                      final loadedPath = await widget.androidBridge
                          .llmGetLoadedModelPath();
                      final specPath = await _modelManager.getModelPath(spec);
                      final isResident =
                          loadedPath != null && loadedPath == specPath;
                      if (liveConfig.activeModelId == spec.id || isResident) {
                        await _chatEngine.unloadLocalModel();
                      }
                      await _modelManager.deleteModel(spec);
                      if (liveConfig.activeModelId == spec.id &&
                          liveConfig.engineMode == AiEngineMode.local) {
                        widget.onUpdateAiConfig(
                          liveConfig.copyWith(engineMode: AiEngineMode.offline),
                        );
                      }
                    }
                    await _refreshDownloadedModels();
                  },
                );
              }

              final listenable = widget.aiConfigListenable;
              if (listenable != null) {
                return ValueListenableBuilder<GuardiaAiConfig>(
                  valueListenable: listenable,
                  builder: (_, liveCfg, _) => buildScreen(liveCfg),
                );
              }
              return buildScreen(widget.aiConfig);
            },
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  if (MediaQuery.disableAnimationsOf(context)) return child;
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.03),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
          ),
        )
        .then((_) {
          if (mounted) {
            unawaited(_refreshDownloadedModels());
          }
        });
  }

  Future<void> _startBrainDownload(LocalLlmModelSpec spec) async {
    if (!await showProPaywall(
      context,
      isTaglish: widget.settings.language == AppLanguage.taglish,
    )) {
      return;
    }
    if (!mounted) return;
    final owned = _ownedDownloadState;
    if (owned == null || owned.value.modelId != null) return;
    owned.value = (modelId: spec.id, fraction: 0.0);

    final task = _modelManager.startDownload(
      spec,
      hfToken: spec.requiresToken ? widget.aiConfig.hfToken : null,
      onProgress: (p) {
        if (!mounted) return;
        owned.value = (modelId: spec.id, fraction: p.fraction);
      },
    );
    _activeDownloadTask = task;

    try {
      await task.future;
      if (!mounted) return;
      await _refreshDownloadedModels();
      widget.onUpdateAiConfig(
        widget.aiConfig.copyWith(
          engineMode: AiEngineMode.local,
          activeModelId: spec.id,
        ),
      );
      _showToast('${spec.name} brain ready offline!');
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!msg.toLowerCase().contains('cancel')) {
        _showToast(msg);
      }
    } finally {
      if (mounted) {
        owned.value = (modelId: null, fraction: 0.0);
        _activeDownloadTask = null;
      }
    }
  }

  void _showToast(String message) {
    if (!mounted) return;
    showGuardiaSnackBar(context, SnackBar(content: Text(message)));
  }

  void _openImageViewer(String path) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.of(ctx).pop(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: InteractiveViewer(
                    child: Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 16,
                  child: IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final haptics = widget.settings.hapticsEnabled;

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        width: 322,
        backgroundColor: palette.surface,
        child: SafeArea(child: _buildChatDrawer(palette, isTl, haptics)),
      ),
      onDrawerChanged: (open) {
        if (open) unawaited(_refreshModelRamState());
      },
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            // 1. Unified Scam Check Header (menu + Guard-Dog Icon + Title + Engine Pill + Sliders + Settings)
            Container(
              padding: const EdgeInsets.fromLTRB(4, 10, 8, 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(
                  bottom: BorderSide(color: palette.line, width: 0.75),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Menu',
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    icon: PixelIcon('menu', size: 20, color: palette.ink),
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                  ),
                  const GuardiaBrandMark(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scam Check',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title.copyWith(
                            fontSize: 16.5,
                            color: palette.ink,
                          ),
                        ),
                        Text(
                          'AI · Link X-Ray · Rules v2.1',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta.copyWith(
                            fontSize: 11,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  EngineSelectorPill(
                    currentMode: widget.aiConfig.engineMode,
                    activeModelId: widget.aiConfig.activeModelId,
                    downloadedModelIds: _downloadedModelIds,
                    isLoading: _isModelLoading,
                    hasPendingImage: _pendingImagePath != null,
                    isTaglish: isTl,
                    hapticsEnabled: haptics,
                    ramState: _ramState,
                    onToggleModelRam: _toggleModelInRam,
                    onSelect: _handleEngineSelection,
                    onOpenBrainSettings: () =>
                        _openEngineScreen(focusMode: AiEngineMode.local),
                    onOpenEngineSettings: () => _openEngineScreen(),
                  ),
                  IconButton(
                    tooltip: 'Guardia AI Engine',
                    onPressed: () => _openEngineScreen(),
                    icon: PixelIcon('sliders', size: 19, color: palette.ink),
                    constraints: const BoxConstraints(
                      minWidth: 38,
                      minHeight: 40,
                    ),
                  ),
                  if (_messages.isNotEmpty)
                    IconButton(
                      tooltip: isTl ? 'Burahin ang chat' : 'Clear chat',
                      onPressed: _confirmClearChat,
                      icon: PixelIcon('trash', size: 18, color: palette.muted),
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                    ),
                ],
              ),
            ),

            // 2. Message Thread or Welcome Empty State
            Expanded(
              child: _messages.isEmpty && !_isGenerating
                  ? _buildWelcomeState(palette, isTl, haptics)
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      itemCount: _messages.length + (_isGenerating ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _messages.length) {
                          return _buildStreamingBubble(palette, isTl);
                        }
                        return _buildMessageBubble(
                          _messages[index],
                          palette,
                          isTl,
                        );
                      },
                    ),
            ),

            // 3. Composer Bar (Pending image preview + Attach + Paste + Input + Send/Stop)
            _buildComposer(palette, isTl, haptics),
          ],
        ),
      ),
    );
  }

  /// Left sidebar opened from the header menu: RAM donut + clear-chat,
  /// New Chat, recent chats, and the Guardia AI Engine shortcut.
  Widget _buildChatDrawer(AppPalette palette, bool isTl, bool haptics) {
    final totalBytes = _deviceInfo.totalMemoryBytes;
    final usedBytes = totalBytes > 0
        ? (totalBytes - _deviceInfo.availableMemoryBytes).clamp(0, totalBytes)
        : 0;
    final ramFraction = totalBytes > 0
        ? (usedBytes / totalBytes).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top: memory donut + brain status + clear-chat (delete) icon
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
          child: Row(
            children: [
              _RamDonut(
                fraction: ramFraction,
                accent: palette.brand,
                track: palette.line,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTl ? 'MEMORY NG DEVICE' : 'DEVICE MEMORY',
                      style: AppTypography.monoSmall.copyWith(
                        fontSize: 10.5,
                        letterSpacing: 0.6,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      totalBytes > 0
                          ? '${(usedBytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} / ${_deviceInfo.totalRamGb.toStringAsFixed(1)} GB'
                          : 'RAM N/A',
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        color: palette.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      switch (widget.aiConfig.engineMode) {
                        AiEngineMode.offline =>
                          isTl ? 'Engine: Offline Rules' : 'Engine: Offline',
                        AiEngineMode.local =>
                          isTl ? 'Engine: On-Device AI' : 'Engine: On-Device',
                        AiEngineMode.cloud =>
                          isTl ? 'Engine: Cloud Gemini' : 'Engine: Cloud',
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 11.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (_messages.isNotEmpty)
                IconButton(
                  tooltip: isTl ? 'Burahin ang chat' : 'Clear chat',
                  onPressed: _confirmClearChat,
                  icon: PixelIcon('trash', size: 18, color: palette.muted),
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 40,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // New Chat
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _startNewChat,
              icon: PixelIcon(
                'message-square',
                size: 16,
                color: palette.onBrand,
              ),
              label: Text(isTl ? 'Bagong Chat' : 'New Chat'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.brand,
                foregroundColor: palette.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.borderPill,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Recent chats
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            isTl ? 'MGA NAKARAANG CHAT' : 'RECENT CHATS',
            style: AppTypography.monoSmall.copyWith(
              fontSize: 10.5,
              letterSpacing: 0.6,
              color: palette.muted,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _conversations.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Text(
                    isTl
                        ? 'Wala pang naka-save na chat. Mag-send ng unang mensahe para magsimula.'
                        : 'No saved chats yet. Send your first message to start.',
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.muted,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: _conversations.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: palette.line),
                  itemBuilder: (context, index) {
                    final conv = _conversations[index];
                    final isActive = conv.id == _activeConvId;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: isActive ? palette.brandTint : null,
                      leading: PixelIcon(
                        'message-square',
                        size: 17,
                        color: isActive ? palette.brand : palette.muted,
                      ),
                      title: Text(
                        conv.title.isEmpty ? 'New chat' : conv.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label.copyWith(
                          fontSize: 13,
                          color: palette.ink,
                          fontWeight: isActive
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      subtitle: Text(
                        _formatConvTime(conv.updatedAt, isTl),
                        style: AppTypography.meta.copyWith(
                          fontSize: 11,
                          color: palette.muted,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: isTl ? 'Burahin' : 'Delete',
                        onPressed: () => _deleteConversation(conv.id),
                        icon: PixelIcon(
                          'x-circle',
                          size: 16,
                          color: palette.muted,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                      ),
                      onTap: () => _openConversation(conv.id),
                    );
                  },
                ),
        ),

        // Bottom: AI engine settings + app settings
        Divider(height: 1, color: palette.line),
        ListTile(
          dense: true,
          leading: PixelIcon('sliders', size: 18, color: palette.ink),
          title: Text(
            'Guardia AI Engine',
            style: AppTypography.label.copyWith(
              fontSize: 13.5,
              color: palette.ink,
            ),
          ),
          onTap: () {
            _scaffoldKey.currentState?.closeDrawer();
            _openEngineScreen();
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
            'Guardia ${AppReleaseInfo.appVersionLabel}',
            style: AppTypography.monoSmall.copyWith(
              fontSize: 10.5,
              color: palette.muted,
            ),
          ),
        ),
      ],
    );
  }

  String _formatConvTime(DateTime t, bool isTl) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    if (day == today) return '$hh:$mm';
    if (day == today.subtract(const Duration(days: 1))) {
      return isTl ? 'Kahapon · $hh:$mm' : 'Yesterday · $hh:$mm';
    }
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
    return '${months[t.month - 1]} ${t.day} · $hh:$mm';
  }

  Widget _buildWelcomeState(AppPalette palette, bool isTl, bool haptics) {
    final prompts = isTl
        ? const [
            (
              'eye',
              'Suriin ang GCash text',
              'GCash Advisory: Your account will be suspended within 24 hours. Verify now at http://gcash-verify.xyz to avoid locking.',
            ),
            (
              'flame',
              'Suriin ang gambling o random link',
              'CONGRATULATIONS! FREE 100 Unli Scatter Jili slots via GCash! Claim now: https://h92hk2hek.com/vip',
            ),
            (
              'link',
              'Safe ba itong link?',
              'Safe ba itong link na ito: https://lbc-parcel-fee.top/track ?',
            ),
            (
              'video',
              'Paano mahuli ang deepfake?',
              'Paano ko malalaman kung deepfake ang kausap ko sa video call?',
            ),
            (
              'phone-call',
              'PH Anti-Scam Hotlines',
              'Ano ang mga opisyal na hotline kapag na-scam sa Pilipinas?',
            ),
          ]
        : const [
            (
              'eye',
              'Analyze a fake GCash text',
              'GCash Advisory: Your account will be suspended within 24 hours. Verify now at http://gcash-verify.xyz to avoid locking.',
            ),
            (
              'flame',
              'Check a scatter/random link',
              'CONGRATULATIONS! FREE 100 Unli Scatter Jili slots via GCash! Claim now: https://h92hk2hek.com/vip',
            ),
            (
              'link',
              'Check a suspicious link',
              'Is this link safe? https://lbc-parcel-fee.top/track',
            ),
            (
              'video',
              'How to spot deepfake calls',
              'How can I spot an AI deepfake during a live video call?',
            ),
            (
              'phone-call',
              'Official PH scam hotlines',
              'What are the official Philippine hotlines to report a scam?',
            ),
          ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: palette.line, width: 1),
                ),
                alignment: Alignment.center,
                child: const GuardiaLogo(size: 52),
              ),
              const SizedBox(height: 16),
              Text(
                isTl ? 'Magtanong kay Guardia' : 'Ask Guardia anything',
                textAlign: TextAlign.center,
                style: AppTypography.h1.copyWith(
                  fontSize: 24,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isTl
                    ? 'Mag-chat, mag-paste ng link, o mag-send ng screenshot.'
                    : 'Chat naturally, paste a link, or attach a screenshot.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySoft.copyWith(
                  fontSize: 14.5,
                  color: palette.muted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final p in prompts)
                    SpringButton(
                      onPressed: () => _sendMessage(overrideText: p.$3),
                      haptic: haptics,
                      borderRadius: AppRadius.borderPill,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: AppRadius.borderPill,
                          border: Border.all(color: palette.line, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(p.$1, size: 15, color: palette.brand),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                p.$2,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label.copyWith(
                                  fontSize: 13,
                                  color: palette.ink,
                                ),
                              ),
                            ),
                          ],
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

  Widget _buildMessageBubble(
    GuardiaChatMessage msg,
    AppPalette palette,
    bool isTl,
  ) {
    if (msg.isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 48),
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: palette.brand,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (msg.imagePath != null && msg.imagePath!.isNotEmpty) ...[
                  GestureDetector(
                    onTap: () => _openImageViewer(msg.imagePath!),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 210,
                          maxHeight: 210,
                        ),
                        child: Image.file(
                          File(msg.imagePath!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 120,
                            height: 80,
                            color: palette.onBrand.withValues(alpha: 0.14),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              'image',
                              size: 22,
                              color: palette.onBrand.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (msg.text.isNotEmpty) const SizedBox(height: 8),
                ],
                Text(
                  msg.text,
                  style: AppTypography.body.copyWith(
                    fontSize: 14.5,
                    color: palette.onBrand,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final analysis = msg.analysis;
    final bool isFlaggedScam =
        analysis != null && analysis.riskLevel != RiskLevel.low;
    final bool isGenerativeAi =
        msg.engineTag != null &&
        (msg.engineTag!.startsWith('On-Device') ||
            msg.engineTag!.startsWith('Cloud'));

    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: analysis?.riskLevel == RiskLevel.high
                  ? palette.riskHighTint
                  : palette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: analysis?.riskLevel == RiskLevel.high
                    ? palette.riskHighBorder
                    : palette.line,
                width: 0.75,
              ),
            ),
            alignment: Alignment.center,
            child: PixelIcon(
              analysis?.riskLevel == RiskLevel.high ? 'shield-alert' : 'cpu-ai',
              size: 16,
              color: analysis?.riskLevel == RiskLevel.high
                  ? palette.riskHigh
                  : palette.ink,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SurfaceCard(
              radius: 18,
              padding: const EdgeInsets.all(14),
              borderColor: msg.isError ? palette.riskHighBorder : null,
              child: msg.isFlagged
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: PixelIcon(
                            'shield-alert',
                            size: 16,
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isTl
                                    ? 'Na-flag at itinago ang sagot sa device na ito'
                                    : 'Response flagged & hidden locally',
                                style: AppTypography.label.copyWith(
                                  fontSize: 13.5,
                                  color: palette.inkSoft,
                                ),
                              ),
                              if (msg.flagReason != null &&
                                  msg.flagReason!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  msg.flagReason!,
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header row: Engine Tag badge
                        if (msg.engineTag != null &&
                            msg.engineTag!.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceMuted,
                              borderRadius: AppRadius.borderPill,
                            ),
                            child: Text(
                              msg.engineTag!,
                              style: AppTypography.meta.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: palette.muted,
                              ),
                            ),
                          ),
                        ],

                        // Embedded grounded Scam Risk summary pill if triggered
                        if (analysis != null &&
                            (analysis.flags.isNotEmpty ||
                                analysis.detectedUrls.isNotEmpty)) ...[
                          const SizedBox(height: 8),
                          _EmbeddedVerdictChip(
                            result: analysis,
                            isTaglish: isTl,
                            onOpenFullReport: () =>
                                widget.onOpenAnalysisResult(analysis),
                          ),
                        ],

                        const SizedBox(height: 10),
                        _FormattedAiReply(text: msg.text),

                        if (!msg.isError) ...[
                          const SizedBox(height: 10),
                          Divider(height: 1, color: palette.line),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (isFlaggedScam)
                                _BubbleActionChip(
                                  iconName: 'shield-alert',
                                  label: isTl
                                      ? 'I-report ang Scam'
                                      : 'Report Scam',
                                  semanticLabel: isTl
                                      ? 'I-report ang scam na ito'
                                      : 'Report this scam',
                                  foreground: palette.riskHigh,
                                  background: palette.riskHighTint,
                                  borderColor: palette.riskHighBorder,
                                  onTap: () => _showReportScamSheet(analysis),
                                ),
                              _BubbleActionChip(
                                iconName: 'clipboard-copy',
                                label: isTl ? 'Kopyahin' : 'Copy',
                                semanticLabel: isTl
                                    ? 'Kopyahin ang sagot'
                                    : 'Copy reply',
                                foreground: palette.inkSoft,
                                background: palette.surfaceMuted,
                                borderColor: palette.line,
                                onTap: () {
                                  if (widget.settings.hapticsEnabled) {
                                    HapticFeedback.selectionClick();
                                  }
                                  Clipboard.setData(
                                    ClipboardData(text: msg.text),
                                  );
                                  _showToast(
                                    isTl ? 'Nakopya ang sagot' : 'Reply copied',
                                  );
                                },
                              ),
                              if (isGenerativeAi)
                                _BubbleActionChip(
                                  iconName: 'alert-triangle',
                                  label: isTl ? 'I-flag ang AI' : 'Flag AI',
                                  semanticLabel: isTl
                                      ? 'I-flag ang sagot ng AI'
                                      : 'Flag AI response',
                                  foreground: palette.muted,
                                  background: palette.surfaceMuted,
                                  borderColor: palette.line,
                                  onTap: () => _flagAiMessage(msg),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreamingBubble(AppPalette palette, bool isTl) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.line, width: 0.75),
            ),
            alignment: Alignment.center,
            child: PixelIcon('cpu-ai', size: 16, color: palette.ink),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SurfaceCard(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: _streamingBuffer.isNotEmpty
                  ? _FormattedAiReply(
                      text: _streamingBuffer,
                      showCursor: true,
                      selectable: false,
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.brand,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            _isModelLoading
                                ? (isTl
                                      ? 'Nilo-load ang on-device brain...'
                                      : 'Loading on-device brain...')
                                : (isTl
                                      ? 'Sinusuri ni Guardia...'
                                      : 'Guardia is thinking...'),
                            style: AppTypography.meta.copyWith(
                              fontSize: 13.5,
                              color: palette.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer(AppPalette palette, bool isTl, bool haptics) {
    final pendingImg = _pendingImagePath;
    final hasImage = pendingImg != null && pendingImg.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line, width: 0.75)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Live Pre-Scan Signal Strip + Quick Clear & Full Report pills
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _inputController,
            builder: (context, val, _) {
              final text = val.text.trim();
              if (text.isEmpty) return const SizedBox.shrink();
              final signals = _detectComposerSignals(text, isTaglish: isTl);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final sig in signals)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: sig.$3
                              ? palette.riskHighTint
                              : palette.riskMediumTint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              sig.$1,
                              size: 12,
                              color: sig.$3
                                  ? palette.riskHigh
                                  : palette.riskMedium,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              sig.$2,
                              style: AppTypography.meta.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: sig.$3
                                    ? palette.riskHigh
                                    : palette.riskMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    InkWell(
                      onTap: () => _inputController.clear(),
                      borderRadius: AppRadius.borderPill,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceMuted,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Text(
                          isTl ? 'Burahin' : 'Clear',
                          style: AppTypography.meta.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: palette.muted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (hasImage)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(pendingImg),
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 56,
                            height: 56,
                            color: palette.surfaceMuted,
                            child: PixelIcon(
                              'image',
                              size: 22,
                              color: palette.muted,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: GestureDetector(
                          onTap: () => setState(() => _pendingImagePath = null),
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: palette.ink,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.close,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.aiConfig.engineMode == AiEngineMode.offline
                          ? (isTl
                                ? 'Naka-Offline: Deepfake face scan. Lumipat sa Vision o Cloud para ipabasa ang screenshot.'
                                : 'Offline: runs Deepfake face check. Switch to Higher (Vision) or Cloud to read screenshot text.')
                          : (isTl
                                ? 'Handa nang i-analyze ang larawan'
                                : 'Image attached — ready to analyze'),
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Attach screenshot/photo button
              IconButton(
                tooltip: isTl ? 'Mag-attach ng larawan' : 'Attach image',
                onPressed: _isGenerating ? null : _pickImage,
                icon: PixelIcon(
                  'image',
                  size: 21,
                  color: hasImage ? palette.brand : palette.muted,
                ),
                constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: TextField(
                  controller: _inputController,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  style: AppTypography.body.copyWith(
                    fontSize: 15,
                    color: palette.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: isTl
                        ? 'I-forward ang text o magtanong...'
                        : 'Forward a text, link, or ask Guardia...',
                    hintStyle: AppTypography.bodyMuted.copyWith(
                      fontSize: 14.5,
                      color: palette.muted,
                    ),
                    filled: true,
                    fillColor: palette.canvas,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: palette.line, width: 1),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: palette.line, width: 1),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: palette.brand, width: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _inputController,
                builder: (context, val, _) {
                  final canSend = val.text.trim().isNotEmpty || hasImage;
                  return Tooltip(
                    message: _isGenerating
                        ? (isTl ? 'Ihinto' : 'Stop')
                        : (isTl ? 'Ipadala' : 'Send'),
                    child: Material(
                      color: _isGenerating
                          ? palette.ink
                          : (canSend ? palette.brand : palette.surfaceMuted),
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: _isGenerating
                            ? _stopGeneration
                            : (canSend ? () => _sendMessage() : null),
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: PixelIcon(
                              _isGenerating ? 'stop-circle' : 'send',
                              size: 19,
                              color: _isGenerating
                                  ? palette.ctaInk
                                  : (canSend ? palette.onBrand : palette.muted),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<(String icon, String label, bool high)> _detectComposerSignals(
    String text, {
    required bool isTaglish,
  }) {
    final signals = <(String, String, bool)>[];
    final linkCount = RegExp(
      r'(?:https?:\/\/[^\s<>"]+|www\.[^\s<>"]+|[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.(?:com|ph|xyz|top|click|vip|shop|online|site|ly|me|cc|dev|app)\b(?:\/[^\s<>"]*)?)',
      caseSensitive: false,
    ).allMatches(text).length;
    if (linkCount > 0) {
      signals.add((
        'link',
        linkCount == 1 ? '1 link' : '$linkCount links',
        false,
      ));
    }
    if (RegExp(
      r'\b(?:otp|mpin|pin|cvv|password|seed\s*phrase|recovery\s*phrase|anydesk|teamviewer)\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      signals.add((
        'smartphone-otp',
        isTaglish ? 'OTP / PIN / Key' : 'OTP / PIN mention',
        true,
      ));
    }
    if (RegExp(
      r'(?:₱|\bphp\b|\bfee\b|\bbayad\b|\bpay\b|\bpadala\b|\bpahiram\b|\busdt\b|\bbtc\b)',
      caseSensitive: false,
    ).hasMatch(text)) {
      signals.add((
        'wallet',
        isTaglish ? 'Pera / bayad' : 'Money / fee mention',
        false,
      ));
    }
    if (RegExp(
      r'\b(?:urgent|immediately|24\s*hours?|suspended|locked|blocked|final\s+warning|disconnection|warrant|expire)\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      signals.add((
        'alert-triangle',
        isTaglish ? 'Pagmamadali' : 'Urgency phrasing',
        true,
      ));
    }
    return signals;
  }
}

class _EmbeddedVerdictChip extends StatelessWidget {
  const _EmbeddedVerdictChip({
    required this.result,
    required this.isTaglish,
    required this.onOpenFullReport,
  });

  final AnalysisResult result;
  final bool isTaglish;
  final VoidCallback onOpenFullReport;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final riskPalette = RiskPalette.of(result.riskLevel, palette);
    final label = isTaglish
        ? result.riskLevel.labelTaglish
        : switch (result.riskLevel) {
            RiskLevel.high => 'High scam risk',
            RiskLevel.medium => 'Looks suspicious',
            RiskLevel.low => 'Low scam signal',
          };

    return Material(
      color: riskPalette.tint,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onOpenFullReport,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: riskPalette.accent.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              PixelIcon(
                riskPalette.iconName,
                size: 16,
                color: riskPalette.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$label · ${result.score}/100',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    fontSize: 12.5,
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                isTaglish ? 'Buong Detalye →' : 'Full Breakdown →',
                style: AppTypography.label.copyWith(
                  fontSize: 12,
                  color: riskPalette.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _FlagAiAction { hideLocally, switchOffline, sendEmail }

class _BubbleActionChip extends StatelessWidget {
  const _BubbleActionChip({
    required this.iconName,
    required this.label,
    required this.semanticLabel,
    required this.foreground,
    required this.background,
    required this.borderColor,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final String semanticLabel;
  final Color foreground;
  final Color background;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: background,
        borderRadius: AppRadius.borderPill,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.borderPill,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: AppRadius.borderPill,
              border: Border.all(color: borderColor, width: 0.75),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixelIcon(iconName, size: 13, color: foreground),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: AppTypography.meta.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: foreground,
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

class _ReportSheetActionTile extends StatelessWidget {
  const _ReportSheetActionTile({
    required this.iconName,
    required this.iconColor,
    required this.iconTint,
    required this.title,
    required this.subtitle,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final Color iconColor;
  final Color iconTint;
  final String title;
  final String subtitle;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderMd,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: palette.canvas,
          borderRadius: AppRadius.borderMd,
          border: Border.all(color: palette.line, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconTint,
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: PixelIcon(iconName, size: 18, color: iconColor),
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
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PixelIcon('chevron-right', size: 16, color: palette.muted),
          ],
        ),
      ),
    );
  }
}

enum _MdBlockType { heading, bullet, numbered, paragraph, divider }

class _MdBlock {
  const _MdBlock({required this.type, required this.text, this.marker});

  final _MdBlockType type;
  final String text;
  final String? marker;
}

/// Zero-dependency structured Markdown renderer for Guardia Scam Check replies.
/// Renders headings, hanging-indent bullets & numbered steps, inline bold,
/// monospace code/domains, and italics cleanly — stripping any stray or unclosed
/// Markdown syntax so raw `**` asterisks never leak on screen (even mid-stream).
class _FormattedAiReply extends StatelessWidget {
  const _FormattedAiReply({
    required this.text,
    this.showCursor = false,
    this.selectable = true,
  });

  final String text;
  final bool showCursor;
  final bool selectable;

  static final RegExp _hashHeadingRe = RegExp(r'^#{1,6}\s+(.*)$');
  static final RegExp _bulletRe = RegExp(r'^[-*•–—]\s+(.*)$');
  static final RegExp _numberedRe = RegExp(r'^(\d{1,2})[.)]\s+(.*)$');
  static final RegExp _dividerRe = RegExp(r'^[-*_]{3,}$');
  static final RegExp _markdownLinkRe = RegExp(
    r'\[([^\]]+)\]\((?:https?:\/\/|mailto:|www\.)[^)]+\)',
    caseSensitive: false,
  );
  static final RegExp _inlineTokenRe = RegExp(
    r'`([^`\n]+)`'
    r'|\*\*([^*\n]+?)\*\*'
    r'|__([^_\n]+?)__'
    r'|(?<!\*)\*(?!\s)([^*\n]+?)(?<!\s)\*(?!\*)',
  );
  static final RegExp _inlineCodeRe = RegExp(r'`([^`\n]+)`');

  static List<_MdBlock> _parseBlocks(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');
    final blocks = <_MdBlock>[];

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      if (_dividerRe.hasMatch(trimmed)) {
        blocks.add(const _MdBlock(type: _MdBlockType.divider, text: ''));
        continue;
      }

      final hashMatch = _hashHeadingRe.firstMatch(trimmed);
      if (hashMatch != null) {
        final heading = _cleanHeadingText(hashMatch.group(1)!);
        if (heading.isNotEmpty) {
          blocks.add(_MdBlock(type: _MdBlockType.heading, text: heading));
        }
        continue;
      }

      final bulletMatch = _bulletRe.firstMatch(trimmed);
      if (bulletMatch != null) {
        final body = bulletMatch.group(1)!.trim();
        if (body.isNotEmpty) {
          blocks.add(_MdBlock(type: _MdBlockType.bullet, text: body));
        }
        continue;
      }

      final numMatch = _numberedRe.firstMatch(trimmed);
      if (numMatch != null) {
        final marker = numMatch.group(1)!;
        final body = numMatch.group(2)!.trim();
        if (body.isNotEmpty) {
          blocks.add(
            _MdBlock(type: _MdBlockType.numbered, marker: marker, text: body),
          );
        }
        continue;
      }

      final unwrapped = _stripOuterBold(trimmed);
      final lowerUnwrapped = unwrapped.toLowerCase();
      final isColonHeading =
          unwrapped.endsWith(':') &&
          unwrapped.length >= 3 &&
          unwrapped.length <= 76 &&
          !lowerUnwrapped.contains('http://') &&
          !lowerUnwrapped.contains('https://') &&
          !unwrapped.contains('. ');
      if (isColonHeading) {
        final heading = _cleanHeadingText(unwrapped);
        if (heading.isNotEmpty) {
          blocks.add(_MdBlock(type: _MdBlockType.heading, text: heading));
          continue;
        }
      }

      final isStandaloneBoldTitle =
          trimmed.startsWith('**') &&
          trimmed.endsWith('**') &&
          trimmed.length >= 6 &&
          trimmed.length <= 54 &&
          !trimmed.substring(2, trimmed.length - 2).contains('**') &&
          !unwrapped.contains('.') &&
          !unwrapped.contains('!') &&
          !unwrapped.contains('?');
      if (isStandaloneBoldTitle) {
        final heading = _cleanHeadingText(unwrapped);
        if (heading.isNotEmpty) {
          blocks.add(_MdBlock(type: _MdBlockType.heading, text: heading));
          continue;
        }
      }

      blocks.add(_MdBlock(type: _MdBlockType.paragraph, text: trimmed));
    }

    return blocks;
  }

  static String _stripOuterBold(String input) {
    var s = input.trim();
    if (s.length >= 4 &&
        ((s.startsWith('**') && s.endsWith('**')) ||
            (s.startsWith('__') && s.endsWith('__')))) {
      s = s.substring(2, s.length - 2).trim();
    }
    return s;
  }

  static String _cleanHeadingText(String input) {
    var s = _stripOuterBold(input);
    s = s.replaceAll('**', '').replaceAll('__', '').replaceAll('`', '').trim();
    if (s.endsWith(':')) {
      s = s.substring(0, s.length - 1).trim();
    }
    return s;
  }

  static String _scrubStrayMarkdown(String input) {
    return input.replaceAll('**', '').replaceAll('__', '').replaceAll('`', '');
  }

  static List<InlineSpan> _parseInlineSpans(
    String raw, {
    required TextStyle baseStyle,
    required AppPalette palette,
    bool appendCursor = false,
  }) {
    final sanitized = raw.replaceAllMapped(_markdownLinkRe, (m) => m.group(1)!);

    final boldStyle = baseStyle.copyWith(
      fontWeight: FontWeight.w700,
      color: palette.ink,
    );
    final italicStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
    final codeStyle = AppTypography.monoSmall.copyWith(
      fontSize: (baseStyle.fontSize ?? 14.5) - 1.5,
      color: palette.ink,
      backgroundColor: palette.surfaceMuted,
      height: 1.35,
    );
    final boldCodeStyle = codeStyle.copyWith(fontWeight: FontWeight.w700);

    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _inlineTokenRe.allMatches(sanitized)) {
      if (match.start > cursor) {
        final plain = _scrubStrayMarkdown(
          sanitized.substring(cursor, match.start),
        );
        if (plain.isNotEmpty) {
          spans.add(TextSpan(text: plain, style: baseStyle));
        }
      }

      final codeGroup = match.group(1);
      final boldStarGroup = match.group(2);
      final boldUnderGroup = match.group(3);
      final italicGroup = match.group(4);

      if (codeGroup != null) {
        spans.add(TextSpan(text: codeGroup, style: codeStyle));
      } else if (boldStarGroup != null || boldUnderGroup != null) {
        final content = boldStarGroup ?? boldUnderGroup!;
        _emitBoldWithCode(
          content,
          spans: spans,
          boldStyle: boldStyle,
          boldCodeStyle: boldCodeStyle,
        );
      } else if (italicGroup != null) {
        spans.add(
          TextSpan(text: _scrubStrayMarkdown(italicGroup), style: italicStyle),
        );
      }

      cursor = match.end;
    }

    if (cursor < sanitized.length) {
      final tail = sanitized.substring(cursor);
      final openBoldIdx = tail.indexOf('**');
      final openCodeIdx = tail.indexOf('`');

      if (openBoldIdx >= 0 && (openCodeIdx < 0 || openBoldIdx < openCodeIdx)) {
        final before = _scrubStrayMarkdown(tail.substring(0, openBoldIdx));
        final after = _scrubStrayMarkdown(tail.substring(openBoldIdx + 2));
        if (before.isNotEmpty) {
          spans.add(TextSpan(text: before, style: baseStyle));
        }
        if (after.isNotEmpty) {
          spans.add(TextSpan(text: after, style: boldStyle));
        }
      } else if (openCodeIdx >= 0) {
        final before = _scrubStrayMarkdown(tail.substring(0, openCodeIdx));
        final after = _scrubStrayMarkdown(tail.substring(openCodeIdx + 1));
        if (before.isNotEmpty) {
          spans.add(TextSpan(text: before, style: baseStyle));
        }
        if (after.isNotEmpty) {
          spans.add(TextSpan(text: after, style: codeStyle));
        }
      } else {
        final cleanTail = _scrubStrayMarkdown(tail);
        if (cleanTail.isNotEmpty) {
          spans.add(TextSpan(text: cleanTail, style: baseStyle));
        }
      }
    }

    if (appendCursor) {
      spans.add(
        TextSpan(
          text: '▌',
          style: baseStyle.copyWith(color: palette.brand),
        ),
      );
    }

    if (spans.isEmpty) {
      spans.add(TextSpan(text: _scrubStrayMarkdown(raw), style: baseStyle));
    }

    return spans;
  }

  static void _emitBoldWithCode(
    String content, {
    required List<InlineSpan> spans,
    required TextStyle boldStyle,
    required TextStyle boldCodeStyle,
  }) {
    var cursor = 0;
    for (final m in _inlineCodeRe.allMatches(content)) {
      if (m.start > cursor) {
        final part = _scrubStrayMarkdown(content.substring(cursor, m.start));
        if (part.isNotEmpty) {
          spans.add(TextSpan(text: part, style: boldStyle));
        }
      }
      final code = m.group(1);
      if (code != null && code.isNotEmpty) {
        spans.add(TextSpan(text: code, style: boldCodeStyle));
      }
      cursor = m.end;
    }
    if (cursor < content.length) {
      final tail = _scrubStrayMarkdown(content.substring(cursor));
      if (tail.isNotEmpty) {
        spans.add(TextSpan(text: tail, style: boldStyle));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final blocks = _parseBlocks(text);
    final bodyStyle = AppTypography.body.copyWith(
      fontSize: 14.5,
      color: palette.ink,
      height: 1.5,
    );
    final headingStyle = AppTypography.label.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: palette.ink,
      letterSpacing: -0.1,
      height: 1.3,
    );

    if (blocks.isEmpty) {
      final fallback = Text.rich(
        TextSpan(
          children: _parseInlineSpans(
            text,
            baseStyle: bodyStyle,
            palette: palette,
            appendCursor: showCursor,
          ),
        ),
      );
      return selectable ? SelectionArea(child: fallback) : fallback;
    }

    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final isFirst = i == 0;
      final isLast = i == blocks.length - 1;
      final prevType = i > 0 ? blocks[i - 1].type : null;

      switch (block.type) {
        case _MdBlockType.divider:
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: palette.line),
            ),
          );

        case _MdBlockType.heading:
          children.add(
            Padding(
              padding: EdgeInsets.only(top: isFirst ? 0 : 10, bottom: 4),
              child: Text.rich(
                TextSpan(
                  children: _parseInlineSpans(
                    block.text,
                    baseStyle: headingStyle,
                    palette: palette,
                    appendCursor: isLast && showCursor,
                  ),
                ),
              ),
            ),
          );

        case _MdBlockType.bullet:
          final topGap = isFirst
              ? 0.0
              : (prevType == _MdBlockType.heading ? 0.0 : 4.0);
          children.add(
            Padding(
              padding: EdgeInsets.only(top: topGap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 14,
                    height: 21,
                    child: Center(
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: palette.brand.withValues(alpha: 0.72),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: _parseInlineSpans(
                          block.text,
                          baseStyle: bodyStyle,
                          palette: palette,
                          appendCursor: isLast && showCursor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

        case _MdBlockType.numbered:
          final topGap = isFirst
              ? 0.0
              : (prevType == _MdBlockType.heading ? 0.0 : 5.0);
          children.add(
            Padding(
              padding: EdgeInsets.only(top: topGap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    margin: const EdgeInsets.only(top: 1),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: palette.line, width: 0.75),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      block.marker ?? '1',
                      style: AppTypography.monoSmall.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                        height: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: _parseInlineSpans(
                          block.text,
                          baseStyle: bodyStyle,
                          palette: palette,
                          appendCursor: isLast && showCursor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

        case _MdBlockType.paragraph:
          final topGap = isFirst
              ? 0.0
              : (prevType == _MdBlockType.heading ? 0.0 : 6.0);
          children.add(
            Padding(
              padding: EdgeInsets.only(top: topGap),
              child: Text.rich(
                TextSpan(
                  children: _parseInlineSpans(
                    block.text,
                    baseStyle: bodyStyle,
                    palette: palette,
                    appendCursor: isLast && showCursor,
                  ),
                ),
              ),
            ),
          );
      }
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );

    return selectable ? SelectionArea(child: column) : column;
  }
}

/// Small circular RAM-usage donut for the chat sidebar header.
class _RamDonut extends StatelessWidget {
  const _RamDonut({
    required this.fraction,
    required this.accent,
    required this.track,
    required this.size,
  });

  final double fraction;
  final Color accent;
  final Color track;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RamDonutPainter(
          fraction: fraction,
          accent: accent,
          track: track,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${(fraction * 100).round()}%',
                maxLines: 1,
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RamDonutPainter extends CustomPainter {
  _RamDonutPainter({
    required this.fraction,
    required this.accent,
    required this.track,
  });

  final double fraction;
  final Color accent;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.11;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.shortestSide - stroke) / 2;

    final bgPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708, // -pi/2, start at 12 o'clock
      fraction.clamp(0.0, 1.0) * 6.2832,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(_RamDonutPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.accent != accent ||
      oldDelegate.track != track;
}
