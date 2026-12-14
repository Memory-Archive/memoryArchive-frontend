import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';

/// Shown on Log in and Create account after a 429: the server's message and
/// a countdown until the user may try again. Calls [onDone] at zero.
class RateLimitNote extends StatefulWidget {
  const RateLimitNote({super.key, required this.message, required this.until, required this.onDone});

  final String message;
  final DateTime until;
  final VoidCallback onDone;

  @override
  State<RateLimitNote> createState() => _RateLimitNoteState();
}

class _RateLimitNoteState extends State<RateLimitNote> {
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(RateLimitNote old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until) _tick();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    final left = widget.until.difference(DateTime.now());
    if (left <= Duration.zero) {
      _timer?.cancel();
      // Not during build: onDone changes the cubit's state.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
      return;
    }
    if (mounted) setState(() => _left = left);
  }

  static String format(Duration d) {
    final seconds = (d.inMilliseconds / 1000).ceil();
    if (seconds < 60) return '$seconds s';
    final m = seconds ~/ 60, s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      liveRegion: true,
      label: '${widget.message} You can try again in ${format(_left)}.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkyErrorNote(widget.message),
          const SizedBox(height: 6),
          Text(
            'You can try again in ${format(_left)}',
            textAlign: TextAlign.center,
            style: Sky.body2(size: 13, color: tokens.muted),
          ),
        ],
      ),
    );
  }
}
