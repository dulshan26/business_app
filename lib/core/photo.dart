import 'package:flutter/material.dart';
import 'package:own/core/theme.dart';

/// A photo from the web that fills its box and fades in.
class Photo extends StatelessWidget {
  final String? url;
  final double? width;
  final double height;
  final IconData emptyIcon;

  const Photo({
    super.key,
    required this.url,
    required this.height,
    this.width,
    this.emptyIcon = Icons.add_a_photo_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final link = url ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: width,
        height: height,
        color: const Color(0xFFE9EEF5),
        child: link.startsWith('http')
            ? Image.network(
                link,
                fit: BoxFit.cover,
                // Decode near the size it is drawn at, not at full camera
                // size, so long lists stay fast.
                cacheHeight: (height * 2).round(),
                frameBuilder: (context, child, frame, isCached) =>
                    AnimatedOpacity(
                      opacity: frame == null && !isCached ? 0 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: child,
                    ),
                errorBuilder: (_, _, _) => _icon(Icons.broken_image_outlined),
              )
            : _icon(emptyIcon),
      ),
    );
  }

  Widget _icon(IconData icon) =>
      Icon(icon, size: height < 60 ? 22 : 32, color: AppColors.muted);
}

/// Opens [url] large, to pinch and zoom.
void showPhoto(BuildContext context, {required String url, String? title}) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          InteractiveViewer(
            maxScale: 4,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              semanticLabel: title,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(60),
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white,
                  size: 64,
                ),
              ),
            ),
          ),
          IconButton.filled(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    ),
  );
}
