import 'package:flutter/material.dart';
import '../../data/db.dart';
import '../../widgets/widgets.dart';
import 'home_screen.dart';
import 'product_lists.dart';

// All categories as photo cards. A tap opens that category's products.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Text('Categories', style: heading),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: .8,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final c in categories)
            Pressable(
              onTap: () => push(
                context,
                AllProductsScreen(
                  title: label(c),
                  where: (p) => inCategory(p, c),
                ),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: SizedBox(
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Photo(cover(c), decodeWidth: 500),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(label(c), style: heading.copyWith(fontSize: 16)),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}
