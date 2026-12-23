import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'core/card/warning_card_renderer.dart';
import 'core/models/scam_models.dart';
import 'core/platform/android_bridge.dart';
import 'core/rules/scam_analyzer.dart';
import 'core/storage/local_store.dart';
import 'screens/check_screen.dart';
import 'screens/learn_history_screen.dart';
import 'screens/result_screen.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';
import 'widgets/floating_pill_nav.dart';

/// Root Hinto Muna application with optional dependency injection for
/// deterministic testing, offline persistence, Big-Text scaling, and Android
/// share-sheet intake routing.
class HintoMunaApp extends StatefulWidget {
  const HintoMunaApp({
    super.key,
    this.analyzer,
    this.store,
    this.androidBridge,
    this.warningCardRenderer,
  });

  final ScamAnalyzer? analyzer;
  final LocalStore? store;
  final AndroidBridge? androidBridge;
  final WarningCardRenderer? warningCardRenderer;

  @override
  State<HintoMunaApp> createState() => _HintoMunaAppState();
}

class _HintoMunaAppState extends State<HintoMunaApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final TextEditingController _checkController = TextEditingController();

  late final LocalStore _store;
  late final AndroidBridge _bridge;
  late final WarningCardRenderer _warningCardRenderer;
  late final bool _ownsBridge;

  Future<ScamAnalyzer>? _analyzerFuture;
  ScamAnalyzer? _analyzer;
  StreamSubscription<String>? _shareSubscription;

  int _tabIndex = 0;
  bool _senderImpersonationConfirmed = false;
  List<AnalysisResult> _history = const [];
  AppSettings _settings = const AppSettings();
  final ValueNotifier<bool> _bigTextNotifier = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? LocalStore();
    _ownsBridge = widget.androidBridge == null;
    _bridge = widget.androidBridge ?? AndroidBridge();
    _warningCardRenderer =
        widget.warningCardRenderer ?? const WarningCardRenderer();
    _analyzer = widget.analyzer;

    _initialize();
  }

  Future<void> _initialize() async {
    _analyzerFuture = _loadAnalyzer();

    final results = await Future.wait<Object?>([
      _analyzerFuture!,
      _store.loadHistory(),
      _store.loadSettings(),
    ]);

    if (!mounted) return;
    final loadedSettings = results[2] as AppSettings;
    _bigTextNotifier.value = loadedSettings.bigTextMode;
    setState(() {
      _analyzer = results[0] as ScamAnalyzer;
      _history = results[1] as List<AnalysisResult>;
      _settings = loadedSettings;
    });

    _shareSubscription =
        _bridge.incomingSharedTextStream.listen(_handleIncomingSharedText);

    final initialShared = await _bridge.consumeInitialSharedText();
    if (mounted && initialShared != null && initialShared.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _handleIncomingSharedText(initialShared);
        }
      });
    }
  }

  Future<ScamAnalyzer> _loadAnalyzer() async {
    if (widget.analyzer != null) return widget.analyzer!;
    try {
      return await ScamAnalyzer.fromAsset();
    } catch (_) {
      return ScamAnalyzer.fromJsonString('{}');
    }
  }

  Future<ScamAnalyzer> _ensureAnalyzer() async {
    if (_analyzer != null) return _analyzer!;
    final loaded = await (_analyzerFuture ?? _loadAnalyzer());
    _analyzer = loaded;
    return loaded;
  }

  Future<void> _handleIncomingSharedText(String sharedText) async {
    final trimmed = sharedText.trim();
    if (trimmed.isEmpty) return;

    _checkController.text = trimmed;
    if (mounted) {
      setState(() {
        _senderImpersonationConfirmed = false;
        _tabIndex = 0;
      });
    }

    await _analyzeAndOpen(
      trimmed,
      senderImpersonationConfirmed: false,
      source: 'share',
      replaceExistingResult: true,
    );
  }

  Future<void> _analyzeCurrentInput() async {
    final text = _checkController.text.trim();
    if (text.isEmpty) return;

    await _analyzeAndOpen(
      text,
      senderImpersonationConfirmed: _senderImpersonationConfirmed,
      source: 'paste',
    );
  }

  Future<void> _runSampleScam(SampleScamItem sample) async {
    _checkController.text = sample.message;
    setState(() {
      _senderImpersonationConfirmed = false;
      _tabIndex = 0;
    });
    await _analyzeAndOpen(
      sample.message,
      senderImpersonationConfirmed: false,
      source: 'sample',
    );
  }

  Future<void> _analyzeAndOpen(
    String rawText, {
    required bool senderImpersonationConfirmed,
    required String source,
    bool replaceExistingResult = false,
  }) async {
    final analyzer = await _ensureAnalyzer();
    final result = analyzer.analyze(
      rawText,
      senderImpersonationConfirmed: senderImpersonationConfirmed,
      source: source,
    );
    final updatedHistory = await _store.saveCheck(result);
    if (!mounted) return;
    setState(() {
      _history = updatedHistory;
    });
    _pushResultScreen(result, replaceExisting: replaceExistingResult);
  }

  Future<AnalysisResult> _reanalyzeWithImpersonation(
    AnalysisResult current,
    bool impersonationConfirmed,
  ) async {
    final analyzer = await _ensureAnalyzer();
    final updated = analyzer.analyze(
      current.originalText,
      senderImpersonationConfirmed: impersonationConfirmed,
      source: current.source,
    );
    await _store.deleteCheck(current.id);
    final nextHistory = await _store.saveCheck(updated);
    if (mounted) {
      setState(() {
        _history = nextHistory;
        if (_checkController.text.trim() == current.originalText.trim()) {
          _senderImpersonationConfirmed = impersonationConfirmed;
        }
      });
    }
    return updated;
  }

  void _pushResultScreen(
    AnalysisResult result, {
    bool replaceExisting = false,
  }) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    if (replaceExisting) {
      navigator.popUntil((route) => route.isFirst);
    }

    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ValueListenableBuilder<bool>(
            valueListenable: _bigTextNotifier,
            builder: (context, bigTextMode, _) {
              return ResultScreen(
                initialResult: result,
                bigTextMode: bigTextMode,
                onToggleBigText: _toggleBigTextMode,
                onToggleImpersonation: _reanalyzeWithImpersonation,
                warningCardRenderer: _warningCardRenderer,
                androidBridge: _bridge,
                onCheckAnother: _resetCheckInput,
              );
            },
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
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
    );
  }

  void _resetCheckInput() {
    _checkController.clear();
    setState(() {
      _senderImpersonationConfirmed = false;
      _tabIndex = 0;
    });
  }

  Future<void> _setBigTextMode(bool enabled) async {
    final next = _settings.copyWith(bigTextMode: enabled);
    _bigTextNotifier.value = enabled;
    setState(() => _settings = next);
    await _store.saveSettings(next);
  }

  void _toggleBigTextMode() {
    _setBigTextMode(!_settings.bigTextMode);
  }

  Future<void> _deleteHistoryItem(String id) async {
    final next = await _store.deleteCheck(id);
    if (!mounted) return;
    setState(() => _history = next);
  }

  Future<void> _clearHistory() async {
    await _store.clearHistory();
    if (!mounted) return;
    setState(() => _history = const []);
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    _checkController.dispose();
    _bigTextNotifier.dispose();
    if (_ownsBridge) {
      _bridge.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hinto Muna',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      theme: AppTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final baseScale = mq.textScaler.scale(1.0);
        final effectiveScaler = _settings.bigTextMode
            ? TextScaler.linear((baseScale * 1.22).clamp(1.0, 2.0))
            : mq.textScaler;

        return MediaQuery(
          data: mq.copyWith(textScaler: effectiveScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: _AppShell(
        tabIndex: _tabIndex,
        onTabSelected: (index) => setState(() => _tabIndex = index),
        historyCount: _history.length,
        checkScreen: CheckScreen(
          textController: _checkController,
          senderImpersonationConfirmed: _senderImpersonationConfirmed,
          onSenderImpersonationChanged: (value) =>
              setState(() => _senderImpersonationConfirmed = value),
          bigTextMode: _settings.bigTextMode,
          onToggleBigText: _toggleBigTextMode,
          onAnalyze: _analyzeCurrentInput,
          onRunSample: _runSampleScam,
          onClearInput: _resetCheckInput,
        ),
        learnHistoryScreen: LearnHistoryScreen(
          history: _history,
          settings: _settings,
          onBigTextChanged: _setBigTextMode,
          onOpenResult: _pushResultScreen,
          onDeleteHistoryItem: _deleteHistoryItem,
          onClearHistory: _clearHistory,
          onGoToCheckTab: () => setState(() => _tabIndex = 0),
          onTrySampleScam: _runSampleScam,
          androidBridge: _bridge,
        ),
      ),
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({
    required this.tabIndex,
    required this.onTabSelected,
    required this.historyCount,
    required this.checkScreen,
    required this.learnHistoryScreen,
  });

  final int tabIndex;
  final ValueChanged<int> onTabSelected;
  final int historyCount;
  final Widget checkScreen;
  final Widget learnHistoryScreen;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 100;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: tabIndex,
              children: [
                checkScreen,
                learnHistoryScreen,
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedSlide(
              duration: disableAnimations ? Duration.zero : AppDurations.nav,
              curve: Curves.easeOutCubic,
              offset: keyboardOpen ? const Offset(0, 1.4) : Offset.zero,
              child: AnimatedOpacity(
                duration: disableAnimations ? Duration.zero : AppDurations.nav,
                opacity: keyboardOpen ? 0 : 1,
                child: IgnorePointer(
                  ignoring: keyboardOpen,
                  child: FloatingPillNav(
                    currentIndex: tabIndex,
                    onSelected: onTabSelected,
                    historyCount: historyCount,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
