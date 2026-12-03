import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

Future<void> showImagePreviewDialog(
  BuildContext context, {
  required String filePath,
  String? title,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              color: const Color(0xFF1E293B),
              child: Row(
                children: [
                  const Icon(
                    Icons.image_outlined,
                    color: Color(0xFF5EEAD4),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      (title != null && title.trim().isNotEmpty)
                          ? title
                          : 'Product Image',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Text(
                    'Scroll / Pinch to zoom',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: 'Close (Esc)',
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                minScale: 0.75,
                maxScale: 4.0,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Image.file(
                      File(filePath),
                      fit: BoxFit.contain,
                    ),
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

class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.resolvedFilePath,
    this.width,
    this.height,
    this.borderRadius = 10,
    this.iconSize = 40,
    this.productName,
    this.enablePreview = true,
  });

  static final Map<String, bool> _fileExistsCache = {};

  static bool _hasValidFile(String? path) {
    if (path == null || path.isEmpty) return false;
    final cached = _fileExistsCache[path];
    if (cached != null) return cached;
    if (_fileExistsCache.length > 500) {
      _fileExistsCache.clear();
    }
    final exists = File(path).existsSync();
    _fileExistsCache[path] = exists;
    return exists;
  }

  final String? resolvedFilePath;
  final double? width;
  final double? height;
  final double borderRadius;
  final double iconSize;
  final String? productName;
  final bool enablePreview;

  @override
  Widget build(BuildContext context) {
    final path = resolvedFilePath;
    final hasValidFile = _hasValidFile(path);
    final decodeWidth = ((width ?? 220) * 2).round().clamp(120, 600);

    final imageBox = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: width,
        height: height,
        color: const Color(0xFFF8FAFC),
        child: hasValidFile
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(path!),
                    fit: BoxFit.cover,
                    cacheWidth: decodeWidth,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) {
                      _fileExistsCache[path] = false;
                      return _placeholder();
                    },
                  ),
                  if (enablePreview)
                    Positioned(
                      right: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Icon(
                          Icons.zoom_in_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              )
            : _placeholder(),
      ),
    );

    if (!hasValidFile || !enablePreview) {
      return imageBox;
    }

    return Tooltip(
      message: 'Click to enlarge image',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => showImagePreviewDialog(
            context,
            filePath: path!,
            title: productName,
          ),
          child: imageBox,
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        border: Border.all(color: AppTheme.borderSubtle),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: Icon(
          Icons.electrical_services_rounded,
          size: iconSize,
          color: const Color(0xFF94A3B8),
        ),
      ),
    );
  }
}
