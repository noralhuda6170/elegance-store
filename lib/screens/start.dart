import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'auth/login_screen.dart';
import 'shop/main_screen.dart';

// ===== splash_screen.dart =====
// Beige intro: the logo grows, shrinks and shines above the store name.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // One full loop: grow and shrink once, with one sweep of light.
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  )..repeat();
  Timer? timer;

  static const dark = Color(0xFF4A2A1B);
  static const gold = Color(0xFFD9A86C);

  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(milliseconds: 4200), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 750),
          pageBuilder: (_, __, ___) => const WelcomeScreen(),
          transitionsBuilder: (_, animation, __, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  // A band of light that crosses the child from left to right.
  Widget shine(Widget child) => ShaderMask(
    blendMode: BlendMode.srcATop,
    shaderCallback: (bounds) {
      final x = -3 + controller.value * 6;
      return LinearGradient(
        begin: Alignment(x - .6, -.4),
        end: Alignment(x + .6, .4),
        colors: const [
          Color(0x00FFF4DC),
          Color(0xD9FFF4DC),
          Color(0x00FFF4DC),
        ],
      ).createShader(bounds);
    },
    child: child,
  );

  // A small star that appears and fades; delay shifts it in the loop.
  Widget sparkle(Alignment place, double size, double delay) {
    final t = (controller.value + delay) % 1;
    final glow = t < .5 ? t * 2 : (1 - t) * 2;
    return Align(
      alignment: place,
      child: Opacity(
        opacity: glow,
        child: Transform.scale(
          scale: .5 + glow * .5,
          child: Icon(Icons.auto_awesome, size: size, color: gold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF3E6D6),
    body: Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: .9,
          colors: [Color(0xFFFBF4EA), Color(0xFFEBD9C3)],
        ),
      ),
      child: AnimatedBuilder(
        animation: controller,
        builder: (_, __) {
          // 0 at the smallest size, 1 at the largest, smooth both ways.
          final v = controller.value;
          final t = Curves.easeInOut.transform(v < .5 ? v * 2 : (1 - v) * 2);
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 300,
                height: 300,
                child: Stack(
                  children: [
                    Center(
                      child: Transform.scale(
                        scale: .88 + t * .2,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: gold.withAlpha(80 + (t * 150).round()),
                                blurRadius: 24 + t * 36,
                                spreadRadius: t * 8,
                              ),
                            ],
                          ),
                          child: shine(
                            Image.asset(
                              'assets/images/splash_logo.png',
                              width: 220,
                              height: 220,
                            ),
                          ),
                        ),
                      ),
                    ),
                    sparkle(const Alignment(.85, -.8), 30, 0),
                    sparkle(const Alignment(-.9, -.45), 20, .35),
                    sparkle(const Alignment(-.7, .85), 24, .65),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              shine(
                Text(
                  'Elegance Store',
                  style: heading.copyWith(fontSize: 38, color: dark),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Your style, your elegance',
                style: TextStyle(fontSize: 14, color: dark),
              ),
            ],
          );
        },
      ),
    ),
  );
}

// ===== welcome_screen.dart =====
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const cream = Color(0xFFFDF4EF);
  static const darkBrown = Color(0xFF5A2E22);
  static const orange = brown;
  static const buttonPeach = sand;

  Widget circle(String image) =>
      SizedBox(width: 164, height: 164, child: ClipOval(child: Photo(image)));

  // Fixed design size, scaled to fit any phone.
  Widget collage() => FittedBox(
    child: SizedBox(
      width: 360,
      height: 380,
      child: Row(
        children: [
          SizedBox(
            width: 184,
            height: 380,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(75),
              // Keeps the head in view
              child: Image.asset(
                'assets/images/welcome1.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [circle('welcome2'), circle('welcome3')],
          ),
        ],
      ),
    ),
  );

  Widget line() => Container(width: 28, height: 1.5, color: buttonPeach);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: cream,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Expanded(
              child: Center(child: FadeSlideIn(child: collage())),
            ),
            const SizedBox(height: 28),
            const FadeSlideIn(
              order: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    text: 'Welcome to ',
                    children: [
                      TextSpan(
                        text: 'Elegance Store',
                        style: TextStyle(color: orange),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: darkBrown,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                line(),
                const Expanded(
                  child: Text(
                    'Discover your fashion identity &\nshop the latest trends',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: darkBrown),
                  ),
                ),
                line(),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: buttonPeach,
                foregroundColor: darkBrown,
                fixedSize: const Size(96, 56),
                padding: EdgeInsets.zero,
                shape: const StadiumBorder(),
              ),
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const MainScreen()),
              ),
              child: const CustomPaint(
                size: Size(26, 16),
                painter: ArrowPainter(),
              ),
            ),
            const SizedBox(height: 5),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF8A4B30),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen(signUp: false)),
              ),
              child: const Text(
                'Login',
                style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ArrowPainter extends CustomPainter {
  const ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = WelcomeScreen.darkBrown
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 8, 0)
        ..lineTo(size.width, y)
        ..lineTo(size.width - 8, size.height),
      pen,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
