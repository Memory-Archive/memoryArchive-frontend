import 'package:flutter/material.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';

/// Four dots and a number keypad. Calls [onCompleted] with the 4 digits.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.onCompleted, this.length = 4, this.error});

  final int length;
  final ValueChanged<String> onCompleted;

  /// Shown under the dots ("Wrong PIN. Try again."). Changing it clears the
  /// typed digits.
  final String? error;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';

  @override
  void didUpdateWidget(PinPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.error != oldWidget.error) _pin = '';
  }

  void _tap(String digit) {
    if (_pin.length >= widget.length) return;
    setState(() => _pin += digit);
    if (_pin.length == widget.length) {
      final pin = _pin;
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        setState(() => _pin = '');
        widget.onCompleted(pin);
      });
    }
  }

  void _delete() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget key(String label, {VoidCallback? onTap, Widget? child, String? semantics}) => SizedBox(
          width: 76,
          height: 64,
          child: TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(foregroundColor: palette.ink, shape: const CircleBorder()),
            child: child ??
                Text(label, semanticsLabel: semantics, style: AppTextStyles.display(size: 26, color: palette.ink)),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: '${_pin.length} of ${widget.length} digits entered',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.length; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? palette.accent : Colors.transparent,
                    border: Border.all(color: palette.accent, width: 1.6),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 32,
          child: Center(
            child: widget.error == null
                ? null
                : Text(widget.error!, style: AppTextStyles.body(size: 13, color: AppColors.error)),
          ),
        ),
        AppGap.h8,
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final d in row) key(d, onTap: () => _tap(d))],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76, height: 64),
            key('0', onTap: () => _tap('0')),
            key('', onTap: _delete, child: Icon(Icons.backspace_outlined, color: palette.ink, semanticLabel: 'Delete')),
          ],
        ),
      ],
    );
  }
}
