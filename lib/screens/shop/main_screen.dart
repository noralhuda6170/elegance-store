import 'package:flutter/material.dart';
import '../../data/db.dart';
import '../../widgets/navigation.dart';
import '../../widgets/widgets.dart';
import '../account.dart';
import '../admin.dart';
import '../orders.dart';
import 'categories_screen.dart';
import 'home_screen.dart';
import 'product_lists.dart';

class MainScreen extends StatefulWidget {
  final int start; // the tab shown first
  const MainScreen({super.key, this.start = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int index = widget.start;

  @override
  void initState() {
    super.initState();
    Db.refreshCartCount();
  }

  @override
  Widget build(BuildContext context) => Session.isStaff
      ? const AdminMain()
      : Scaffold(
    appBar: index == 0
        ? AppBar(toolbarHeight: 44, title: const Text('ELEGANCE'))
        : null,
    drawer: const UserDrawer(),
    body: SafeArea(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, .03),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(index),
          child: [
            const HomeScreen(),
            const CartScreen(),
            const FavoritesScreen(),
            const ProfileScreen(),
            const CategoriesScreen(),
          ][index],
        ),
      ),
    ),
    bottomNavigationBar: StoreNavBar(
      index: index,
      onTap: (i) => setState(() => index = i),
    ),
  );
}
