import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/agenda_store.dart';
import 'data/app_database.dart';
import 'screens/shell_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  final store = AgendaStore(database: AppDatabase());
  await store.initialize();
  runApp(ReZyDayApp(store: store));
}

class ReZyDayApp extends StatelessWidget {
  const ReZyDayApp({super.key, required this.store});

  final AgendaStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final theme = buildReZyDayTheme(store.themePreset);
        final isDark = theme.brightness == Brightness.dark;
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor:
              (theme.extension<ReZyTokens>() ?? ReZyTokens.tatsumi).surface,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: MaterialApp(
            title: 'ReZyDay',
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: ShellScreen(store: store),
          ),
        );
      },
    );
  }
}
