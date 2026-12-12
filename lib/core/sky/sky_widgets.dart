import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'sky_theme.dart';

/// The mint pill button (`.btn`): 54 px high with a soft glow.
class SkyButton extends StatelessWidget {
  const SkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.expand = true,
    this.height = 54,
    this.dimmed = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool expand;
  final double height;

  /// Shown at 40 % until the step is done (onboarding "Next").
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final button = AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: dimmed || onPressed == null ? .4 : 1,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: Sky.mint,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [BoxShadow(color: Color(0x732FE0A0), blurRadius: 26)],
        ),
        alignment: Alignment.center,
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: Sky.onMint),
              )
            : Text(
                label,
                textAlign: TextAlign.center,
                style: Sky.body2(size: 16, weight: FontWeight.w700, color: Sky.onMint),
              ),
      ),
    );
    final tappable = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: _Press(onTap: enabled ? onPressed : null, child: button),
    );
    return expand ? SizedBox(width: double.infinity, child: tappable) : tappable;
  }
}

/// The outlined pill (`.ghost`). With [icon] and no label it is a 40 px
/// round button (back, close, settings).
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    this.label,
    this.icon,
    required this.onPressed,
    this.height = 48,
    this.color,
    this.borderColor,
    this.glow,
    this.tooltip,
    this.expand = false,
    this.fontSize = 14,
  });

  /// A round 40 px button with a symbol, like `←`, `✕` or `⚙`.
  const GhostButton.round({
    super.key,
    required String symbol,
    required this.onPressed,
    required this.tooltip,
    this.color,
    this.borderColor,
    this.glow,
    this.fontSize = 18,
  })  : label = null,
        icon = symbol,
        height = 40,
        expand = false;

  final String? label;
  final String? icon;
  final VoidCallback? onPressed;
  final double height;
  final Color? color;
  final Color? borderColor;
  final Color? glow;
  final String? tooltip;
  final bool expand;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final fg = color ?? tokens.fg;
    final round = label == null;
    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: height,
      width: round ? height : null,
      padding: round ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: tokens.day ? const Color(0x99FFFFFF) : const Color(0x59060914),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor ?? (tokens.day ? tokens.fieldBorder : const Color(0x596EF0C2))),
        boxShadow: glow == null ? null : [BoxShadow(color: glow!, blurRadius: 18)],
      ),
      alignment: Alignment.center,
      child: Text(
        label ?? icon ?? '',
        textAlign: TextAlign.center,
        style: Sky.body2(size: round ? fontSize : 14, weight: FontWeight.w600, color: fg),
      ),
    );
    final button = Semantics(
      button: true,
      label: tooltip ?? label,
      excludeSemantics: true,
      child: _Press(onTap: onPressed, child: child),
    );
    final wrapped = tooltip == null ? button : Tooltip(message: tooltip!, child: button);
    return expand ? SizedBox(width: double.infinity, child: wrapped) : wrapped;
  }
}

/// A small scale-down on press, the web prototype's `:active` feel.
class _Press extends StatefulWidget {
  const _Press({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? .97 : 1,
          duration: const Duration(milliseconds: 90),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Plain tappable text in the accent colour ("Forgot password?").
class SkyLink extends StatelessWidget {
  const SkyLink({super.key, required this.label, required this.onTap, this.size = 14, this.weight = FontWeight.w600});

  final String label;
  final VoidCallback? onTap;
  final double size;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(label, style: Sky.body2(size: size, weight: weight, color: tokens.day ? tokens.accent : Sky.soft)),
          ),
        ),
      ),
    );
  }
}

/// Uppercase label above a field (`.lab`).
class SkyLabel extends StatelessWidget {
  const SkyLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text.toUpperCase(), style: Sky.label(color: color ?? SkyTokens.of(context).muted)),
      );
}

/// A text field in the constellation style (`.field`): 52 px, rounded 14,
/// a mint border and ring when focused.
class SkyField extends StatefulWidget {
  const SkyField({
    super.key,
    this.label,
    this.controller,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.serverError,
    this.onChanged,
    this.onSubmitted,
    this.suffix,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.focusNode,
    this.autovalidate = true,
    this.helper,
    this.readOnly = false,
    this.onTap,
    this.textAlign = TextAlign.start,
    this.style,
  });

  final String? label;
  final TextEditingController? controller;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;

  /// An error from the server for this field, shown under it.
  final String? serverError;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;
  final int? maxLength;
  final int? maxLines;
  final int? minLines;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;

  /// Check the field as the user types, once they've typed something.
  final bool autovalidate;
  final String? helper;
  final bool readOnly;
  final VoidCallback? onTap;
  final TextAlign textAlign;
  final TextStyle? style;

  @override
  State<SkyField> createState() => _SkyFieldState();
}

class _SkyFieldState extends State<SkyField> {
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final focused = _focus.hasFocus;
    OutlineInputBorder border(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
    final multiline = widget.maxLines == null || (widget.maxLines ?? 1) > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) SkyLabel(widget.label!),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: focused ? [BoxShadow(color: tokens.accent.withValues(alpha: .18), spreadRadius: 3)] : null,
          ),
          child: TextFormField(
            controller: widget.controller,
            focusNode: _focus,
            obscureText: widget.obscureText,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            validator: widget.validator,
            autovalidateMode: widget.autovalidate ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            onChanged: widget.onChanged,
            onFieldSubmitted: widget.onSubmitted,
            maxLength: widget.maxLength,
            maxLines: widget.obscureText ? 1 : widget.maxLines,
            minLines: widget.minLines,
            textCapitalization: widget.textCapitalization,
            inputFormatters: widget.inputFormatters,
            readOnly: widget.readOnly,
            onTap: widget.onTap,
            textAlign: widget.textAlign,
            cursorColor: tokens.accent,
            style: widget.style ?? Sky.body2(size: 16, weight: FontWeight.w500, color: tokens.fg),
            decoration: InputDecoration(
              isDense: true,
              hintText: widget.hint,
              hintStyle: Sky.body2(size: 16, color: tokens.muted.withValues(alpha: .7)),
              filled: true,
              fillColor: tokens.field,
              counterText: '',
              constraints: multiline ? null : const BoxConstraints(minHeight: 52),
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: multiline ? 14 : 16),
              border: border(tokens.fieldBorder),
              enabledBorder: border(tokens.fieldBorder),
              focusedBorder: border(tokens.accent),
              errorBorder: border(Sky.error.withValues(alpha: .7)),
              focusedErrorBorder: border(Sky.error),
              errorText: widget.serverError,
              errorMaxLines: 3,
              errorStyle: Sky.body2(size: 13, color: tokens.day ? const Color(0xFFC0392B) : Sky.error),
              helperText: widget.helper,
              helperMaxLines: 2,
              helperStyle: Sky.body2(size: 12, color: tokens.muted),
              suffixIcon: widget.suffix,
            ),
          ),
        ),
      ],
    );
  }
}

/// Eye button for password fields.
class SkyEyeButton extends StatelessWidget {
  const SkyEyeButton({super.key, required this.obscured, required this.onPressed});

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: obscured ? 'Show password' : 'Hide password',
        onPressed: onPressed,
        icon: Icon(obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: SkyTokens.of(context).muted, size: 20),
      );
}

/// The frosted card (`.glass`): radius 22 and a thin mint border.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius = 22,
    this.borderColor,
    this.color,
    this.glow,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? borderColor;
  final Color? color;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? tokens.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? tokens.cardBorder),
        boxShadow: glow == null ? null : [BoxShadow(color: glow!, blurRadius: 24)],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return _Press(onTap: onTap, child: box);
  }
}

/// A row inside a glass card: a symbol, a title, a small line and an arrow
/// (Then & now, Favourites, Drafts, Settings rows).
class GlassRow extends StatelessWidget {
  const GlassRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.color,
    this.leadingColor,
  });

  final String title;
  final String? subtitle;
  final String? leading;
  final Color? leadingColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          if (leading != null) ...[
            SizedBox(
              width: 26,
              child: Text(leading!, textAlign: TextAlign.center, style: Sky.body2(size: 20, color: leadingColor ?? color ?? tokens.accent)),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Sky.body2(size: 15, weight: FontWeight.w700, color: color ?? tokens.fg)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: Sky.body2(size: 13, color: tokens.muted)),
                  ),
              ],
            ),
          ),
          trailing ?? Text('→', style: Sky.body2(size: 16, color: tokens.accent)),
        ],
      ),
    );
  }
}

/// A 32 px pill (`.chip`). [selected] fills it mint (filter chips).
class SkyChip extends StatelessWidget {
  const SkyChip(this.label, {super.key, this.onTap, this.selected = false, this.highlight = false, this.color});

  final String label;
  final VoidCallback? onTap;
  final bool selected;

  /// Mint text and border, for chips that link somewhere (a place).
  final bool highlight;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final fg = selected
        ? Sky.onMint
        : color ?? (highlight ? (tokens.day ? tokens.accent : Sky.softer) : tokens.day ? tokens.body : Sky.body);
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: selected ? Sky.mint : tokens.chip,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected
              ? Sky.mint
              : highlight
                  ? tokens.accent.withValues(alpha: .4)
                  : tokens.chipBorder,
        ),
        boxShadow: selected ? const [BoxShadow(color: Color(0x592FE0A0), blurRadius: 14)] : null,
      ),
      // widthFactor keeps the chip as wide as its label (not the full row).
      child: Align(
        widthFactor: 1,
        child: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Sky.body2(size: 12, weight: selected ? FontWeight.w700 : FontWeight.w500, color: fg)),
      ),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: _Press(onTap: onTap, child: chip),
    );
  }
}

/// A big heading where one part glows mint (`.h1` + `.acc`):
/// "Welcome **back.**"
class SkyHeading extends StatelessWidget {
  const SkyHeading({super.key, this.before = '', this.accent = '', this.after = '', this.size = 44, this.align});

  final String before;
  final String accent;
  final String after;
  final double size;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final glow = tokens.day ? Sky.mint : Sky.glow;
    return Text.rich(
      TextSpan(
        style: Sky.heading(size: size, color: tokens.fg),
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          if (accent.isNotEmpty)
            TextSpan(
              text: accent,
              style: TextStyle(
                color: tokens.accent,
                shadows: [Shadow(color: glow, blurRadius: 24)],
              ),
            ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
      textAlign: align,
    );
  }
}

/// Small uppercase line above a heading ("TIMELINE · 128 MEMORIES").
class SkyKicker extends StatelessWidget {
  const SkyKicker(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Text(text.toUpperCase(), style: Sky.label(color: color ?? tokens.accent).copyWith(letterSpacing: 12 * .14));
  }
}

/// The design's `.up` entrance: slides up 24 px and fades in.
class Rise extends StatefulWidget {
  const Rise({super.key, required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: const Cubic(.2, .9, .2, 1));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (context, child) => Opacity(
          opacity: _a.value.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 24 * (1 - _a.value)), child: child),
        ),
        child: widget.child,
      );
}

/// Shakes its child sideways each time [trigger] changes (`.shake`).
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));

  @override
  void didUpdateWidget(Shake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final v = _c.value;
          final dx = _c.isAnimating ? math.sin(v * math.pi * 4) * 8 : 0.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: widget.child,
      );
}

/// A one-line note above the bottom of the screen, in the design's glass
/// style (used in place of snack bars).
void showSkyToast(BuildContext context, String message) {
  final tokens = SkyTokens.of(context);
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: Colors.transparent,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        padding: EdgeInsets.zero,
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xF20D161E),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.cardBorder),
            boxShadow: const [BoxShadow(color: Color(0x402FE0A0), blurRadius: 24)],
          ),
          child: Text(message, style: Sky.body2(size: 14, color: tokens.fg, height: 1.35)),
        ),
      ),
    );
}

/// Glass confirm dialog. Returns true if confirmed.
Future<bool> confirmSky(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0xB3060914),
    builder: (context) {
      final tokens = SkyTokens.of(context);
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: GlassCard(
          color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xF20D161E),
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Sky.heading(size: 26, color: tokens.fg)),
              const SizedBox(height: 10),
              Text(message, style: Sky.body2(size: 15, color: tokens.body, height: 1.45)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: GhostButton(label: 'Cancel', expand: true, onPressed: () => Navigator.of(context).pop(false)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GhostButton(
                      label: confirmLabel,
                      expand: true,
                      color: danger ? Sky.error : tokens.accent,
                      borderColor: (danger ? Sky.error : tokens.accent).withValues(alpha: .5),
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// A loading star in the middle of a scene.
class SkyLoader extends StatelessWidget {
  const SkyLoader({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.4, color: SkyTokens.of(context).accent),
        ),
      );
}

/// A centred message on the sky with an optional action (empty lists,
/// errors, "coming soon").
class SkyMessage extends StatelessWidget {
  const SkyMessage({super.key, required this.title, required this.message, this.symbol = '✧', this.action, this.onAction});

  final String title;
  final String message;
  final String symbol;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(symbol, style: Sky.body2(size: 26, color: tokens.accent)),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: Sky.heading(size: 24, color: tokens.fg)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: Sky.body2(size: 14, color: tokens.muted, height: 1.45)),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 16),
            SkyButton(label: action!, onPressed: onAction, expand: false, height: 48),
          ],
        ],
      ),
    );
  }
}

/// Mint note inside a screen when a server route still answers 501.
class SkyComingSoon extends StatelessWidget {
  const SkyComingSoon({super.key, required this.message, this.title = 'Coming soon'});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderColor: tokens.accent.withValues(alpha: .35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('✧', style: Sky.body2(size: 18, color: tokens.accent)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Sky.body2(size: 14, weight: FontWeight.w700, color: tokens.fg)),
                const SizedBox(height: 3),
                Text(message, style: Sky.body2(size: 13, color: tokens.muted, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Red note above a form's main button.
class SkyErrorNote extends StatelessWidget {
  const SkyErrorNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final day = SkyTokens.of(context).day;
    final c = day ? const Color(0xFFC0392B) : Sky.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: c.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.withValues(alpha: .4)),
        ),
        child: Text(message, style: Sky.body2(size: 14, color: c, height: 1.35)),
      ),
    );
  }
}

/// "Hold to delete": a red pill that fills while pressed and calls
/// [onDone] after [duration]. Letting go early resets it. [onProgress]
/// reports 0 to 1 so a scene can react (the black hole).
class HoldToDelete extends StatefulWidget {
  const HoldToDelete({
    super.key,
    required this.onDone,
    this.label = 'Hold to delete',
    this.duration = const Duration(milliseconds: 1300),
    this.onProgress,
    this.enabled = true,
  });

  final VoidCallback onDone;
  final String label;
  final Duration duration;
  final ValueChanged<double>? onProgress;
  final bool enabled;

  @override
  State<HoldToDelete> createState() => _HoldToDeleteState();
}

class _HoldToDeleteState extends State<HoldToDelete> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration)
    ..addListener(() => widget.onProgress?.call(_c.value))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
        widget.onDone();
        _c.value = 0;
      }
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _start() {
    if (!widget.enabled) return;
    HapticFeedback.selectionClick();
    _c.forward();
  }

  void _stop() {
    if (_c.status != AnimationStatus.completed) _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.label}. Double tap and hold.',
      excludeSemantics: true,
      onLongPress: widget.enabled ? widget.onDone : null,
      child: Listener(
        onPointerDown: (_) => _start(),
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final p = _c.value;
            return Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x80FF8C8C)),
                gradient: LinearGradient(
                  stops: [p, p],
                  colors: const [Color(0x59FF6E6E), Color(0x0FFF6E6E)],
                ),
              ),
              alignment: Alignment.center,
              child: Text(widget.label,
                  style: Sky.body2(
                      size: 16,
                      weight: FontWeight.w700,
                      color: SkyTokens.of(context).day ? const Color(0xFFC0392B) : const Color(0xFFFFB4B4))),
            );
          },
        ),
      ),
    );
  }
}
