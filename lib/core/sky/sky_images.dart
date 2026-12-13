import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Loads photos (a URL, an asset or picked bytes) as `ui.Image`, so the
/// canvas scenes can draw them, like the prototype's `IMG` table.
///
/// [image] returns null until the photo has loaded; [onLoad] is called then,
/// so the scene can repaint. Failed photos stay null (the scene draws a
/// glowing star instead).
class SkyImages {
  SkyImages({this.onLoad});

  final void Function()? onLoad;
  final Map<Object, ui.Image?> _cache = {};
  final Set<Object> _pending = {};
  final List<ImageStreamListener> _listeners = [];
  final List<ImageStream> _streams = [];
  bool _disposed = false;

  /// [source] is an `http(s)` URL or an asset path.
  ui.Image? image(String? source) {
    if (source == null || source.isEmpty) return null;
    return _resolve(source, () {
      if (source.startsWith('http://') || source.startsWith('https://')) return NetworkImage(source);
      return AssetImage(source);
    });
  }

  ui.Image? bytes(Object key, Uint8List data) => _resolve(key, () => MemoryImage(data));

  ui.Image? _resolve(Object key, ImageProvider Function() provider) {
    if (_cache.containsKey(key)) return _cache[key];
    if (_pending.contains(key)) return null;
    _pending.add(key);
    final stream = provider().resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (_disposed) return;
        _cache[key] = info.image;
        _pending.remove(key);
        onLoad?.call();
      },
      onError: (_, _) {
        if (_disposed) return;
        _cache[key] = null;
        _pending.remove(key);
      },
    );
    stream.addListener(listener);
    _streams.add(stream);
    _listeners.add(listener);
    return null;
  }

  void dispose() {
    _disposed = true;
    for (var i = 0; i < _streams.length; i++) {
      _streams[i].removeListener(_listeners[i]);
    }
  }
}

/// Draws [image] to fill [dst] like CSS `object-fit: cover`.
void drawCover(ui.Canvas canvas, ui.Image image, ui.Rect dst, {ui.Paint? paint}) {
  final iw = image.width.toDouble();
  final ih = image.height.toDouble();
  final scale = (dst.width / iw) > (dst.height / ih) ? dst.width / iw : dst.height / ih;
  final sw = dst.width / scale;
  final sh = dst.height / scale;
  final src = ui.Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh);
  canvas.drawImageRect(image, src, dst, paint ?? (ui.Paint()..filterQuality = ui.FilterQuality.medium));
}
