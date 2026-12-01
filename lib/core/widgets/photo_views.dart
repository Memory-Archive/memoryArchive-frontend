import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../themes/app_colors.dart';
import 'app_image.dart';

/// A photo picked on this device (bytes in memory). Square corners, like
/// every photo in the designs.
class LocalPhoto extends StatelessWidget {
  const LocalPhoto(this.bytes, {super.key, this.width, this.height, this.fit = BoxFit.cover, this.label});

  final Uint8List bytes;
  final double? width;
  final double? height;
  final BoxFit fit;
  final String? label;

  @override
  Widget build(BuildContext context) => Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        semanticLabel: label,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => ImagePlaceholder(width: width, height: height),
      );
}

/// A memory or place photo: a URL from the backend, an asset, or the grey
/// placeholder when there is none yet.
class CoverPhoto extends StatelessWidget {
  const CoverPhoto(this.source, {super.key, this.width, this.height, this.label});

  final String? source;
  final double? width;
  final double? height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final value = source;
    if (value == null || value.isEmpty) {
      return Container(
        width: width,
        height: height,
        color: AppColors.mint,
        alignment: Alignment.center,
        child: const Icon(Icons.photo_outlined, color: AppColors.greenDark),
      );
    }
    return AppImage(value, width: width, height: height, semanticLabel: label);
  }
}
