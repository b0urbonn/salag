import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../platform/android_bridge.dart';
import 'guardia_ai_models.dart';

@immutable
class ModelDownloadProgress {
  const ModelDownloadProgress({
    required this.bytesWritten,
    required this.totalBytes,
  });

  final int bytesWritten;
  final int totalBytes;

  double get fraction =>
      totalBytes > 0 ? (bytesWritten / totalBytes).clamp(0.0, 1.0) : 0.0;
}

class ModelDownloadTask {
  ModelDownloadTask({
    required this.future,
    required this.cancel,
  });

  final Future<String> future;
  final VoidCallback cancel;
}

@immutable
class ModelCompatibility {
  const ModelCompatibility({
    required this.canRun,
    required this.level,
    this.warning = '',
  });

  final bool canRun;

  /// `'optimal'`, `'good'`, `'poor'`, or `'incompatible'`.
  final String level;
  final String warning;
}

/// On-device `.litertlm` brain download, integrity verification, storage check,
/// and crash-recovery load guard for Guardia.
class LocalModelManager {
  LocalModelManager({
    Future<Directory> Function()? docsDirProvider,
  }) : _docsDirProvider = docsDirProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _docsDirProvider;
  static const String _modelsSubdir = 'llm-models';

  Future<Directory> _modelsDir() async {
    final base = await _docsDirProvider();
    return Directory('${base.path}${Platform.pathSeparator}$_modelsSubdir');
  }

  Future<File> _modelFile(LocalLlmModelSpec spec) async {
    final dir = await _modelsDir();
    return File('${dir.path}${Platform.pathSeparator}${spec.fileName}');
  }

  Future<File> _markerFile(LocalLlmModelSpec spec) async {
    final dir = await _modelsDir();
    return File('${dir.path}${Platform.pathSeparator}${spec.fileName}.complete');
  }

  Future<File> _loadGuardFile() async {
    final dir = await _modelsDir();
    return File('${dir.path}${Platform.pathSeparator}load-attempt.guard');
  }

  Future<String> getModelPath(LocalLlmModelSpec spec) async {
    final file = await _modelFile(spec);
    return file.path;
  }

  Future<bool> isModelDownloaded(LocalLlmModelSpec spec) async {
    try {
      final f = await _modelFile(spec);
      if (!await f.exists()) return false;
      final size = await f.length();
      if (size <= 0) return false;
      final marker = await _markerFile(spec);
      if (await marker.exists()) {
        final expected = int.tryParse((await marker.readAsString()).trim());
        if (expected != null && expected > 0) {
          return size == expected;
        }
      }
      return size > (spec.sizeBytes * 0.97);
    } catch (_) {
      return false;
    }
  }

  Future<List<String>> listDownloadedModelIds() async {
    final ids = <String>[];
    for (final spec in kGuardiaLocalModels) {
      if (await isModelDownloaded(spec)) {
        ids.add(spec.id);
      }
    }
    return ids;
  }

  Future<void> deleteModel(LocalLlmModelSpec spec) async {
    try {
      final f = await _modelFile(spec);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    try {
      final m = await _markerFile(spec);
      if (await m.exists()) await m.delete();
    } catch (_) {}
  }

  Future<void> beginLoadAttempt(String backend) async {
    try {
      final dir = await _modelsDir();
      if (!await dir.exists()) await dir.create(recursive: true);
      final guard = await _loadGuardFile();
      await guard.writeAsString(backend, flush: true);
    } catch (_) {}
  }

  Future<void> endLoadAttempt() async {
    try {
      final guard = await _loadGuardFile();
      if (await guard.exists()) await guard.delete();
    } catch (_) {}
  }

  Future<String?> getCrashedLoadBackend() async {
    try {
      final guard = await _loadGuardFile();
      if (await guard.exists()) {
        final v = (await guard.readAsString()).trim();
        return v.isEmpty ? 'unknown' : v;
      }
    } catch (_) {}
    return null;
  }

  ModelCompatibility checkCompatibility(
    LocalLlmModelSpec spec,
    LlmDeviceInfo device,
  ) {
    final freeBytes = device.availableDiskBytes;
    if (freeBytes > 0 && freeBytes < spec.sizeBytes + 500 * 1024 * 1024) {
      return ModelCompatibility(
        canRun: false,
        level: 'incompatible',
        warning:
            'Needs ${spec.sizeLabel} plus 500 MB free space (${device.availableDiskGb.toStringAsFixed(1)} GB available).',
      );
    }

    final ramGb = device.totalRamGb;
    if (ramGb <= 0) {
      return ModelCompatibility(
        canRun: true,
        level: spec.minRamGb <= 3 ? 'good' : 'poor',
        warning: spec.minRamGb >= 6
            ? 'Best on phones with ${spec.minRamGb} GB+ RAM.'
            : '',
      );
    }
    if (ramGb < spec.minRamGb) {
      return ModelCompatibility(
        canRun: true,
        level: 'poor',
        warning:
            'Device has ${ramGb.toStringAsFixed(1)} GB RAM (recommends ${spec.minRamGb} GB+). May run slowly.',
      );
    }
    if (ramGb >= spec.minRamGb + 2) {
      return const ModelCompatibility(canRun: true, level: 'optimal');
    }
    return const ModelCompatibility(canRun: true, level: 'good');
  }

  /// Streams a `.litertlm` brain directly to disk with cancel support and
  /// strict Content-Length verification before writing `.complete`.
  ModelDownloadTask startDownload(
    LocalLlmModelSpec spec, {
    String? hfToken,
    ValueChanged<ModelDownloadProgress>? onProgress,
  }) {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    var cancelled = false;

    void cancel() {
      cancelled = true;
      client.close(force: true);
    }

    final future = () async {
      final dir = await _modelsDir();
      if (!await dir.exists()) await dir.create(recursive: true);

      await deleteModel(spec);
      final dest = await _modelFile(spec);
      final partFile = File('${dest.path}.part');
      if (await partFile.exists()) await partFile.delete();

      IOSink? sink;
      try {
        final uri = Uri.parse(spec.url);
        final request = await client.getUrl(uri);
        request.followRedirects = true;
        request.maxRedirects = 8;
        final trimmedToken = hfToken?.trim() ?? '';
        if (trimmedToken.isNotEmpty) {
          request.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer $trimmedToken',
          );
        }
        final response = await request.close().timeout(
              const Duration(seconds: 45),
            );

        if (response.statusCode == 401 || response.statusCode == 403) {
          throw Exception(
            'This brain requires a Hugging Face read token after accepting its license.',
          );
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('Download failed (HTTP ${response.statusCode}).');
        }

        final serverTotal = response.contentLength;
        final expectedTotal = serverTotal > 0 ? serverTotal : spec.sizeBytes;
        sink = partFile.openWrite();
        var written = 0;
        var bytesSinceFlush = 0;
        var lastEmitMs = 0;
        const int flushIntervalBytes = 2 * 1024 * 1024;

        await for (final chunk
            in response.timeout(const Duration(seconds: 45))) {
          if (cancelled) {
            throw Exception('Download cancelled.');
          }
          sink.add(chunk);
          written += chunk.length;
          bytesSinceFlush += chunk.length;
          if (bytesSinceFlush >= flushIntervalBytes) {
            await sink.flush();
            bytesSinceFlush = 0;
          }
          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - lastEmitMs >= 160 || written >= expectedTotal) {
            lastEmitMs = now;
            onProgress?.call(
              ModelDownloadProgress(
                bytesWritten: written,
                totalBytes: expectedTotal,
              ),
            );
          }
        }

        await sink.flush();
        await sink.close();
        sink = null;

        if (cancelled) throw Exception('Download cancelled.');

        final finalSize = await partFile.length();
        final complete = finalSize > 0 &&
            (serverTotal > 0
                ? finalSize == serverTotal
                : finalSize > spec.sizeBytes * 0.97);
        if (!complete) {
          if (await partFile.exists()) await partFile.delete();
          throw Exception('Download incomplete. Please try again.');
        }

        await partFile.rename(dest.path);
        final marker = await _markerFile(spec);
        await marker.writeAsString('$finalSize', flush: true);
        return dest.path;
      } catch (e) {
        try {
          await sink?.close();
        } catch (_) {}
        try {
          if (await partFile.exists()) await partFile.delete();
        } catch (_) {}
        rethrow;
      } finally {
        client.close();
      }
    }();

    return ModelDownloadTask(future: future, cancel: cancel);
  }
}
