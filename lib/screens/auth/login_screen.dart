import 'package:flutter/material.dart';
import '../../data/db.dart';
import '../../widgets/elegance_art.dart';
import '../../widgets/widgets.dart';
import '../shop/main_screen.dart';

class LoginScreen extends StatefulWidget {
  final bool signUp; // true shows the create-account page
  const LoginScreen({super.key, this.signUp = true});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  final confirm = TextEditingController();
  bool busy = false;
  bool get signUp => widget.signUp;
  bool hidden = true;
  bool remember = true;
  bool agreed = false;

  @override
  void initState() {
    super.initState();
    loadEmail();
  }

  // Fills in the last email that signed in.
  Future<void> loadEmail() async {
    try {
      final saved = await Db.setting('last_email');
      if (mounted && saved != null && email.text.isEmpty) email.text = saved;
    } catch (e) {
      debugPrint('Could not load the email: $e');
    }
  }

  @override
  void dispose() {
    for (final c in [email, password, name, phone, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await signIn();
    } catch (e) {
      debugPrint('Sign in failed: $e');
      if (mounted) toast(context, 'Something went wrong, please try again');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // Returns the first problem in the form, or null when it is complete.
  String? check(String e, String p) {
    if (signUp && name.text.trim().isEmpty) return 'Enter your name';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) {
      return 'Enter a valid email';
    }
    if (!signUp) return p.isEmpty ? 'Enter your password' : null;
    if (!RegExp(r'^\+?\d{8,15}$').hasMatch(phone.text.replaceAll(' ', ''))) {
      return 'Enter a valid phone number';
    }
    if (confirm.text != p) return 'Passwords do not match';
    if (!agreed) return 'Please accept the user agreement';
    return Db.strongPassword(p)
        ? null
        : 'Password: 8+ characters with a letter and a number';
  }

  Future<void> signIn() async {
    final e = email.text.trim().toLowerCase();
    final p = password.text;
    final problem = check(e, p);
    if (problem != null) return toast(context, problem);
    if (signUp &&
        !await Db.register(
          e,
          p,
          name.text.trim(),
          phone.text.replaceAll(' ', ''),
        )) {
      if (mounted) toast(context, 'Email already used');
      return;
    }
    final user = await Db.login(e, p);
    if (!mounted) return;
    if (user == null) return toast(context, 'Wrong email or password');
    if (user['active'] == 0) return toast(context, 'This account is disabled');
    Session.start(user);
    await Db.refreshCartCount();
    await Db.saveSetting('last_email', e);
    // Without Remember Me the next app start asks to sign in again.
    await Db.saveSetting('user', signUp || remember ? '${Session.userId}' : '');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (_) => false,
    );
  }

  Widget input(
    String hint,
    TextEditingController c, {
    IconData? icon,
    bool secret = false,
    TextInputType? type,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: c,
      obscureText: secret && hidden,
      keyboardType: type,
      autocorrect: false,
      // Keeps the keyboard light: no predictions, learning or smart typing.
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      textInputAction: TextInputAction.next,
      autofillHints: null, // autofill can make typing lag
      decoration: InputDecoration(
        hintText: hint,
        fillColor: Colors.white.withAlpha(150),
        isDense: true,
        filled: true,
        prefixIcon: icon == null ? null : Icon(icon, color: brown),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: sand),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: brown, width: 1.5),
        ),
        suffixIcon: secret
            ? IconButton(
                icon: Icon(
                  hidden ? Icons.visibility_outlined : Icons.visibility_off,
                ),
                onPressed: () => setState(() => hidden = !hidden),
              )
            : null,
      ),
    ),
  );

  // Replaces this page, so the two pages never pile up.
  void switchPage() => Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => LoginScreen(signUp: !signUp)),
  );

  Widget tab(String label, bool selected) => Expanded(
    child: InkWell(
      onTap: selected ? null : switchPage,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: selected ? brown : sand, width: selected ? 2 : 1),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    ),
  );

  Widget header(double height) => SizedBox(
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('assets/images/login_header.jpg', fit: BoxFit.cover, cacheWidth: 800),
        Positioned(
          top: 36,
          right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: peach.withAlpha(225),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                CustomPaint(size: const Size(24, 15), painter: Crown()),
                Text(
                  'ELEGANCE',
                  style: heading.copyWith(fontSize: 22, color: ink),
                ),
                const Text(
                  'Timeless Style. Modern Elegance.',
                  style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: ink),
                ),
              ],
            ),
          ),
        ),
        if (Navigator.canPop(context))
          const Positioned(
            top: 30,
            left: 8,
            child: CircleAvatar(backgroundColor: peach, child: BackButton()),
          ),
        // The soft wave where the form begins.
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          height: 30,
          child: ClipPath(
            clipper: _Wave(),
            child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
          ),
        ),
      ],
    ),
  );

  Widget check2(bool value, String label, ValueChanged<bool> onChanged) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Checkbox(
        value: value,
        visualDensity: VisualDensity.compact,
        onChanged: (v) => setState(() => onChanged(v!)),
      ),
      Text(label, style: const TextStyle(fontSize: 13)),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      padding: EdgeInsets.zero,
      children: [
        header(MediaQuery.sizeOf(context).height * (signUp ? .24 : .38)),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [tab('Login', !signUp), tab('Sign Up', signUp)]),
              const SizedBox(height: 12),
              if (signUp) input('Your name', name, icon: Icons.person_outline),
              input('Enter your email', email, icon: Icons.mail_outline, type: TextInputType.emailAddress),
              input('Enter your password', password, icon: Icons.lock_outline, secret: true),
              if (signUp) ...[
                input('Confirm your password', confirm, icon: Icons.lock_outline, secret: true),
                input('Phone No', phone, icon: Icons.phone_outlined, type: TextInputType.phone),
                const Text(
                  'Password: 8+ characters with a letter and a number.',
                  style: TextStyle(fontSize: 12),
                ),
                Row(
                  children: [
                    check2(agreed, 'I agree to the ', (v) => agreed = v),
                    Flexible(
                      child: InkWell(
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => const AlertDialog(
                            title: Text('User agreement & privacy'),
                            content: Text(
                              'Your name, email, phone and address are stored on this device and used only for your account and orders.',
                            ),
                          ),
                        ),
                        child: const Text(
                          'user agreement',
                          style: TextStyle(fontSize: 13, color: rose, decoration: TextDecoration.underline),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    check2(remember, 'Remember Me', (v) => remember = v),
                    TextButton(
                      onPressed: () => toast(context, 'Password recovery is not set up yet'),
                      child: const Text('Forgot Password?'),
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              BlackButton(
                busy ? 'Please wait…' : (signUp ? 'SIGN UP  →' : 'LOG IN  →'),
                submit,
              ),
              TextButton(
                onPressed: switchPage,
                child: Text(
                  signUp ? 'Already have an account? Login' : "Don't have an account? Sign Up",
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Wave extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..cubicTo(s.width * .3, s.height * 1.3, s.width * .65, -s.height * .1, s.width, s.height * .5)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_Wave old) => false;
}
