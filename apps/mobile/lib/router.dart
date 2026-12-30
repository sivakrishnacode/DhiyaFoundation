import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth_screen.dart';
import 'screens/customer/profile_screen.dart';
import 'screens/customers_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/follow_ups_screen.dart';
import 'screens/reminders_screen.dart';
import 'screens/sanctions_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/shell.dart';

class _AuthChanges extends ChangeNotifier {
  _AuthChanges() {
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((_) => notifyListeners(), onError: (_) {});
  }
  late final StreamSubscription<AuthState> _sub;
  @override
  void dispose() {
    unawaited(_sub.cancel());
    super.dispose();
  }
}

GoRouter buildRouter() {
  final root = GlobalKey<NavigatorState>();
  StatefulShellBranch branch(String path, Widget screen) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (_, _) => screen)],
  );
  return GoRouter(
    navigatorKey: root,
    refreshListenable: _AuthChanges(),
    redirect: (_, state) {
      final signedIn = Supabase.instance.client.auth.currentSession != null;
      final onLogin = state.matchedLocation == '/login';
      if (!signedIn) return onLogin ? null : '/login';
      return onLogin ? '/' : null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const AuthScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          branch('/', const DashboardScreen()),
          branch('/customers', const CustomersScreen()),
          branch('/follow-ups', const FollowUpsScreen()),
          branch('/sanctions', const SanctionsScreen()),
          branch('/settings', const SettingsScreen()),
        ],
      ),
      GoRoute(path: '/reminders', parentNavigatorKey: root, builder: (_, _) => const RemindersScreen()),
      GoRoute(
        path: '/customers/:id',
        parentNavigatorKey: root,
        builder: (_, state) =>
            ProfileScreen(id: state.pathParameters['id']!, initialTab: state.uri.queryParameters['tab']),
      ),
    ],
  );
}
