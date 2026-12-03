import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state/app_state.dart';
import 'ui/home_screen.dart';
import 'ui/main_shell.dart';
import 'ui/settings_sheet.dart';
import 'ui/theme.dart';

final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.bg,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  final state = AppState();
  await state.init();
  runApp(SpendScopeApp(state: state));
}

class SpendScopeApp extends StatelessWidget {
  const SpendScopeApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    state.onNeedSettings = () {
      final ctx = _navKey.currentContext;
      if (ctx != null) openSettingsSheet(ctx);
    };
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'SpendScope',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navKey,
        scaffoldMessengerKey: messengerKey,
        theme: buildTheme(),
        home: const _Root(),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: s.a == null ? const HomeScreen(key: ValueKey('home')) : const MainShell(key: ValueKey('main')),
    );
  }
}
