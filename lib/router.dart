import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/providers.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/assistant/assistant_screen.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/documents/documents_screen.dart';
import 'features/home/home_screen.dart';
import 'features/home/more_screen.dart';
import 'features/home/onboarding_screen.dart';
import 'features/home/shell.dart';
import 'features/passport/passport_screen.dart';
import 'features/planner/planner_screen.dart';
import 'features/records/record_detail_screen.dart';
import 'features/records/record_form_screen.dart';
import 'features/records/service_record.dart';
import 'features/records/timeline_screen.dart';
import 'features/scanner/receipt_draft.dart';
import 'features/scanner/scan_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/technician/technician_screen.dart';
import 'features/vehicles/vehicle.dart';
import 'features/vehicles/vehicles_screens.dart';

class _Refresh extends ChangeNotifier {
  _Refresh(Stream<dynamic> s) {
    _sub = s.listen((_) => notifyListeners());
  }
  late final StreamSubscription<dynamic> _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  final refresh = _Refresh(auth.authStateChanges());
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = auth.currentUser != null;
      final onSignIn = state.matchedLocation == '/signin';
      if (!signedIn) return onSignIn ? null : '/signin';
      if (onSignIn) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/signin', builder: (_, __) => const SignInScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/timeline', builder: (_, __) => const TimelineScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/scan', builder: (_, __) => const ScanScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/assistant', builder: (_, __) => const AssistantScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/more', builder: (_, __) => const MoreScreen())]),
        ],
      ),
      GoRoute(path: '/scan/confirm', builder: (_, s) => RecordFormScreen(scan: s.extra as ScanResult)),
      GoRoute(path: '/record/new', builder: (_, __) => const RecordFormScreen()),
      GoRoute(path: '/record/:id', builder: (_, s) => RecordDetailScreen(recordId: s.pathParameters['id']!)),
      GoRoute(path: '/record/:id/edit', builder: (_, s) => RecordFormScreen(existing: s.extra as ServiceRecord)),
      GoRoute(path: '/vehicles', builder: (_, __) => const VehiclesScreen()),
      GoRoute(path: '/vehicles/add', builder: (_, __) => const VehicleFormScreen()),
      GoRoute(path: '/vehicles/edit', builder: (_, s) => VehicleFormScreen(existing: s.extra as Vehicle)),
      GoRoute(path: '/planner', builder: (_, __) => const PlannerScreen()),
      GoRoute(path: '/analytics', builder: (_, __) => const AnalyticsScreen()),
      GoRoute(path: '/documents', builder: (_, __) => const DocumentsScreen()),
      GoRoute(path: '/passport', builder: (_, __) => const PassportScreen()),
      GoRoute(path: '/technician', builder: (_, __) => const TechnicianScreen()),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
    ],
  );
});
