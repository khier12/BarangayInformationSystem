import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

enum InAppInstallStatus {
  launched,
  permissionRequired,
}

class UpdateCancelledException implements Exception {
  const UpdateCancelledException();
}

class InAppUpdateException implements Exception {
  const InAppUpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Streams the signed Kay-Anlog Connect APK directly inside the app and
/// hands it to Android's native package installer via FileProvider — no browser needed.
class InAppUpdater {
  const InAppUpdater._();

  static const MethodChannel _channel = MethodChannel('com.example.kaconnect/updater');

  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> canInstallPackages() async {
    if (!isSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('canInstallPackages')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> restartApp() async {
    if (!isSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('restartApp')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> downloadApk({
    required String url,
    required void Function(double? progress, int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
    http.Client? client,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      throw const InAppUpdateException('Invalid update download URL.');
    }

    final targetPath = await _channel.invokeMethod<String>('getUpdateFilePath');
    if (targetPath == null || targetPath.isEmpty) {
      throw const InAppUpdateException('Unable to prepare temporary update storage.');
    }

    final partFile = File('$targetPath.part');
    final targetFile = File(targetPath);
    if (await partFile.exists()) {
      await partFile.delete();
    }

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    IOSink? sink;

    try {
      final request = http.Request('GET', uri)
        ..headers['Accept'] = 'application/vnd.android.package-archive, */*';
      final response = await httpClient.send(request).timeout(const Duration(seconds: 30));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw InAppUpdateException(
          'Update server returned HTTP ${response.statusCode}. Please try again.',
        );
      }

      final totalBytes = response.contentLength ?? 0;
      var receivedBytes = 0;
      var verifiedZipHeader = false;
      final headerBytes = <int>[];

      sink = partFile.openWrite();

      await for (final chunk in response.stream.timeout(const Duration(seconds: 45))) {
        if (isCancelled != null && isCancelled()) {
          throw const UpdateCancelledException();
        }

        if (!verifiedZipHeader && chunk.isNotEmpty) {
          for (final byte in chunk) {
            if (headerBytes.length < 2) {
              headerBytes.add(byte);
            } else {
              break;
            }
          }
          if (headerBytes.length >= 2) {
            // Valid APK files are ZIP archives starting with 'PK' (0x50 0x4B).
            if (headerBytes[0] != 0x50 || headerBytes[1] != 0x4B) {
              throw const InAppUpdateException(
                'Downloaded update file was invalid. Please try again in a moment.',
              );
            }
            verifiedZipHeader = true;
          }
        }

        sink.add(chunk);
        receivedBytes += chunk.length;
        final progress = totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : null;
        onProgress(progress, receivedBytes, totalBytes);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (!verifiedZipHeader || receivedBytes == 0) {
        throw const InAppUpdateException('Update download was incomplete. Please try again.');
      }

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetPath);
      return targetPath;
    } on UpdateCancelledException {
      await _cleanup(sink, partFile);
      rethrow;
    } on InAppUpdateException {
      await _cleanup(sink, partFile);
      rethrow;
    } on TimeoutException {
      await _cleanup(sink, partFile);
      throw const InAppUpdateException(
        'Download timed out. Please check your internet connection and try again.',
      );
    } on SocketException {
      await _cleanup(sink, partFile);
      throw const InAppUpdateException(
        'Unable to reach the update server. Please check your internet connection.',
      );
    } catch (e) {
      await _cleanup(sink, partFile);
      throw InAppUpdateException('Update download failed: $e');
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static Future<InAppInstallStatus> installApk(String filePath) async {
    try {
      final result = await _channel.invokeMethod<String>('installApk', {'path': filePath});
      if (result == 'permission_required') {
        return InAppInstallStatus.permissionRequired;
      }
      return InAppInstallStatus.launched;
    } on PlatformException catch (e) {
      throw InAppUpdateException(e.message ?? 'Could not open Android app installer.');
    }
  }

  static String formatMegabytes(int bytes) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  static Future<void> _cleanup(IOSink? sink, File partFile) async {
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (await partFile.exists()) {
        await partFile.delete();
      }
    } catch (_) {}
  }
}
