import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../domain/entities/device_session.dart';
import '../../domain/repositories/sessions_repository.dart';
import '../cubit/sessions_cubit.dart';

/// Settings → Devices: where you're logged in (`GET /users/me/sessions`).
/// Sign out one device, or every device except this one.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SessionsCubit(getIt<SessionsRepository>())..load(),
      child: const _SessionsView(),
    );
  }
}

class _SessionsView extends StatelessWidget {
  const _SessionsView();

  Future<void> _confirmSignOut(BuildContext context, DeviceSession session) async {
    final cubit = context.read<SessionsCubit>();
    final ok = await confirmSky(
      context,
      title: 'Sign out of ${session.displayName}?',
      message: 'That device will need your email and password to get back in.',
      confirmLabel: 'Sign out',
    );
    if (ok) await cubit.signOut(session);
  }

  Future<void> _confirmSignOutOthers(BuildContext context) async {
    final cubit = context.read<SessionsCubit>();
    final count = cubit.state.others.length;
    final ok = await confirmSky(
      context,
      title: count == 1 ? 'Sign out your other device?' : 'Sign out $count other devices?',
      message: "You'll stay logged in on this one. The others will need your email and password to get back in.",
      confirmLabel: 'Sign out all',
    );
    if (ok) await cubit.signOutOthers();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocConsumer<SessionsCubit, SessionsState>(
      listenWhen: (a, b) => a.messageId != b.messageId && b.message != null,
      listener: (context, state) => showSkyToast(context, state.message!),
      builder: (context, state) {
        final cubit = context.read<SessionsCubit>();
        return SkyPage(
          child: RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 40),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: GhostButton.round(
                    symbol: '←',
                    tooltip: 'Back',
                    onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.settings),
                  ),
                ),
                const SizedBox(height: 16),
                const SkyHeading(before: 'Your ', accent: 'devices', size: 36),
                const SizedBox(height: 8),
                Text(
                  "Where you're logged in. Sign out anything you don't recognise.",
                  style: Sky.body2(size: 14, color: tokens.muted, height: 1.4),
                ),
                const SizedBox(height: 22),
                ...switch (state.status) {
                  SessionsStatus.loading => [const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: SkyLoader()))],
                  SessionsStatus.comingSoon => [const SkyComingSoon(message: SessionsCubit.comingSoonMessage)],
                  SessionsStatus.failure => [
                      SkyMessage(
                        title: "Couldn't load your devices",
                        message: state.error?.message ?? '',
                        action: 'Try again',
                        onAction: cubit.load,
                      ),
                    ],
                  SessionsStatus.ready => [
                      for (final session in state.sessions) ...[
                        _SessionCard(
                          session: session,
                          busy: state.busyIds.contains(session.id),
                          onSignOut: state.signingOutOthers ? null : () => _confirmSignOut(context, session),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (state.others.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            "You're only logged in here.",
                            textAlign: TextAlign.center,
                            style: Sky.body2(size: 13, color: tokens.muted),
                          ),
                        )
                      else ...[
                        const SizedBox(height: 14),
                        GhostButton(
                          label: state.signingOutOthers ? 'Signing out…' : 'Sign out all other devices',
                          expand: true,
                          height: 52,
                          fontSize: 15,
                          color: const Color(0xFFFF8F8F),
                          borderColor: const Color.fromRGBO(255, 140, 140, .5),
                          onPressed: state.canSignOutOthers ? () => _confirmSignOutOthers(context) : null,
                        ),
                        if (!state.knowsCurrent) ...[
                          const SizedBox(height: 8),
                          Text(
                            "We couldn't tell which one is this device, so sign the others out one by one.",
                            textAlign: TextAlign.center,
                            style: Sky.body2(size: 12, color: tokens.muted, height: 1.4),
                          ),
                        ],
                      ],
                    ],
                },
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.busy, required this.onSignOut});

  final DeviceSession session;
  final bool busy;
  final VoidCallback? onSignOut;

  static IconData _icon(DeviceKind kind) => switch (kind) {
        DeviceKind.phone => Icons.smartphone_rounded,
        DeviceKind.browser => Icons.language_rounded,
        DeviceKind.computer => Icons.laptop_rounded,
        DeviceKind.unknown => Icons.devices_other_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final seen = session.lastSeen;
    final started = session.createdAt;
    final details = [
      if (started != null) 'Signed in ${AppDateFormat.shortDate(started)}',
      if (session.ipAddress != null && session.ipAddress!.isNotEmpty) session.ipAddress!,
    ].join(' · ');

    return Semantics(
      container: true,
      label: '${session.displayName}${session.isCurrent ? ', this device' : ''}',
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderColor: session.isCurrent ? tokens.accent.withValues(alpha: .55) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(_icon(session.kind), size: 22, color: session.isCurrent ? tokens.accent : tokens.fg),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(session.displayName, style: Sky.body2(size: 16, weight: FontWeight.w700, color: tokens.fg)),
                      if (session.isCurrent)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: tokens.accent.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text('This device', style: Sky.body2(size: 11, weight: FontWeight.w700, color: tokens.accent)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    session.isCurrent ? 'Active now' : (seen == null ? 'Last active: unknown' : 'Last active ${timeAgo(seen)}'),
                    style: Sky.body2(size: 13, color: tokens.fg.withValues(alpha: .8)),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(details, style: Sky.body2(size: 12, color: tokens.muted)),
                  ],
                ],
              ),
            ),
            if (!session.isCurrent) ...[
              const SizedBox(width: 10),
              busy
                  ? const Padding(
                      padding: EdgeInsets.all(4),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : SkyLink(label: 'Sign out', size: 13, weight: FontWeight.w700, onTap: onSignOut),
            ],
          ],
        ),
      ),
    );
  }
}

/// "just now", "5 min ago", "3 h ago", "yesterday", "4 days ago", or a date.
String timeAgo(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays == 1) return 'yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return 'on ${AppDateFormat.shortDate(time)}';
}
