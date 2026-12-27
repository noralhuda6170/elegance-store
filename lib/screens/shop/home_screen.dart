import 'dart:io';
import 'package:flutter/material.dart';
import '../../data/db.dart';
import '../../widgets/widgets.dart';
import '../orders.dart';
import 'product_lists.dart';

// ===== home_screen.dart =====
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Item>> products = Db.products();

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      products = Db.products();
    });
  }

  Future<void> open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    await reload();
  }

  // Store highlights shown under the banner (display only).
  Widget features() => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: Border.all(color: tan.withAlpha(90)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (icon, label) in const [
          (Icons.diamond_outlined, 'PREMIUM\nQUALITY'),
          (Icons.workspace_premium_outlined, 'EXCLUSIVE\nDESIGNS'),
          (Icons.payments_outlined, 'CASH ON\nDELIVERY'),
          (Icons.local_shipping_outlined, 'FAST\nDELIVERY'),
        ])
          Expanded(
            child: Column(
              children: [
                Icon(icon, size: 28, color: brown),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: .8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget header() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              child: Text(
                'ELEGANCE',
                style: heading.copyWith(
                  fontSize: 30,
                  letterSpacing: 4,
                  color: brown,
                ),
              ),
            ),
            const FittedBox(
              child: Text(
                'YOUR STYLE, YOUR ELEGANCE',
                style: TextStyle(fontSize: 10, letterSpacing: 2, color: brown),
              ),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Search',
        icon: const Icon(Icons.search_rounded, color: brown),
        onPressed: () =>
            open(const AllProductsScreen(title: 'Search', search: true)),
      ),
      IconButton(
        tooltip: 'Cart',
        icon: const Icon(Icons.shopping_bag_outlined, color: brown),
        onPressed: () => open(
          Scaffold(
            bottomNavigationBar: const StoreNavBar(index: 1),
            appBar: AppBar(),
            body: const SafeArea(child: CartScreen()),
          ),
        ),
      ),
    ],
  );

  Widget hero() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: peach,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(
            'THE NEW COLLECTION',
            style: TextStyle(color: brown, letterSpacing: 2, fontSize: 12),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
          child: Text(
            'Timeless Elegance',
            style: heading.copyWith(fontSize: 28, color: Colors.black87),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'Discover your signature style.',
            style: TextStyle(color: Colors.black54),
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: brown),
          onPressed: () => open(const AllProductsScreen()),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: const Text(
            'SHOP NOW',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: const AspectRatio(
            aspectRatio: 591 / 788,
            child: Photo('hero'),
          ),
        ),
      ],
    ),
  );

  Widget title(String text, [VoidCallback? viewAll]) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(text, style: heading)),
        if (viewAll != null)
          TextButton.icon(
            onPressed: viewAll,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: const Text('View All'),
          ),
      ],
    ),
  );

  Widget grid(
    Future<List<Item>> future,
    List<Item> Function(List<Item>) pick,
    String empty,
  ) => FutureBuilder<List<Item>>(
    future: future,
    builder: (_, snapshot) {
      if (!snapshot.hasData) return const SizedBox(height: 120);
      final items = pick(snapshot.data!);
      if (items.isEmpty) {
        return Text(empty, style: const TextStyle(color: Colors.grey));
      }
      return ProductGrid(
        items,
        onLongPress: Session.isAdmin
            ? (p) => confirmDelete(context, p, reload)
            : null,
        onReturn: reload,
      );
    },
  );

  Widget closing() => Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(vertical: 30),
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: peach,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        Text(
          'Elegance is a Choice.',
          textAlign: TextAlign.center,
          style: heading.copyWith(color: brown, fontSize: 22),
        ),
        const SizedBox(height: 8),
        const Text(
          'Discover the beauty of your own style.',
          textAlign: TextAlign.center,
          style: TextStyle(color: brown),
        ),
      ],
    ),
  );

  // One tile of the winter mosaic. Every tile opens the winter clothes.
  Widget winterTile(String photo, {BoxFit fit = BoxFit.contain}) => Expanded(
    child: Pressable(
      onTap: () => open(
        AllProductsScreen(
          title: 'Winter Collection',
          where: (p) => inSeason(p, 'Winter'),
        ),
      ),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        padding: EdgeInsets.all(fit == BoxFit.contain ? 8 : 0),
        decoration: BoxDecoration(
          color: peach,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Photo(photo, fit: fit),
      ),
    ),
  );

  // Two stacked photos beside one tall photo.
  Widget winterCollection() => SizedBox(
    height: 340,
    child: Row(
      children: [
        Expanded(
          child: Column(
            children: [
              winterTile('winter_jacket', fit: BoxFit.cover),
              const SizedBox(height: 12),
              winterTile('winter_coat', fit: BoxFit.cover),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(children: [winterTile('winter', fit: BoxFit.cover)]),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    // Pull down to refresh
    body: RefreshIndicator(
      color: brown,
      onRefresh: reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          header(),
          const SizedBox(height: 16),
          hero(),
          title('Why Choose Elegance?'),
          features(),
          title('Shop By Category'),
          const CategoryCarousel(),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => open(
                AllProductsScreen(
                  title: 'Winter Collection',
                  where: (p) => inSeason(p, 'Winter'),
                ),
              ),
              child: const Text('Winter Collection  →', style: heading),
            ),
          ),
          winterCollection(),
          title('New Arrivals', () => open(const AllProductsScreen())),
          grid(products, (all) {
            // Four full-price pieces: a suit, pants, a skirt and a jacket.
            const picks = ['s5', 't1', 'k1', 'b6'];
            return [
              for (final image in picks)
                ...all.where((p) => p['image'] == image),
            ];
          }, 'No products yet'),
          closing(),
          // Ratings and reviews are the last thing on the home page.
          const CustomerReviews(),
        ],
      ),
    ),
  );
}

// Real reviews written by signed-in customers, with their profile photos.
class CustomerReviews extends StatefulWidget {
  const CustomerReviews({super.key});

  @override
  State<CustomerReviews> createState() => _CustomerReviewsState();
}

class _CustomerReviewsState extends State<CustomerReviews> {
  Future<void> write() async {
    if (Session.isGuest) return toast(context, 'Please login first');
    var stars = 5;
    var body = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          title: const Text('Your review'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  child: Row(
                    children: [
                      for (var n = 1; n <= 5; n++)
                        IconButton(
                          icon: Icon(
                            n <= stars ? Icons.star : Icons.star_border,
                            color: rose,
                          ),
                          onPressed: () => update(() => stars = n),
                        ),
                    ],
                  ),
                ),
                TextField(
                  maxLength: 150,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'Write here'),
                  onChanged: (v) => body = v,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Send'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (await guard(context, () => Db.addComment(stars, body)) && mounted) {
      setState(() {});
    }
  }

  Widget card(Item c) {
    final photo = c['photo'] as String?;
    final hasPhoto = photo != null && File(photo).existsSync();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: peach,
          foregroundImage: hasPhoto ? FileImage(File(photo)) : null,
          child: const Icon(Icons.person, color: brown),
        ),
        title: Text(
          '${c['name']}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var n = 1; n <= 5; n++)
                  Icon(
                    n <= (c['stars'] as int) ? Icons.star : Icons.star_border,
                    size: 16,
                    color: rose,
                  ),
              ],
            ),
            Text('${c['body']}'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 24),
      const Text('Ratings & Reviews', style: heading),
      const SizedBox(height: 10),
      Load(Db.comments(), (list) {
        if (list.isEmpty) {
          return const Text(
            'No reviews yet. Be the first!',
            style: TextStyle(color: Colors.grey),
          );
        }
        // Average of the reviews shown below.
        final average =
            list.fold<int>(0, (s, c) => s + (c['stars'] as int)) / list.length;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const Icon(Icons.star, color: rose),
                  const SizedBox(width: 6),
                  Text('${average.toStringAsFixed(1)} out of 5', style: heading),
                ],
              ),
            ),
            for (final c in list) card(c),
          ],
        );
      }),
      TextButton.icon(
        icon: const Icon(Icons.rate_review_outlined),
        label: const Text('Write a review'),
        onPressed: write,
      ),
    ],
  );
}

// ===== categories_screen.dart =====
// The photo shown for each category.
String cover(String c) => switch (c) {
  'Shoes' => 'shoes',
  'Blouses' => 'blouses_cover',
  'Suits' || 'Skirts' || 'Jackets' || 'Pants' => 'cat_${c.toLowerCase()}',
  _ => 'logo', // categories added by the admin
};

// Photo cards for every category, used here and on the home page.
class CategoryCarousel extends StatefulWidget {
  const CategoryCarousel({super.key});

  @override
  State<CategoryCarousel> createState() => _CategoryCarouselState();
}

class _CategoryCarouselState extends State<CategoryCarousel> {
  // Starts far from zero so it can be swiped both ways without an end.
  final start = categories.length * 100;
  late final controller = PageController(
    initialPage: start,
    viewportFraction: .64,
  );
  late int current = start;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void tap(int i) {
    if (i != current) {
      controller.animateToPage(
        i,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
      return;
    }
    final c = categories[i % categories.length];
    push(
      context,
      AllProductsScreen(title: label(c), where: (p) => inCategory(p, c)),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final width = box.maxWidth;
      final height = width * .82;
      return Column(
        children: [
          SizedBox(
            height: height,
            child: PageView.builder(
              controller: controller,
              onPageChanged: (i) => setState(() => current = i),
              itemBuilder: (_, i) => AnimatedBuilder(
                animation: controller,
                builder: (_, __) {
                  final page = controller.position.haveDimensions
                      ? controller.page!
                      : current.toDouble();
                  final side = (i - page).clamp(-1.0, 1.0);
                  final t = side.abs();
                  final c = categories[i % categories.length];
                  return Align(
                    // Side cards lean towards the middle so they stay visible.
                    alignment: Alignment(-side, 0),
                    child: Pressable(
                      onTap: () => tap(i),
                      child: SizedBox(
                        width: width * (.60 - .45 * t),
                        height: height * (1 - .60 * t),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          // Fixed width: not decoded again on every swipe frame
                          child: Photo(cover(c), decodeWidth: 700),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(label(categories[current % categories.length]), style: heading),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var d = 0; d < categories.length; d++)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: d == current % categories.length
                        ? brown
                        : brown.withAlpha(70),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}
