import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/db.dart';
import '../screens/shop/detail_screen.dart';
import '../theme/app_theme.dart';
export '../theme/app_theme.dart';
export 'navigation.dart';

// ===== common.dart =====
final darkMode = ValueNotifier<bool>(false);

InputDecoration field(String hint) => InputDecoration(
  hintText: hint,
  filled: true,
  border: OutlineInputBorder(
    borderSide: BorderSide.none,
    borderRadius: BorderRadius.circular(30),
  ),
);

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ),
  );

// Runs an action and shows a clear message if it fails. True when it worked.
Future<bool> guard(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    debugPrint('Action failed: $e');
    if (context.mounted) {
      toast(
        context,
        e is StoreError ? e.message : 'Something went wrong, please try again',
      );
    }
    return false;
  }
}

Future<void> push(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

class Photo extends StatelessWidget {
  final String name;
  final BoxFit fit;
  // A fixed decode width, for photos whose size is animated.
  final int? decodeWidth;
  const Photo(
    this.name, {
    super.key,
    this.fit = BoxFit.cover,
    this.decodeWidth,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => name.startsWith('/')
        // Photo picked by the admin from the gallery
        ? Image.file(
            File(name),
            fit: fit,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.image_outlined, color: brown),
          )
        : Image.asset(
            // Product photos are transparent PNGs
            'assets/images/$name.${RegExp(r'^([bskth]\d+|logo)$').hasMatch(name) ? 'png' : 'jpg'}',
            fit: fit,
            width: double.infinity,
            height: double.infinity,
            cacheWidth:
                decodeWidth ??
                (box.maxWidth.isFinite && box.maxWidth > 0
                    ? (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
                          .round()
                    : 600),
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: peach,
              child: Center(child: Icon(Icons.image_outlined, color: brown)),
            ),
          ),
  );
}

class BlackButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  const BlackButton(this.text, this.onPressed, {super.key});

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: rose,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(54),
    ),
    onPressed: onPressed,
    child: Text(text),
  );
}

class Load extends StatelessWidget {
  final Future<List<Item>> future;
  final Widget Function(List<Item>) builder;
  const Load(this.future, this.builder, {super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Item>>(
    future: future,
    builder: (_, s) {
      if (s.hasError) {
        debugPrint('Loading failed: ${s.error}');
        return const Center(child: Text('Could not load, please try again'));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      return builder(s.data!);
    },
  );
}

class ItemCard extends StatelessWidget {
  final Item item;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const ItemCard(
    this.item,
    this.subtitle, {
    super.key,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      contentPadding: const EdgeInsets.all(10),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 56,
          height: 56,
          color: Colors.white,
          child: Photo('${item['image']}', fit: BoxFit.contain),
        ),
      ),
      title: Text(
        '${item['name']}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(subtitle),
      trailing: trailing,
      onTap: onTap,
    ),
  );
}

class Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  const Empty(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: peach,
          child: Icon(icon, size: 40, color: brown),
        ),
        const SizedBox(height: 14),
        Text(text, style: heading),
      ],
    ),
  );
}

// Opens a page as a window that slides over the current screen.
Future<void> sheet(BuildContext context, Widget page) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  clipBehavior: Clip.antiAlias,
  showDragHandle: true,
  builder: (_) => FractionallySizedBox(heightFactor: .92, child: page),
);

// ===== motion.dart =====
// Fades in while sliding up; later items start a little later.
class FadeSlideIn extends StatelessWidget {
  final int order;
  final Widget child;
  const FadeSlideIn({super.key, this.order = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final step = order.clamp(0, 5);
    final total = 450 + step * 90;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(step * 90 / total, 1, curve: Curves.easeOutCubic),
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

// Shrinks a little while pressed.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTapDown: (_) => setState(() => down = true),
    onTapUp: (_) => setState(() => down = false),
    onTapCancel: () => setState(() => down = false),
    onTap: widget.onTap,
    onLongPress: widget.onLongPress,
    child: AnimatedScale(
      scale: down ? .95 : 1,
      duration: const Duration(milliseconds: 120),
      child: widget.child,
    ),
  );
}

// Bounces into place, used for the selected tab.
class PopIn extends StatelessWidget {
  final Widget child;
  const PopIn({super.key, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .6, end: 1),
    duration: const Duration(milliseconds: 400),
    curve: Curves.easeOutBack,
    builder: (_, value, child) => Transform.scale(scale: value, child: child),
    child: child,
  );
}

// ===== product.dart =====
// The price, with the old one crossed out when there is a discount.
class PriceText extends StatelessWidget {
  final Item p;
  final double size;
  final Color color;
  const PriceText(this.p, {super.key, this.size = 16, this.color = brown});

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '\$${p['price']}',
            style: TextStyle(
              color: color,
              fontSize: size,
              fontWeight: FontWeight.bold,
            ),
          ),
          if ((p['discount'] as int? ?? 0) > 0)
            TextSpan(
              text: '  \$${p['old_price']}',
              style: TextStyle(
                color: color.withAlpha(150),
                fontSize: size * .75,
                decoration: TextDecoration.lineThrough,
              ),
            ),
        ],
      ),
    ),
  );
}

class HeartButton extends StatefulWidget {
  final int productId;
  const HeartButton(this.productId, {super.key});

  @override
  State<HeartButton> createState() => _HeartButtonState();
}

class _HeartButtonState extends State<HeartButton> {
  bool liked = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void didUpdateWidget(HeartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    refresh();
  }

  Future<void> refresh() async {
    final value = await Db.isFavorite(widget.productId);
    if (mounted && value != liked) setState(() => liked = value);
  }

  Future<void> toggle() async {
    if (Session.isGuest) return toast(context, 'Please login first');
    HapticFeedback.mediumImpact();
    await (liked
        ? Db.removeFavorite(widget.productId)
        : Db.addFavorite(widget.productId));
    await refresh();
  }

  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: 'Favorite',
    style: IconButton.styleFrom(backgroundColor: peach, foregroundColor: brown),
    // the heart pops when it changes
    icon: AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        child: child,
      ),
      child: Icon(
        liked ? Icons.favorite : Icons.favorite_border,
        key: ValueKey(liked),
      ),
    ),
    onPressed: toggle,
  );
}

class ProductGrid extends StatelessWidget {
  final List<Item> items;
  final void Function(Item)? onLongPress;
  final VoidCallback? onReturn;
  const ProductGrid(this.items, {super.key, this.onLongPress, this.onReturn});

  Widget card(BuildContext context, Item p) => RepaintBoundary(
    child: Pressable(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => DetailScreen(p)),
        );
        onReturn?.call();
      },
      onLongPress: onLongPress == null ? null : () => onLongPress!(p),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: peach, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F9C5A3C),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                    child: Photo('${p['image']}', fit: BoxFit.contain),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Transform.scale(
                      scale: .8,
                      child: HeartButton(p['id'] as int),
                    ),
                  ),
                  if ((p['discount'] as int? ?? 0) > 0)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: brown,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '-${p['discount']}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (p['rating'] != null)
                    Text(
                      '★ ${(p['rating'] as num).toStringAsFixed(1)}',
                      style: const TextStyle(color: brown, fontSize: 12),
                    ),
                  SizedBox(
                    height: 38,
                    child: Text(
                      '${p['name']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ink,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: PriceText(p, size: 17)),
                      // Opens the product, so a size is chosen before adding.
                      IconButton.filled(
                        tooltip: p['available'] == 0 ? 'Out of Stock' : 'Add to Cart',
                        style: IconButton.styleFrom(
                          backgroundColor: brown,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.shopping_bag_outlined, size: 20),
                        onPressed: p['available'] == 0
                            ? null
                            : () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => DetailScreen(p)),
                                );
                                onReturn?.call();
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GridView.count(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisCount: 2,
    childAspectRatio: .6,
    mainAxisSpacing: 18,
    crossAxisSpacing: 14,
    children: [
      for (var i = 0; i < items.length; i++)
        FadeSlideIn(
          key: ValueKey(items[i]['id']),
          order: i,
          child: card(context, items[i]),
        ),
    ],
  );
}
