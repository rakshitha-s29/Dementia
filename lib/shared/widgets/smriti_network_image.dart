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
  });

  final String? imageUrl;
  final double height;
  final double width;
  final double borderRadius;
  final IconData fallbackIcon;
  final BoxFit fit;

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

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        width: width,
        child: child,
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
