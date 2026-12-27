import 'package:flutter/material.dart';
import 'data/db.dart';
import 'screens/start.dart';
import 'widgets/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Db.restoreSession();
    darkMode.value = await Db.setting('dark') == '1';
  } catch (e) {
    debugPrint('Could not restore settings: $e');
  }
  darkMode.addListener(
    () => Db.saveSetting('dark', darkMode.value ? '1' : '0'),
  );
  runApp(const EleganceApp());
}

class EleganceApp extends StatelessWidget {
  const EleganceApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: darkMode,
    builder: (_, dark, __) => MaterialApp(
      title: 'Elegance Store',
      debugShowCheckedModeBanner: false,
      // Slightly smaller text on small phones, so pages fit better.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(media.size.width < 400 ? .9 : 1),
          ),
          child: child!,
        );
      },
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(),
      ),
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: const SplashScreen(),
    ),
  );
}
