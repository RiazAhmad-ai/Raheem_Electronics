import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../services/update_service.dart';
import '../theme/app_theme.dart';

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateInfo info,
) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AppUpdateDialog(info: info),
  );
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({required this.info});

  final AppUpdateInfo info;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  bool _isDownloading = false;
  double _progress = 0;
  String? _error;

  Future<void> _downloadAndInstall() async {
    if (widget.info.downloadUrl.isEmpty) {
      setState(() => _error = 'Update feed is missing the installer downloadUrl.');
      return;
    }
    setState(() {
      _isDownloading = true;
      _progress = 0;
      _error = null;
    });
    try {
      final file = await UpdateService.downloadInstaller(
        widget.info.downloadUrl,
        version: widget.info.version,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      await UpdateService.launchInstallerAndExit(file);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _error = 'Download failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.system_update_alt_rounded, color: AppTheme.primary),
          SizedBox(width: 10),
          Text('New Update Available!'),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Current: v$kAppVersion',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                  Text(
                    'New: v${widget.info.version}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.info.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'What’s New:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: SingleChildScrollView(
                  child: Text(
                    widget.info.notes,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
            if (_isDownloading) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(value: _progress > 0 ? _progress : null),
              const SizedBox(height: 6),
              Text(
                _progress > 0
                    ? 'Downloading installer... ${(_progress * 100).toStringAsFixed(0)}%'
                    : 'Downloading installer...',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (_error != null && widget.info.downloadUrl.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () =>
                UpdateService.openDownloadInBrowser(widget.info.downloadUrl),
            icon: const Icon(Icons.open_in_browser_rounded, size: 17),
            label: const Text('Download in Browser'),
          ),
        TextButton(
          onPressed: _isDownloading ? null : () => Navigator.of(context).pop(),
          child: const Text('Later'),
        ),
        FilledButton.icon(
          onPressed: _isDownloading ? null : _downloadAndInstall,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Download & Install'),
        ),
      ],
    );
  }
}
