import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'main.dart';

typedef DynamicMap = Map<String, dynamic>;

const String _githubRepo = String.fromEnvironment('GITHUB_REPO');

class AppUpdater {
  static bool _checkedOnLaunch = false;

  static Future<DynamicMap> getInstalledVersion() async {
    try {
      final res = await nativeChannel.invokeMethod('getAppVersion');
      if (res is Map) {
        return {
          'versionName': (res['versionName'] ?? '1.0.0').toString(),
          'versionCode': (res['versionCode'] as num?)?.toInt() ?? 1,
        };
      }
    } catch (_) {}
    return {'versionName': '1.0.0', 'versionCode': 1};
  }

  static Future<void> checkForUpdate(
    BuildContext context, {
    bool silent = false,
  }) async {
    if (silent && _checkedOnLaunch) return;
    if (silent) _checkedOnLaunch = true;

    final current = await getInstalledVersion();
    final int currentCode = current['versionCode'] as int;

    int latestCode = currentCode;
    String latestVersion = current['versionName'] as String;
    String downloadUrl = '';
    String releaseNotes = 'New classes, PDF sheets, and performance updates.';

    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: rtdbUrl,
      );
      final snap = await db.ref('app_update').get();
      final raw = snap.value;
      if (raw is Map) {
        final fbCode = int.tryParse((raw['versionCode'] ?? '0').toString()) ?? 0;
        final fbUrl = (raw['apkUrl'] ?? '').toString().trim();
        if (fbCode > latestCode && fbUrl.isNotEmpty) {
          latestCode = fbCode;
          latestVersion = (raw['versionName'] ?? '1.0.$fbCode').toString();
          downloadUrl = fbUrl;
          if ((raw['notes'] ?? '').toString().trim().isNotEmpty) {
            releaseNotes = raw['notes'].toString().trim();
          }
        }
      }
    } catch (_) {}

    if (_githubRepo.isNotEmpty) {
      try {
        final res = await http.get(
          Uri.parse('https://api.github.com/repos/$_githubRepo/releases/latest'),
          headers: {'Accept': 'application/vnd.github+json'},
        );
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as DynamicMap;
          final tag = (data['tag_name'] ?? '').toString();
          final numMatch = RegExp(r'(\d+)$').firstMatch(tag);
          final ghCode =
              numMatch != null ? int.tryParse(numMatch.group(1)!) ?? 0 : 0;

          final assets = data['assets'];
          String assetUrl = '';
          if (assets is List) {
            for (final a in assets) {
              if (a is Map &&
                  (a['name'] ?? '').toString().toLowerCase().endsWith('.apk')) {
                assetUrl = (a['browser_download_url'] ?? '').toString();
                break;
              }
            }
          }

          if (ghCode > latestCode && assetUrl.isNotEmpty) {
            latestCode = ghCode;
            latestVersion = tag.replaceFirst(RegExp(r'^v'), '');
            downloadUrl = assetUrl;
            final body = (data['body'] ?? '').toString().trim();
            if (body.isNotEmpty) releaseNotes = body;
          }
        }
      } catch (_) {}
    }

    if (!context.mounted) return;

    if (latestCode > currentCode && downloadUrl.isNotEmpty) {
      _showUpdateDialog(
        context,
        latestVersion: latestVersion,
        releaseNotes: releaseNotes,
        downloadUrl: downloadUrl,
      );
    } else if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF12091E),
          content: Text(
            '✅ You are using the latest version (v${current['versionName']})',
            style: const TextStyle(color: Color(0xFF00C988)),
          ),
        ),
      );
    }
  }

  static void _showUpdateDialog(
    BuildContext context, {
    required String latestVersion,
    required String releaseNotes,
    required String downloadUrl,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF12091E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF00C988)),
        ),
        title: Row(
          children: [
            const Icon(Icons.system_update_rounded, color: Color(0xFF00C988)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Update Available (v$latestVersion)',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          releaseNotes,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Later', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00C988),
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _downloadAndInstall(context, downloadUrl);
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Update Now',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  static Future<void> _downloadAndInstall(
    BuildContext context,
    String rawUrl,
  ) async {
    String url = rawUrl.trim();
    final driveMatch =
        RegExp(r'drive\.google\.com/file/d/([a-zA-Z0-9_-]+)').firstMatch(url);
    if (driveMatch != null) {
      url =
          'https://drive.google.com/uc?export=download&id=${driveMatch.group(1)}';
    }

    double progress = 0;
    StateSetter? dialogSetState;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          dialogSetState = setState;
          final pct = (progress * 100).clamp(0, 100).toInt();
          return AlertDialog(
            backgroundColor: const Color(0xFF12091E),
            title: const Text(
              'Downloading Update...',
              style: TextStyle(color: Color(0xFF00C988), fontSize: 16),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(
                  value: progress > 0 ? progress : null,
                  color: const Color(0xFF00C988),
                  backgroundColor: Colors.white12,
                ),
                const SizedBox(height: 12),
                Text(
                  progress > 0 ? '$pct% downloaded' : 'Connecting...',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          );
        },
      ),
    );

    final client = http.Client();
    try {
      final cachePath = await nativeChannel.invokeMethod('getCacheDir') as String;
      final apkFile = File('$cachePath/deblevate_update.apk');
      if (await apkFile.exists()) {
        await apkFile.delete
