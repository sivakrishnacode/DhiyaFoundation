import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'core/notifications.dart';
import 'core/theme.dart';
import 'router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!Config.isComplete) {
    runApp(const _MissingConfig());
    return;
  }
  await Supabase.initialize(url: Config.supabaseUrl, publishableKey: Config.supabaseKey);
  await ReminderNotifications.instance.init();
  final launchCustomer = await ReminderNotifications.instance.launchCustomerId();
  runApp(ProviderScope(retry: (_, _) => null, child: LedgerApp(openCustomer: launchCustomer)));
}

class LedgerApp extends StatefulWidget {
  const LedgerApp({super.key, this.openCustomer});
  final String? openCustomer;
  @override
  State<LedgerApp> createState() => _LedgerAppState();
}

class _LedgerAppState extends State<LedgerApp> {
  late final _router = buildRouter();
  @override
  void initState() {
    super.initState();
    void open(String id) => _router.push('/customers/$id?tab=reminders');
    ReminderNotifications.instance.onOpen = open;
    if (widget.openCustomer case final id?) WidgetsBinding.instance.addPostFrameCallback((_) => open(id));
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Dhiya Ledger',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    routerConfig: _router,
    locale: const Locale('en', 'IN'),
    supportedLocales: const [Locale('en', 'IN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
  );
}

class _MissingConfig extends StatelessWidget {
  const _MissingConfig();
  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('This build has no server settings. Run it with --dart-define-from-file=env.json (see the README).'),
        ),
      ),
    ),
  );
}
