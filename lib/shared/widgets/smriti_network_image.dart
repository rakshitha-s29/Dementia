import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/theme/app_colors.dart';

/// Displays remote cached images or local file images with a calm fallback.
class SmritiImage extends StatelessWidget {
  const SmritiImage({
    super.key,
    required this.imageUrl,
    this.height = 200,
    this.width = double.infinity,
    this.borderRadius = 16,
    this.fallbackIcon = Icons.photo_rounded,
    this.fit = BoxFit.cover,
    this.viewable = false,
    this.viewerTitle,
  });

  final String? imageUrl;
  final double height;
  final double width;
  final double borderRadius;
  final IconData fallbackIcon;
  final BoxFit fit;

  /// Tapping opens the photo full screen, where it can be zoomed.
  final bool viewable;

  /// Shown at the top of the full-screen viewer.
  final String? viewerTitle;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    Widget child;

    if (url == null || url.isEmpty) {
      child = _fallback();
    } else if (kIsWeb && (url.startsWith('http://') || url.startsWith('https://'))) {
      // Web: the browser caches images itself; cached_network_image's web path
      // fell back to the placeholder without loading Storage URLs.
      child = Image.network(
        url,
        height: height,
        width: width,
        fit: fit,
        loadingBuilder: (_, image, progress) => progress == null
            ? image
            : Container(
                height: height,
                width: width,
                color: AppColors.primarySoft,
                child: const Center(child: CircularProgressIndicator()),
              ),
        errorBuilder: (_, error, __) {
          debugPrint('Image failed to load: $error');
          return _fallback();
        },
      );
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      child = CachedNetworkImage(
        imageUrl: url,
        height: height,
        width: width,
        fit: fit,
        placeholder: (_, __) => Container(
          height: height,
          width: width,
          color: AppColors.primarySoft,
          child: const Center(child: CircularProgressIndicator()),
        ),
        errorWidget: (_, __, ___) => _fallback(),
      );
    } else if (url.startsWith('blob:') || url.startsWith('data:')) {
      // Web: a photo just picked in the browser, not yet uploaded.
      child = Image.network(
        url,
        height: height,
        width: width,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else if (!kIsWeb) {
      final file = File(url);
      if (file.existsSync()) {
        child = Image.file(
          file,
          height: height,
          width: width,
          fit: fit,
          errorBuilder: (_, __, ___) => _fallback(),
        );
      } else {
        child = _fallback();
      }
    } else {
      child = _fallback();
    }

    final framed = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        width: width,
        child: child,
      ),
    );
    if (!viewable || url == null || url.isEmpty) return framed;
    return Semantics(
      button: true,
      label: viewerTitle,
      child: MouseRegion(
        cursor: SystemMouseCursors.zoomIn,
        child: GestureDetector(
          onTap: () => showPhotoViewer(context, url, title: viewerTitle),
          child: Stack(
            children: [
              framed,
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                  child: Icon(Icons.zoom_out_map_rounded, color: Colors.white, size: height < 120 ? 16 : 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      height: height,
      width: width,
      color: AppColors.primarySoft,
      child: Center(
        child: Icon(
          fallbackIcon,
          size: 56,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

/// Opens [imageUrl] full screen on a dark background; pinch or scroll to zoom.
Future<void> showPhotoViewer(BuildContext context, String imageUrl, {String? title}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (viewerContext) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: title == null ? null : Text(title, style: const TextStyle(color: Colors.white)),
          leading: IconButton(
            tooltip: MaterialLocalizations.of(viewerContext).closeButtonTooltip,
            icon: const Icon(Icons.close_rounded, size: 30),
            onPressed: () => Navigator.of(viewerContext).pop(),
          ),
        ),
        body: LayoutBuilder(
          builder: (_, box) => InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: SmritiImage(
              imageUrl: imageUrl,
              height: box.maxHeight,
              width: box.maxWidth,
              borderRadius: 0,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    ),
  );
}
