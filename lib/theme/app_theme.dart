import 'package:flutter/material.dart';

// App palette
const brown = Color(0xFF9C5A3C); // dusty rose, the main color
const peach = Color(0xFFF7EBE1); // light backgrounds
const sand = Color(0xFFDDB89A); // soft buttons
const caramel = Color(0xFFF1DFD0); // bottom bars
const tan = Color(0xFFC49A7C); // borders
const rose = Color(0xFF8A4B30); // buttons
const ink = Color(0xFF3E2723); // dark brown text
const cream = Color(0xFFFFF9F3); // page background

const heading = TextStyle(
  fontFamily: 'serif',
  fontFamilyFallback: ['Georgia', 'Times New Roman'], // for iOS
  fontSize: 20,
  fontWeight: FontWeight.bold,
);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF121212) : cream;
  return ThemeData(
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SoftPageTransition(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    scaffoldBackgroundColor: background,
    colorScheme: ColorScheme.fromSeed(seedColor: brown, brightness: brightness)
        .copyWith(
          primary: dark ? sand : rose,
          onSurface: dark ? Colors.white : ink,
        ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: const StadiumBorder()),
    ),
    inputDecorationTheme: InputDecorationTheme(
      fillColor: dark ? const Color(0xFF242424) : const Color(0xFFFBF2EE),
    ),
    cardTheme: CardThemeData(
      color: dark ? const Color(0xFF1E1E1E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shadowColor: brown.withAlpha(60),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: dark ? Colors.white10 : peach),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: heading.copyWith(color: dark ? Colors.white : ink),
    ),
  );
}

// Every new page fades in while sliding and growing a little.
class SoftPageTransition extends PageTransitionsBuilder {
  const SoftPageTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
    Widget child,
  ) {
    final curve = CurveTween(curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: animation.drive(curve),
      child: SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(.08, 0), end: Offset.zero).chain(curve),
        ),
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: .96, end: 1.0).chain(curve)),
          child: child,
        ),
      ),
    );
  }
}
