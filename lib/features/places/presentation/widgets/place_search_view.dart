import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/map/place_lookup.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../domain/entities/place.dart';
import '../cubit/place_pin_cubit.dart';

/// What the search screen hands back to Add place.
sealed class PlaceSearchChoice {
  const PlaceSearchChoice();
}

/// A place from the map: fly there and fine-tune.
class PickedOnMap extends PlaceSearchChoice {
  const PickedOnMap(this.place);
  final FoundPlace place;
}

/// One of the user's own places (it's already saved).
class PickedSaved extends PlaceSearchChoice {
  const PickedSaved(this.saved);
  final SavedPlace saved;
}

/// "Use my current location".
class PickedMyLocation extends PlaceSearchChoice {
  const PickedMyLocation();
}

/// "Pick it on the map instead".
class PickOnMapInstead extends PlaceSearchChoice {
  const PickOnMapInstead();
}

/// Opens the search screen over Add place. Returns what was chosen, or null
/// on Back.
Future<PlaceSearchChoice?> showPlaceSearch(BuildContext context) {
  final cubit = context.read<PlacePinCubit>();
  return Navigator.of(context).push<PlaceSearchChoice>(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, _, _) => BlocProvider.value(value: cubit, child: const PlaceSearchView()),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
  ));
}

/// "Or search it": your own places first, then places on the map, nearest
/// first. Picking one flies the map there.
class PlaceSearchView extends StatefulWidget {
  const PlaceSearchView({super.key});

  @override
  State<PlaceSearchView> createState() => _PlaceSearchViewState();
}

class _PlaceSearchViewState extends State<PlaceSearchView> {
  late final _text = TextEditingController(text: context.read<PlacePinCubit>().state.query);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _choose(PlaceSearchChoice choice) => Navigator.of(context).pop(choice);

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlacePinCubit>();
    final tokens = SkyTokens.of(context);
    return SkyPage(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GhostButton.round(symbol: '←', tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SkyField(
                      controller: _text,
                      focusNode: _focus,
                      hint: 'Search a place…',
                      autovalidate: false,
                      maxLength: 200,
                      textInputAction: TextInputAction.search,
                      onChanged: cubit.search,
                      onSubmitted: cubit.search,
                      suffix: ListenableBuilder(
                        listenable: _text,
                        builder: (context, _) => _text.text.isEmpty
                            ? ExcludeSemantics(
                                child: Center(
                                  widthFactor: 1,
                                  heightFactor: 1,
                                  child: SizedBox.square(dimension: 18, child: SkyIconView(SkyIcon.search, color: tokens.muted, size: 18)),
                                ),
                              )
                            : Tooltip(
                                message: 'Clear',
                                child: GestureDetector(
                                  onTap: () {
                                    _text.clear();
                                    cubit.search('');
                                    _focus.requestFocus();
                                  },
                                  child: Text('✕', style: Sky.body2(size: 14, color: tokens.muted)),
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: BlocBuilder<PlacePinCubit, PlacePinState>(
                  builder: (context, state) => _Results(state: state, onChoose: _choose),
                ),
              ),
              Text(
                'Nearest first · map data © OpenStreetMap',
                textAlign: TextAlign.center,
                style: Sky.body2(size: 10, color: tokens.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state, required this.onChoose});

  final PlacePinState state;
  final ValueChanged<PlaceSearchChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final saved = state.savedMatches;
    final typed = state.query.length >= 2;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Row(
                icon: SkyIconView(SkyIcon.locate, color: tokens.accent, size: 18),
                title: Text('Use my current location', style: Sky.body2(size: 14, weight: FontWeight.w700, color: tokens.fg)),
                subtitle: 'Drops the pin where you are',
                onTap: () => onChoose(const PickedMyLocation()),
              ),
              if (saved.isNotEmpty) ...[
                const _Section('Your places'),
                for (final s in saved)
                  _Row(
                    icon: Text(s.status == PlaceStatus.visited ? '✦' : '✧', style: Sky.body2(size: 15, color: tokens.accent)),
                    title: _Highlighted(s.place.name, state.query),
                    subtitle: [s.place.address, 'saved'].whereType<String>().join(' · '),
                    trailing: s.status == PlaceStatus.visited ? 'Visited' : 'Want to go',
                    onTap: () => onChoose(PickedSaved(s)),
                  ),
              ],
              if (typed) ...[
                const _Section('On the map'),
                if (state.searching && state.results.isEmpty)
                  const Padding(padding: EdgeInsets.all(18), child: Center(child: SkyLoader()))
                else if (state.searchFailed)
                  _Note("Search didn't answer. Check your connection, or pick the spot on the map.")
                else if (state.results.isEmpty)
                  _Note('Nothing called "${state.query}" on the map.')
                else
                  for (final p in state.results)
                    _Row(
                      icon: SkyIconView(SkyIcon.pin, color: tokens.muted, size: 17),
                      title: _Highlighted(p.name, state.query),
                      subtitle: p.area,
                      trailing: formatDistance(p.distanceKm(state.center)),
                      onTap: () => onChoose(PickedOnMap(p)),
                    ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 26),
        Text("Can't find it?", textAlign: TextAlign.center, style: Sky.body2(size: 12, color: tokens.muted)),
        const SizedBox(height: 8),
        Center(
          child: GhostButton(
            label: 'Pick it on the map instead',
            height: 38,
            color: tokens.accent,
            borderColor: tokens.accent,
            onPressed: () => onChoose(const PickOnMapInstead()),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: SkyKicker(label),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Text(text, style: Sky.body2(size: 13, color: SkyTokens.of(context).muted)),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.onTap, this.subtitle, this.trailing});

  final Widget icon;
  final Widget title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tokens.field, borderRadius: BorderRadius.circular(10)),
              child: icon,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (subtitle != null)
                    Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 11, color: tokens.muted)),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Text(trailing!, style: Sky.body2(size: 11, color: tokens.muted)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The name with the typed text in the accent colour.
class _Highlighted extends StatelessWidget {
  const _Highlighted(this.text, this.query);

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final base = Sky.body2(size: 14, weight: FontWeight.w700, color: tokens.fg);
    final at = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    if (at < 0) return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: base);
    return Text.rich(
      TextSpan(style: base, children: [
        TextSpan(text: text.substring(0, at)),
        TextSpan(text: text.substring(at, at + query.length), style: TextStyle(color: tokens.accent)),
        TextSpan(text: text.substring(at + query.length)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
