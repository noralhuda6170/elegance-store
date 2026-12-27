import 'package:flutter/material.dart';
import '../../data/db.dart';
import '../../widgets/widgets.dart';
import 'detail_screen.dart';

// ===== all_products_screen.dart =====
// The admin deletes a product with a long press.
Future<void> confirmDelete(
  BuildContext context,
  Item p,
  VoidCallback onDone,
) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Delete ${p['name']}?'),
      content: const Text('Old orders are kept.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  if (await guard(context, () => Db.deleteProduct(p['id'] as int))) onDone();
}

// A list of products: everything, a category, a season or the offers.
class AllProductsScreen extends StatefulWidget {
  final String title;
  final bool Function(Item)? where;
  final bool search;
  const AllProductsScreen({
    super.key,
    this.title = 'All Products',
    this.where,
    this.search = false,
  });

  @override
  State<AllProductsScreen> createState() => _AllProductsScreenState();
}

class _AllProductsScreenState extends State<AllProductsScreen> {
  late Future<List<Item>> products = Db.products();
  String query = '';
  int order = 0; // 1: low price first, -1: high price first

  void reload() {
    if (!mounted) return;
    setState(() {
      products = Db.products();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: const StoreNavBar(index: 0),
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        PopupMenuButton<int>(
          icon: const Icon(Icons.sort),
          onSelected: (v) => setState(() => order = v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 0, child: Text('Default')),
            PopupMenuItem(value: 1, child: Text('Price: low to high')),
            PopupMenuItem(value: -1, child: Text('Price: high to low')),
          ],
        ),
      ],
    ),
    body: Load(products, (all) {
      final items = all
          .where(
            (p) =>
                (widget.where?.call(p) ?? true) &&
                '${p['name']} ${p['category']}'.toLowerCase().contains(query),
          )
          .toList();
      if (order != 0) {
        items.sort(
          (a, b) => order * (a['price'] as int).compareTo(b['price'] as int),
        );
      }
      final grid = ProductGrid(
        items,
        onLongPress: Session.isAdmin
            ? (p) => confirmDelete(context, p, reload)
            : null,
        onReturn: reload,
      );
      final top = <Widget>[
          if (widget.search) ...[
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => query = v.toLowerCase()),
              decoration: field(
                'Search',
              ).copyWith(prefixIcon: const Icon(Icons.search)),
            ),
            const SizedBox(height: 16),
          ],
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Empty(Icons.checkroom_outlined, 'New pieces coming soon'),
            ),
      ];
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverList.list(children: top),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: .6,
                mainAxisSpacing: 18,
                crossAxisSpacing: 14,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) => KeyedSubtree(
                key: ValueKey(items[i]['id']),
                child: grid.card(context, items[i]),
              ),
            ),
          ),
        ],
      );
    }),
  );
}

// ===== favorites_screen.dart =====
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  Future<void> remove(Item p) async {
    await Db.removeFavorite(p['id'] as int);
    if (!mounted) return;
    setState(() {});
    toast(context, 'Removed from favorites');
  }

  Widget card(Item p) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: AspectRatio(
      aspectRatio: .65,
      child: Pressable(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => DetailScreen(p)),
          );
          if (mounted) setState(() {});
        },
        child: Container(
          decoration: BoxDecoration(
            color: peach,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 28),
                child: Photo('${p['image']}', fit: BoxFit.contain),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: IconButton.filled(
                  tooltip: 'Remove from favorites',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: brown,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.favorite),
                  onPressed: () => remove(p),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Load(Db.favorites(), (items) {
    if (items.isEmpty) {
      return const Empty(Icons.favorite_border, 'No favorites yet');
    }
    // Staggered layout: the right column starts higher than the left one.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 64,
                  child: Text(
                    'Favorites',
                    style: heading.copyWith(fontSize: 26),
                  ),
                ),
                for (var i = 1; i < items.length; i += 2) card(items[i]),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i += 2) card(items[i]),
              ],
            ),
          ),
        ],
      ),
    );
  });
}
