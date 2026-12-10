import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/app_info.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.downloadUrl,
    this.notes = '',
    required this.isNewer,
  });

  final String version;
  final String downloadUrl;
  final String notes;
  final bool isNewer;
}

class UpdateService {
  /// Checks [feedUrl] for a newer version.
  ///
  /// Supports both:
  /// 1. Custom `version.json`: `{"version": "0.2.0", "downloadUrl": "...", "notes": "..."}`
  /// 2. GitHub Releases API: `https://api.github.com/repos/<user>/<repo>/releases/latest`
  static Future<AppUpdateInfo> checkForUpdate(String feedUrl) async {
    final primaryUrl = feedUrl.trim();
    try {
      return await _fetchUpdateFromUrl(primaryUrl);
    } catch (e) {
      if (primaryUrl != kFallbackUpdateFeedUrl) {
        try {
          return await _fetchUpdateFromUrl(kFallbackUpdateFeedUrl);
        } catch (_) {}
      }
      rethrow;
    }
  }

  static Future<AppUpdateInfo> _fetchUpdateFromUrl(String feedUrl) async {
    final uri = Uri.tryParse(feedUrl.trim());
    if (uri == null || !uri.hasScheme || (!uri.isScheme('https') && !uri.isScheme('http'))) {
      throw ArgumentError('Please enter a valid http/https Update Feed URL.');
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    String body;
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'Raheem-Electronics-Updater/$kAppVersion');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 10));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Update server returned HTTP ${response.statusCode}',
          uri: uri,
        );
      }

      body = await utf8.decodeStream(response);
    } on HandshakeException {
      if (!Platform.isWindows) rethrow;
      final result = await Process.run(
        'curl.exe',
        [
          '-fsSL',
          '--ssl-no-revoke',
          '-H',
          'Accept: application/json',
          '-A',
          'Raheem-Electronics-Updater/$kAppVersion',
          uri.toString(),
        ],
      );
      if (result.exitCode != 0) {
        throw HttpException(
          'Update check failed (${result.stderr.toString().trim()})',
          uri: uri,
        );
      }
      body = result.stdout.toString();
    } finally {
      client.close();
    }

    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid update JSON format.');
    }

    // 1) GitHub Releases (Web JSON or API) format
    if (decoded.containsKey('tag_name')) {
      final rawTag = (decoded['tag_name'] as String? ?? '').trim();
      final version = _normalizeVersion(rawTag);
      final notes = (decoded['body'] as String? ?? '').trim();
      final assets = decoded['assets'];
      String downloadUrl = '';
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final url = (asset['browser_download_url'] as String? ?? '').trim();
            if (url.toLowerCase().endsWith('.exe')) {
              downloadUrl = url;
              break;
            }
            if (downloadUrl.isEmpty && url.isNotEmpty) {
              downloadUrl = url;
            }
          }
        }
      }
      if (downloadUrl.isEmpty && rawTag.isNotEmpty) {
        final match = RegExp(
          r'github\.com/([^/]+/[^/]+)/',
        ).firstMatch(uri.toString());
        final repoSlug = match?.group(1) ?? 'RiazAhmad-ai/Raheem_Electronics';
        downloadUrl =
            'https://github.com/$repoSlug/releases/download/$rawTag/Raheem_Electronics_Setup.exe';
      }
      return AppUpdateInfo(
        version: version,
        downloadUrl: downloadUrl,
        notes: notes,
        isNewer: isNewerVersion(version, kAppVersion),
      );
    }

    // 2) Custom version.json format
    final rawVersion = (decoded['version'] as String? ?? '').trim();
    final version = _normalizeVersion(rawVersion);
    final downloadUrl =
        (decoded['downloadUrl'] as String? ??
                decoded['download_url'] as String? ??
                decoded['url'] as String? ??
                '')
            .trim();
    final notes = (decoded['notes'] as String? ?? '').trim();

    if (version.isEmpty) {
      throw const FormatException('Update JSON is missing the "version" field.');
    }

    return AppUpdateInfo(
      version: version,
      downloadUrl: downloadUrl,
      notes: notes,
      isNewer: isNewerVersion(version, kAppVersion),
    );
  }

  static Future<File> downloadInstaller(
    String downloadUrl, {
    required String version,
    void Function(double progress)? onProgress,
  }) async {
    final uri = Uri.parse(downloadUrl.trim());
    final ext = p.extension(uri.path).isNotEmpty ? p.extension(uri.path) : '.exe';
    final safeVer = version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final file = File(
      p.join(
        Directory.systemTemp.path,
        'Raheem_Electronics_Update_$safeVer$ext',
      ),
    );

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'Raheem-Electronics-Updater/$kAppVersion');
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Download failed with HTTP ${response.statusCode}',
          uri: uri,
        );
      }

      final totalBytes = response.contentLength;
      int received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0) {
            onProgress?.call((received / totalBytes).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      onProgress?.call(1.0);
      return file;
    } on HandshakeException {
      if (!Platform.isWindows) rethrow;
      // Fallback to Windows native curl.exe (uses Windows OS Schannel cert store).
      final result = await Process.run(
        'curl.exe',
        [
          '-fSL',
          '--ssl-no-revoke',
          '-A',
          'Raheem-Electronics-Updater/$kAppVersion',
          '-o',
          file.path,
          uri.toString(),
        ],
      );
      if (result.exitCode != 0 || !await file.exists()) {
        throw HttpException(
          'Download failed (${result.stderr.toString().trim()})',
          uri: uri,
        );
      }
      onProgress?.call(1.0);
      return file;
    } finally {
      client.close();
    }
  }

  static Future<void> openDownloadInBrowser(String downloadUrl) async {
    final trimmed = downloadUrl.trim();
    if (trimmed.isEmpty) return;
    if (Platform.isWindows) {
      await Process.start(
        'cmd',
        ['/c', 'start', '', trimmed],
        mode: ProcessStartMode.detached,
      );
    }
  }

  static Future<void> launchInstallerAndExit(File installerFile) async {
    if (Platform.isWindows) {
      final path = installerFile.path;
      if (path.toLowerCase().endsWith('.exe')) {
        await Process.start(path, const [], mode: ProcessStartMode.detached);
        exit(0);
      } else {
        await Process.start('explorer.exe', ['/select,', path], mode: ProcessStartMode.detached);
      }
    }
  }

  static String _normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plusIdx = v.indexOf('+');
    if (plusIdx != -1) {
      v = v.substring(0, plusIdx);
    }
    return v;
  }

  static bool isNewerVersion(String remote, String current) {
    final rParts = _parseParts(remote);
    final cParts = _parseParts(current);
    final maxLen = rParts.length > cParts.length ? rParts.length : cParts.length;
    for (int i = 0; i < maxLen; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return false;
  }

  static List<int> _parseParts(String raw) {
    return _normalizeVersion(raw)
        .split('.')
        .map((s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }
}
