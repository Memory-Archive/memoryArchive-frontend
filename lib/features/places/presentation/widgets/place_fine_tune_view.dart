import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../cubit/place_pin_cubit.dart';
import 'place_pin_map.dart';

/// Opens the full-screen map over Add place. True when "Use this spot" was
/// tapped. [onSearch] opens search from its top bar.
Future<bool> showPlaceFineTune(BuildContext context, {required VoidCallback onSearch}) async {
  final cubit = context.read<PlacePinCubit>();
  final used = await Navigator.of(context).push<bool>(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => BlocProvider.value(value: cubit, child: PlaceFineTuneView(onSearch: onSearch)),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
  ));
  return used ?? false;
}

/// "Fine-tune": drag to nudge the pin; the name is looked up again when the
/// map stops.
class PlaceFineTuneView extends StatelessWidget {
  const PlaceFineTuneView({super.key, required this.onSearch});

  final VoidCallback onSearch;

  static const double _sheetHeight = 150;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.day ? Sky.dayBg : Sky.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: PlacePinMap(
              zoom: 14,
              showZoomButtons: true,
              bottomInset: _sheetHeight,
              overlay: Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: Row(
                      children: [
                        MapRoundButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text('←', style: Sky.body2(size: 18, weight: FontWeight.w600, color: tokens.fg)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _SearchPill(onTap: onSearch)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(left: 0, right: 0, bottom: 0, height: _sheetHeight, child: const _SpotSheet()),
        ],
      ),
    );
  }
}

/// The top bar's search box, showing the spot's name.
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      button: true,
      label: 'Search a place',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xF20A1219),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.fieldBorder),
          ),
          child: Row(
            children: [
              SkyIconView(SkyIcon.search, color: tokens.muted, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: BlocBuilder<PlacePinCubit, PlacePinState>(
                  buildWhen: (a, b) => a.spot != b.spot,
                  builder: (context, state) => Text(
                    state.spot?.name ?? 'Search a place…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Sky.body2(size: 13, weight: FontWeight.w600, color: state.spot == null ? tokens.muted : tokens.fg),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bottom sheet: the spot's name and "Use this spot".
class _SpotSheet extends StatelessWidget {
  const _SpotSheet();

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: tokens.day ? const Color(0xF7FFFFFF) : const Color(0xF70A1219),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: tokens.cardBorder),
      ),
      child: SafeArea(
        top: false,
        child: BlocBuilder<PlacePinCubit, PlacePinState>(
          builder: (context, state) {
            final busy = state.name == PinName.moving || state.name == PinName.finding || state.name == PinName.starting;
            final spot = state.spot;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(color: tokens.fieldBorder, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: tokens.field, borderRadius: BorderRadius.circular(10)),
                      child: SkyIconView(SkyIcon.pin, color: tokens.accent, size: 17),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            busy ? (state.name == PinName.moving ? 'Release to place your star' : 'Finding name…') : (spot?.name ?? 'A spot with no name yet'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Sky.body2(size: 14, weight: FontWeight.w700, color: busy ? tokens.muted : tokens.fg),
                          ),
                          if (!busy)
                            Text(
                              spot?.area ?? "You'll name it on the next screen",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Sky.body2(size: 11, color: tokens.muted),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                SkyButton(
                  label: 'Use this spot',
                  height: 48,
                  onPressed: busy ? null : () => Navigator.of(context).pop(true),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
