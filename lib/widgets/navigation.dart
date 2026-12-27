import 'package:flutter/material.dart';
import '../data/db.dart';
import '../screens/auth/login_screen.dart';
import '../screens/orders.dart';
import '../screens/shop/main_screen.dart';
import 'widgets.dart';

// ===== nav_bar.dart =====
// The one bottom bar used all over the store.
// Without onTap (on inner pages) a tap goes back to the chosen main tab.
class StoreNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int>? onTap;
  const StoreNavBar({super.key, required this.index, this.onTap});

  static const apricot = Color(0xFFD98B63);
  static const darkApricot = Color(0xFF9C5A3C);
  static const items = [
    (Icons.home_outlined, 'Home'),
    (Icons.shopping_bag_outlined, 'Cart'),
    (Icons.favorite_border_rounded, 'Wishlist'),
    (Icons.person_outline_rounded, 'Profile'),
    (Icons.grid_view_rounded, 'Categories'),
  ];

  void select(BuildContext context, int i) {
    // A guest goes straight to the login page instead of a profile.
    if (i == 3 && Session.isGuest) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen(signUp: false)),
      );
      return;
    }
    if (onTap != null) return onTap!(i);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => MainScreen(start: i)),
      (_) => false,
    );
  }

  Widget item(BuildContext context, int i, bool dark) {
    final (icon, text) = items[i];
    final selected = i == index;
    final color = selected ? darkApricot : apricot;
    final image = Icon(icon, size: 25, color: color);
    return Expanded(
      child: InkWell(
        onTap: () => select(context, i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFF7EBE1) : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: i != 1
                  ? image
                  : ValueListenableBuilder<int>(
                      valueListenable: Db.cartCount,
                      builder: (_, count, __) => Badge(
                        isLabelVisible: count > 0,
                        label: Text('$count'),
                        child: image,
                      ),
                    ),
            ),
            const SizedBox(height: 3),
            Text(
              text,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: dark ? Colors.white70 : const Color(0xFF3E2723),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Session.isStaff) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? const Color(0xFF1E1E1E) : const Color(0xFFFFFDFC),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(
          color: dark ? Colors.white10 : const Color(0xFFF7EBE1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              // Categories is shown second; its number stays 4.
              for (final i in const [0, 4, 1, 2, 3]) item(context, i, dark),
            ],
          ),
        ),
      ),
    );
  }
}

// ===== user_drawer.dart =====
// The side menu of a customer (or guest). No admin tools here.
class UserDrawer extends StatelessWidget {
  const UserDrawer({super.key});

  void tab(BuildContext context, int i) => Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => MainScreen(start: i)),
    (_) => false,
  );

  Widget item(BuildContext context, IconData icon, String title, Widget page, {bool login = false}) =>
      ListTile(
        leading: Icon(icon, color: rose),
        title: Text(title),
        onTap: () {
          Navigator.pop(context);
          push(context, login && Session.isGuest ? const LoginScreen(signUp: false) : page);
        },
      );

  @override
  Widget build(BuildContext context) => Drawer(
    child: ListView(
      children: [
        DrawerHeader(
          child: Text('ELEGANCE\n${Session.email}', style: heading),
        ),
        ListTile(
          leading: const Icon(Icons.home_outlined, color: rose),
          title: const Text('Home'),
          onTap: () => tab(context, 0),
        ),
        ListTile(
          leading: const Icon(Icons.person_outline, color: rose),
          title: const Text('My Profile'),
          onTap: () => tab(context, 3),
        ),
        item(context, Icons.receipt_long, 'My Orders', const OrdersScreen(), login: true),
        if (!Session.isGuest)
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Log out'),
            onTap: () async {
              await Db.saveSetting('user', '');
              Session.start(null);
              Db.cartCount.value = 0;
              if (context.mounted) tab(context, 0);
            },
          ),
      ],
    ),
  );
}
