import 'dart:io';
import 'package:flutter/material.dart';
import '../data/db.dart';
import '../widgets/widgets.dart';
import 'auth/login_screen.dart';
import 'orders.dart';
import 'shop/main_screen.dart';
import 'shop/product_lists.dart';

// ===== profile_screen.dart =====
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> open(Widget page) async {
    await push(context, page);
    if (mounted) setState(() {});
  }

  void info(String title, String body) => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(title: Text(title), content: Text(body)),
  );

  Future<void> logout() async {
    await Db.saveSetting('user', '');
    Session.start(null);
    Db.cartCount.value = 0;
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (_) => false,
    );
  }

  Widget item(IconData icon, String title, VoidCallback onTap, {Color? color}) =>
      ListTile(
        dense: true,
        visualDensity: const VisualDensity(vertical: -2),
        leading: Icon(icon, color: color ?? ink),
        title: Text(title, style: TextStyle(fontSize: 15, color: color)),
        trailing: color == null ? const Icon(Icons.chevron_right) : null,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    // A guest has no profile, only the general settings.
    if (Session.isGuest) return const LoginScreen(signUp: false);
    return SafeArea(
      child: FutureBuilder<Item>(
        future: Db.profile(),
        builder: (_, snapshot) {
          final profile = snapshot.data ?? <String, Object?>{};
          final photo = profile['photo'] as String?;
          final hasPhoto = photo != null && File(photo).existsSync();
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              const Text('Profile', textAlign: TextAlign.center, style: heading),
              const SizedBox(height: 10),
              Center(
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: caramel,
                  foregroundImage: hasPhoto ? FileImage(File(photo)) : null,
                  child: const Icon(Icons.person, size: 46, color: rose),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${profile['name'] ?? Session.email}',
                textAlign: TextAlign.center,
                style: heading.copyWith(fontSize: 17),
              ),
              const SizedBox(height: 8),
              item(Icons.person_outline, 'Account', () => sheet(context, const EditProfileScreen()).then((_) {
                if (mounted) setState(() {});
              })),
              item(Icons.assignment_outlined, 'My Orders', () => open(const OrdersScreen())),
              item(Icons.favorite_border, 'Wishlist', () => open(Scaffold(appBar: AppBar(), body: const FavoritesScreen()))),
              item(Icons.location_on_outlined, 'Saved Address', () => sheet(context, const EditProfileScreen()).then((_) {
                if (mounted) setState(() {});
              })),
              item(Icons.dark_mode_outlined, 'Dark Mode', () => darkMode.value = !darkMode.value),
              item(Icons.assignment_return_outlined, 'Return Policy', () => info('Return Policy', 'To ask about a return, contact the store with your order number.')),
              item(Icons.lock_outline, 'Privacy Policy', () => info('Privacy Policy', 'Your account and order details are stored on this device and used only for your orders.')),
              item(Icons.logout, 'Log Out', logout, color: Colors.red),
            ],
          );
        },
      ),
    );
  }
}

// ===== edit_profile_screen.dart =====
// Lets the user choose a photo and keeps a permanent copy of it.
Future<bool> pickProfilePhoto() async {
  final path = await pickPhoto(600);
  if (path == null) return false;
  await Db.saveProfile({'photo': path});
  return true;
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final current = TextEditingController();
  final next = TextEditingController();

  @override
  void initState() {
    super.initState();
    Db.profile().then((p) {
      if (!mounted) return;
      name.text = '${p['name'] ?? ''}';
      phone.text = '${p['phone'] ?? ''}';
      address.text = '${p['address'] ?? ''}';
    });
  }

  @override
  void dispose() {
    for (final c in [name, phone, address, current, next]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (phone.text.trim().isNotEmpty && !Db.validPhone(phone.text.trim())) {
      return toast(context, 'Enter a valid phone number');
    }
    if (next.text.isNotEmpty) {
      if (!Db.strongPassword(next.text)) {
        return toast(
          context,
          'New password: 8+ characters with a letter and a number',
        );
      }
      if (!await Db.changePassword(current.text, next.text)) {
        if (mounted) toast(context, 'Current password is wrong');
        return;
      }
    }
    await Db.saveProfile({
      'name': name.text.trim(),
      'phone': phone.text.trim(),
      'address': address.text.trim(),
    });
    if (!mounted) return;
    toast(context, 'Profile saved');
    Navigator.pop(context);
  }

  Widget input(
    TextEditingController c,
    String hint, {
    bool hidden = false,
    TextInputType? type,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      obscureText: hidden,
      keyboardType: type,
      decoration: field(hint),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit Profile')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      children: [
        input(name, 'Full name'),
        input(phone, 'Phone number', type: TextInputType.phone),
        input(address, 'Delivery address'),
        const SizedBox(height: 5),
        const Text('Change password', style: heading),
        const SizedBox(height: 8),
        input(current, 'Current password', hidden: true),
        input(next, 'New password', hidden: true),
        const SizedBox(height: 10),
        BlackButton('Save', submit),
      ],
    ),
  );
}
