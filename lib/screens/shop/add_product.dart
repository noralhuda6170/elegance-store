import 'package:flutter/material.dart';
import '../../data/db.dart';
import '../../widgets/widgets.dart';

// Admin form. Returns true when a product was added.
Future<bool> productDialog(BuildContext context, [Item? p]) async {
  final name = TextEditingController(text: '${p?['name'] ?? ''}');
  final price = TextEditingController(text: '${p?['old_price'] ?? ''}');
  final discount = TextEditingController(text: '${p?['discount'] ?? 0}');
  final oldCategory = p == null ? null : '${p['category']}';
  var type = categories.firstWhere(
    (c) => c == oldCategory?.split(',').first,
    orElse: () => categories.first,
  );
  final firstType = type;
  var season = seasons.firstWhere(
    (s) => s == '${p?['season']}'.split(',').first,
    orElse: () => seasons.first,
  );
  String? image = p?['image'] as String?;
  String error = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (_, update) => AlertDialog(
        title: Text(p == null ? 'Add product' : 'Edit product'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (image != null)
                SizedBox(
                  height: 120,
                  child: Photo(image!, fit: BoxFit.contain),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choose photo'),
                onPressed: () async {
                  try {
                    final path = await pickPhoto(1000);
                    if (path != null && dialog.mounted) {
                      update(() {
                        image = path;
                        error = '';
                      });
                    }
                  } catch (e) {
                    debugPrint('Photo failed: $e');
                    if (dialog.mounted) {
                      update(
                        () => error = 'Could not add the photo, try again',
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 8),
              TextField(controller: name, decoration: field('Name')),
              const SizedBox(height: 8),
              TextField(
                controller: price,
                keyboardType: TextInputType.number,
                decoration: field('Price in dollars'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: discount,
                keyboardType: TextInputType.number,
                decoration: field(
                  'Discount %',
                ).copyWith(labelText: 'Discount %'),
              ),
              DropdownButton<String>(
                value: type,
                isExpanded: true,
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c, child: Text(label(c))),
                ],
                onChanged: (v) => update(() => type = v!),
              ),
              DropdownButton<String>(
                value: season,
                isExpanded: true,
                items: [
                  for (final s in seasons)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => update(() => season = v!),
              ),
            ],
          ),
        ),
        actions: [
          if (error.isNotEmpty)
            Text(error, style: const TextStyle(color: Colors.red)),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final off = int.tryParse(discount.text);
              if (name.text.trim().isEmpty ||
                  (int.tryParse(price.text) ?? 0) <= 0 ||
                  image == null ||
                  off == null ||
                  off < 0 ||
                  off > 90) {
                update(
                  () => error =
                      'Add a photo, a name, a price and a discount 0-90',
                );
                return;
              }
              Navigator.pop(dialog, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return false;
  return guard(
    context,
    () => p == null
        ? Db.addProduct(name.text.trim(), int.parse(price.text), type, image!, season, int.parse(discount.text))
        : AdminDb.updateProduct(
            p['id'] as int,
            name.text,
            int.parse(price.text),
            int.parse(discount.text),
            // Keeps a product listed in two sections unless the admin moves it.
            type == firstType ? oldCategory! : type,
            image!,
            season,
          ),
  );
}
