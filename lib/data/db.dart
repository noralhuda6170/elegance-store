import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

// ===== db.dart =====
typedef Item = Map<String, Object?>;

// A product can belong to several categories, separated by commas.
bool inCategory(Item p, String name) =>
    '${p['category']}'.split(',').contains(name);

final categories = <String>[
  'Suits', 'Skirts', 'Jackets', 'Pants', 'Blouses', 'Shoes', //
];
const seasons = ['Spring', 'Summer', 'Autumn', 'Winter'];
String label(String category) =>
    const {'Skirts': 'Long Skirts', 'Pants': 'Trousers'}[category] ?? category;
bool inSeason(Item p, String name) =>
    '${p['season']}'.split(',').contains(name);

// Product columns: 'price' is the price after the discount.
const _product =
    'p.id, p.name, p.image, p.category, p.season, p.discount, '
    'p.price AS old_price, p.price * (100 - p.discount) / 100 AS price, '
    '(SELECT AVG(stars) FROM reviews r WHERE r.product_id = p.id) AS rating, '
    'p.available';

const maxQty = 10; // most pieces of one item (and size) in the cart

// A rule was broken; the message is safe to show to the user.
class StoreError implements Exception {
  final String message;
  const StoreError(this.message);
  @override
  String toString() => message;
}

class Session {
  static int? userId;
  static String role = 'guest';
  static String email = 'Guest';
  static bool get isAdmin => role == 'admin';
  static bool can(String permission) => isAdmin;
  static bool get isStaff => isAdmin;
  static bool get isGuest => userId == null;

  static void start(Item? user) {
    userId = user?['id'] as int?;
    role = user?['role'] as String? ?? 'guest';
    email = user?['email'] as String? ?? 'Guest';
  }
}

class Db {
  static final cartCount = ValueNotifier<int>(0);

  static Future<void> refreshCartCount() async {
    final items = await cart();
    cartCount.value = items.fold(0, (sum, i) => sum + (i['qty'] as int));
  }

  static Future<void> setAvailable(int id, bool value) async {
    AdminDb.require('products');
    await (await db).update(
      'products',
      {'available': value ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<List<Item>> users() async {
    AdminDb.require('users');
    return (await db).rawQuery(
      'SELECT u.email, u.role, p.name, p.phone FROM users u LEFT JOIN profiles p ON p.user_id = u.id ORDER BY u.id',
    );
  }

  static Future<Database>? _db;

  // Old format (email + SHA-256), kept so existing accounts can still sign in.
  static String hash(String email, String password) =>
      sha256.convert(utf8.encode('$email:$password')).toString();

  // Random salt and repeated rounds. v3 uses fewer rounds than v2, so that
  // signing in is quick on a phone. v2 passwords still work.
  static String secureHash(
    String password, [
    String? salt,
    String version = 'v3',
  ]) {
    final random = Random.secure();
    salt ??= base64Url.encode(List.generate(16, (_) => random.nextInt(256)));
    final mac = Hmac(sha256, utf8.encode(password));
    var digest = mac.convert(utf8.encode(salt)).bytes;
    final rounds = version == 'v2' ? 20000 : 3000;
    for (var i = 0; i < rounds; i++) {
      digest = mac.convert(digest).bytes;
    }
    return '$version\$$salt\$${base64Url.encode(digest)}';
  }

  static bool verify(String email, String password, String stored) {
    final parts = stored.split('\$');
    if (parts.length != 3) return stored == hash(email, password);
    return stored == secureHash(password, parts[1], parts[0]);
  }

  // Password hashing is heavy, so it runs away from the screen's thread.
  static Future<String> _hashInBackground(String password) =>
      Isolate.run(() => secureHash(password));

  static Future<bool> _verifyInBackground(
    String email,
    String password,
    String stored,
  ) => Isolate.run(() => verify(email, password, stored));

  // At least 8 characters with a letter and a number.
  static bool strongPassword(String p) =>
      p.length >= 8 &&
      RegExp(r'[A-Za-z]').hasMatch(p) &&
      RegExp(r'\d').hasMatch(p);

  static int _requireUser() =>
      Session.userId ?? (throw const StoreError('Please login first'));

  static void _checkQty(int qty) {
    if (qty < 1 || qty > maxQty) {
      throw const StoreError('Quantity must be between 1 and $maxQty');
    }
  }

  static void _checkStars(int stars) {
    if (stars < 1 || stars > 5) {
      throw const StoreError('Rating must be between 1 and 5 stars');
    }
  }

  static Future<void> _checkProduct(DatabaseExecutor d, int id) async {
    final rows = await d.query(
      'products',
      where: 'id = ? AND deleted = 0 AND available = 1',
      whereArgs: [id],
    );
    if (rows.isEmpty) throw const StoreError('This product is out of stock');
  }

  static bool validPhone(String p) =>
      RegExp(r'^\+?\d{8,15}$').hasMatch(p.replaceAll(' ', ''));

  // What is missing for an order, or null when the details are complete.
  static String? customerProblem(Item profile) {
    String text(String key) => '${profile[key] ?? ''}'.trim();
    if (text('name').isEmpty) return 'Add your name first';
    if (!validPhone(text('phone'))) return 'Add a valid phone number first';
    if (text('address').isEmpty) return 'Add your delivery address first';
    return null;
  }

  // Adds the shoes once, also to a database that already exists.
  static Future<void> _addShoes(Database db) async {
    await db.execute('CREATE TABLE IF NOT EXISTS seeded(name TEXT UNIQUE)');
    final done = await db.query(
      'seeded',
      where: 'name = ?',
      whereArgs: ['shoes'],
    );
    if (done.isNotEmpty) return;
    for (final (name, price, image) in const [
      ('Brown Slouch Boots', 180, 'h1'),
      ('Black Buckle Ankle Boots', 160, 'h2'),
      ('Burgundy Patent Pumps', 120, 'h3'),
      ('Ivory Ankle-Strap Heels', 110, 'h4'),
      ('Baby Blue Slingbacks', 115, 'h5'),
      ('Cream Knee-High Boots', 190, 'h6'),
    ]) {
      await db.insert('products', {
        'name': name,
        'price': price,
        'image': image,
        'category': 'Shoes',
      });
    }
    await db.insert('seeded', {'name': 'shoes'});
  }

  // Adds seasons, discounts and two new arrivals without losing old data.
  static Future<void> _addSeasons(Database db) async {
    final done = await db.query(
      'seeded',
      where: 'name = ?',
      whereArgs: ['seasons'],
    );
    if (done.isNotEmpty) return;
    await db.transaction((t) async {
      await t.execute("ALTER TABLE products ADD COLUMN season TEXT DEFAULT ''");
      await t.execute(
        'ALTER TABLE products ADD COLUMN discount INTEGER DEFAULT 0',
      );
      await t.execute(
        'ALTER TABLE products ADD COLUMN deleted INTEGER DEFAULT 0',
      );
      await t.insert('products', {
        'name': 'Pink Blazer',
        'price': 140,
        'image': 'pink_blazer',
        'category': 'Blazers',
      });
      await t.insert('products', {
        'name': 'Sky Blue Suit',
        'price': 230,
        'image': 'sky_suit',
        'category': 'Suits',
      });
      const bySeason = {
        'Spring': [
          's1',
          's3',
          's4',
          's5',
          's7',
          'k1',
          'k4',
          'h4',
          'h5',
          'pink_blazer',
          'sky_suit',
        ],
        'Summer': ['b1', 's8', 's13', 'k2', 't4', 'h3'],
        'Autumn': ['b2', 'b4', 's2', 's9', 's10', 't2', 't3', 't5', 'h1'],
        'Winter': ['b3', 'b5', 's6', 's11', 's12', 'k3', 't1', 'h2', 'h6'],
      };
      for (final entry in bySeason.entries) {
        for (final image in entry.value) {
          await t.update(
            'products',
            {'season': entry.key},
            where: 'image = ?',
            whereArgs: [image],
          );
        }
      }
      for (final (image, off) in const [
        ('b4', 30),
        ('s7', 25),
        ('k3', 20),
        ('t2', 20),
        ('h3', 15),
        ('h1', 25),
      ]) {
        await t.update(
          'products',
          {'discount': off},
          where: 'image = ?',
          whereArgs: [image],
        );
      }
      await t.insert('seeded', {'name': 'seasons'});
    });
  }

  // Jackets, a blouse, offers, order details and saved settings.
  static Future<void> _upgradeStore(Database db) async {
    final done = await db.query('seeded', where: 'name = ?', whereArgs: ['v2']);
    if (done.isNotEmpty) return;
    await db.transaction((t) async {
      for (final column in [
        'size TEXT',
        'order_no INTEGER',
        'customer TEXT',
        'phone TEXT',
        'address TEXT',
      ]) {
        await t.execute('ALTER TABLE orders ADD COLUMN $column');
      }
      await t.execute('UPDATE orders SET order_no = id');
      await t.execute(
        'CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT)',
      );
      await t.execute(
        "UPDATE products SET category = 'Blazers,Jackets' WHERE category = 'Blazers'",
      );
      await t.insert('products', {
        'name': 'Ivory Tie-Neck Blouse',
        'price': 75,
        'image': 'cat_blouses',
        'category': 'Blouses',
        'season': 'Spring',
        'discount': 20,
      });
      for (final (image, off) in const [('b2', 15), ('b3', 10), ('b5', 20)]) {
        await t.update(
          'products',
          {'discount': off},
          where: 'image = ?',
          whereArgs: [image],
        );
      }
      await t.insert('seeded', {'name': 'v2'});
    });
  }

  // These three photos are banners, not products. Hides them if added before.
  static Future<void> _hideBannerProducts(Database db) async {
    const where = "image IN ('boots_ivory', 'suit_chocolate', 'suit_taupe')";
    for (final table in ['cart', 'favorites']) {
      await db.delete(
        table,
        where: 'product_id IN (SELECT id FROM products WHERE $where)',
      );
    }
    await db.update('products', {'deleted': 1}, where: where);
  }

  // Hides the photos that have a background, and keeps skirt suits in Suits only.
  static Future<void> _cleanCatalog(Database db) async {
    const where = "image IN ('pink_blazer', 'sky_suit', 'cat_blouses')";
    for (final table in ['cart', 'favorites']) {
      await db.delete(
        table,
        where: 'product_id IN (SELECT id FROM products WHERE $where)',
      );
    }
    await db.update('products', {'deleted': 1}, where: where);
    await db.update('products', {
      'category': 'Suits',
    }, where: "image IN ('s1', 's2', 's3', 's4', 's5')");
  }

  // Adds the new winter jackets and skirts once.
  static Future<void> _addWinterPieces(Database db) async {
    final done = await db.query(
      'seeded',
      where: 'name = ?',
      whereArgs: ['winter2'],
    );
    if (done.isNotEmpty) return;
    await db.transaction((t) async {
      for (final (name, price, image, category) in const [
        ('Olive Fur-Collar Jacket', 190, 'b6', 'Jackets'),
        ('Tweed Fur-Cuff Jacket', 210, 'b7', 'Jackets'),
        ('Burgundy Leather Jacket', 180, 'b8', 'Jackets'),
        ('Grey Belted Trench Jacket', 160, 'b9', 'Jackets'),
        ('Camel Suede Skirt', 110, 'k5', 'Skirts'),
        ('Dark Brown Suede Skirt', 130, 'k6', 'Skirts'),
      ]) {
        await t.insert('products', {
          'name': name,
          'price': price,
          'image': image,
          'category': category,
          'season': 'Winter',
        });
      }
      await t.insert('seeded', {'name': 'winter2'});
    });
  }

  // Adds the new blouses once.
  static Future<void> _addBlouses(Database db) async {
    final done = await db.query(
      'seeded',
      where: 'name = ?',
      whereArgs: ['blouses'],
    );
    if (done.isNotEmpty) return;
    await db.transaction((t) async {
      for (final (name, price, image) in const [
        ('Beige Off-Shoulder Blouse', 85, 'b10'),
        ('Burgundy Gold-Button Blouse', 95, 'b11'),
        ('Ivory Wrap Blouse', 75, 'b12'),
        ('Plaid Draped Blouse', 80, 'b13'),
      ]) {
        await t.insert('products', {
          'name': name,
          'price': price,
          'image': image,
          'category': 'Blouses',
        });
      }
      await t.insert('seeded', {'name': 'blouses'});
    });
  }

  static Future<String?> setting(String key) async {
    final rows = await (await db).query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  static Future<void> saveSetting(String key, String value) async =>
      (await db).insert('settings', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  // Brings back the signed-in user after the app is closed.
  static Future<void> _addPayment() async {
    final columns = await (await db).rawQuery('PRAGMA table_info(orders)');
    if (columns.any((c) => c['name'] == 'payment')) return;
    await (await db).execute('ALTER TABLE orders ADD COLUMN payment TEXT');
  }

  // Categories added by the admin are kept in the settings table.
  static Future<void> addCategory(String value) async {
    AdminDb.require('products');
    final name = value.trim();
    if (name.isEmpty || name.contains(',')) {
      throw const StoreError('Enter a category name without commas');
    }
    if (categories.any((c) => c.toLowerCase() == name.toLowerCase())) {
      throw const StoreError('This category already exists');
    }
    final saved = await setting('categories') ?? '';
    await saveSetting('categories', saved.isEmpty ? name : '$saved,$name');
    categories.add(name);
  }

  // Keeps only warm clothes in the Winter collection. Runs once.
  static Future<void> _fixWinter() async {
    if (await setting('winter_fixed') == '1') return;
    final d = await db;
    await d.rawUpdate(
      "UPDATE products SET season = 'Autumn' WHERE image IN ('b3', 'b5', 's6', 's11', 's12', 'k3', 't1', 'h2', 'h6')",
    );
    await d.rawUpdate(
      "UPDATE products SET season = 'Winter' WHERE image IN ('b6', 'b7', 'b8', 'b9', 'k5', 'k6', 's3')",
    );
    await saveSetting('winter_fixed', '1');
  }

  static Future<void> restoreSession() async {
    await _fixWinter();
    for (final c in (await setting('categories') ?? '').split(',')) {
      if (c.isNotEmpty && !categories.contains(c)) categories.add(c);
    }
    await _addPayment();
    await AdminDb.setup();
    final id = int.tryParse(await setting('user') ?? '');
    final rows = id == null
        ? <Item>[]
        : await (await db).query('users', where: 'id = ? AND active = 1', whereArgs: [id]);
    if (rows.isNotEmpty) {
      Session.start(rows.first);
      return;
    }
    // The saved number points to no account, so it is removed.
    Session.start(null);
    await saveSetting('user', '');
  }

  // One shared opening, even when several screens ask at the same moment.
  static Future<Database> get db => _db ??= _open();

  static Future<Database> _open() async => openDatabase(
    join(await getDatabasesPath(), 'elegance_v11.db'),
    version: 1,
    // Created on open so existing accounts and orders are kept.
    onOpen: (db) async {
      await _addShoes(db);
      await _addSeasons(db);
      await _upgradeStore(db);
      await _hideBannerProducts(db);
      await _cleanCatalog(db);
      await _addWinterPieces(db);
      await _addBlouses(db);
      await db.execute(
        'CREATE TABLE IF NOT EXISTS profiles(user_id INTEGER PRIMARY KEY, name TEXT, phone TEXT, address TEXT, photo TEXT)',
      );
      final columns = await db.rawQuery('PRAGMA table_info(profiles)');
      if (!columns.any((col) => col['name'] == 'age')) {
        await db.execute('ALTER TABLE profiles ADD COLUMN age INTEGER');
      }
      await db.execute(
        'CREATE TABLE IF NOT EXISTS comments(id INTEGER PRIMARY KEY, name TEXT, stars INTEGER, body TEXT)',
      );
      final product = await db.rawQuery('PRAGMA table_info(products)');
      if (!product.any((c) => c['name'] == 'available')) {
        await db.execute(
          'ALTER TABLE products ADD COLUMN available INTEGER DEFAULT 1',
        );
      }
      final info = await db.rawQuery('PRAGMA table_info(comments)');
      if (!info.any((c) => c['name'] == 'user_id')) {
        await db.execute('ALTER TABLE comments ADD COLUMN user_id INTEGER');
        await db.execute('ALTER TABLE comments ADD COLUMN date TEXT');
      }
      // Removes the old demo comments so only real reviews are shown.
      for (final body in const [
        'Beautiful suits and the fabric is excellent.',
        'Very elegant, the size was just right.',
        'Fast delivery, I will order again.',
      ]) {
        await db.delete(
          'comments',
          where: 'body = ? AND user_id IS NULL',
          whereArgs: [body],
        );
      }
      // Merges older duplicate cart rows of the same product (at most maxQty).
      await db.execute(
        'UPDATE cart SET qty = MIN($maxQty, (SELECT SUM(c.qty) FROM cart c WHERE c.user_id = cart.user_id AND c.product_id = cart.product_id))',
      );
      await db.execute(
        'DELETE FROM cart WHERE id NOT IN (SELECT MIN(id) FROM cart GROUP BY user_id, product_id)',
      );
    },
    onCreate: (db, _) async {
      await db.execute(
        'CREATE TABLE users(id INTEGER PRIMARY KEY, email TEXT UNIQUE, password TEXT, role TEXT)',
      );
      await db.execute(
        'CREATE TABLE products(id INTEGER PRIMARY KEY, name TEXT, price INTEGER, image TEXT, category TEXT)',
      );
      await db.execute(
        'CREATE TABLE cart(id INTEGER PRIMARY KEY, user_id INTEGER, product_id INTEGER, size TEXT, qty INTEGER)',
      );
      await db.execute(
        'CREATE TABLE favorites(user_id INTEGER, product_id INTEGER, UNIQUE(user_id, product_id))',
      );
      await db.execute(
        'CREATE TABLE orders(id INTEGER PRIMARY KEY, user_id INTEGER, product_id INTEGER, qty INTEGER, step INTEGER, date TEXT, paid REAL)',
      );
      await db.execute(
        'CREATE TABLE reviews(user_id INTEGER, product_id INTEGER, stars INTEGER, UNIQUE(user_id, product_id))',
      );
      await db.insert('users', {
        'email': 'admin@store.com',
        // Ready-made secureHash of 'admin123', so the first sign in is not slowed
        // by converting an old-format password.
        'password':
            r'v2$gpMELvzJKTh5KyXvKUGS9A==$7lvUVuAgeZNqjezFi3JsN-LGzO3BnRK-eCuIHVcQ2y0=',
        'role': 'admin',
      });
      const seed = [
        ('Ivory Peplum Blazer', 150, 'b1', 'Blazers'),
        ('Brown Wrap Blazer', 130, 'b2', 'Blazers'),
        ('Red Off-Shoulder Blazer', 160, 'b3', 'Blazers'),
        ('Orange Asymmetric Blazer', 170, 'b4', 'Blazers'),
        ('Black Buckle Blazer', 180, 'b5', 'Blazers'),
        ('Ivory Scarf Skirt Suit', 260, 's1', 'Suits,Skirts'),
        ('Taupe Skirt Suit', 240, 's2', 'Suits,Skirts'),
        ('Light Blue Tweed Suit', 290, 's3', 'Suits,Skirts'),
        ('Royal Blue Lace Dress', 270, 's4', 'Suits,Skirts'),
        ('Lavender Belted Skirt Suit', 250, 's5', 'Suits,Skirts'),
        ('Burgundy Vest Suit', 220, 's6', 'Suits'),
        ('Lilac Pant Suit', 280, 's7', 'Suits'),
        ('Light Blue Vest Suit', 210, 's8', 'Suits'),
        ('Brown Belted Pant Suit', 260, 's9', 'Suits'),
        ('Camel Pant Suit', 240, 's10', 'Suits'),
        ('Burgundy Blazer Suit', 300, 's11', 'Suits'),
        ('Dark Brown Pant Suit', 290, 's12', 'Suits'),
        ('Ivory Three-Piece Suit', 340, 's13', 'Suits'),
        ('Light Blue Satin Skirt', 85, 'k1', 'Skirts'),
        ('Ivory Lace Satin Skirt', 130, 'k2', 'Skirts'),
        ('Red Satin Skirt', 95, 'k3', 'Skirts'),
        ('Floral Satin Skirt', 90, 'k4', 'Skirts'),
        ('Red Tailored Pants', 110, 't1', 'Pants'),
        ('Brown Pleated Pants', 95, 't2', 'Pants'),
        ('Taupe Flared Pants', 100, 't3', 'Pants'),
        ('Ivory Belted Pants', 105, 't4', 'Pants'),
        ('Khaki Wide-Leg Pants', 115, 't5', 'Pants'),
      ];
      for (final (name, price, image, category) in seed) {
        await db.insert('products', {
          'name': name,
          'price': price,
          'image': image,
          'category': category,
        });
      }
    },
  );

  static Future<Item?> login(String email, String password) async {
    final d = await db;
    final rows = await d.query('users', where: 'email = ?', whereArgs: [email]);
    if (rows.isEmpty) return null;
    final stored = rows.first['password'] as String;
    if (!await _verifyInBackground(email, password, stored)) return null;
    // Upgrades an old password the first time its owner signs in.
    if (!stored.startsWith('v3\$')) {
      final upgraded = await _hashInBackground(password);
      await d.update(
        'users',
        {'password': upgraded},
        where: 'id = ?',
        whereArgs: [rows.first['id']],
      );
    }
    return rows.first;
  }

  // Creates the account and its profile together. False if the email is used.
  static Future<bool> register(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    final hashed = await _hashInBackground(password);
    return (await db).transaction((t) async {
      final found = await t.query(
        'users',
        where: 'email = ?',
        whereArgs: [email],
      );
      if (found.isNotEmpty) return false;
      final id = await t.insert('users', {
        'email': email,
        'password': hashed,
        'role': 'user',
      });
      await t.insert('profiles', {
        'user_id': id,
        'name': name,
        'phone': phone,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return true;
    });
  }

  static Future<List<Item>> products() async => (await db).rawQuery(
    'SELECT $_product FROM products p WHERE p.deleted = 0',
  );

  static Future<List<Item>> bestSellers() async => (await db).rawQuery(
    'SELECT $_product FROM orders o JOIN products p ON p.id = o.product_id '
    'WHERE p.deleted = 0 AND o.step > 0 GROUP BY p.id ORDER BY SUM(o.qty) DESC LIMIT 4',
  );

  static Future<void> addProduct(
    String name,
    int price,
    String category,
    String image,
    String season,
    int discount,
  ) async {
    AdminDb.require('products');
    if (name.trim().isEmpty ||
        price <= 0 ||
        image.isEmpty ||
        discount < 0 ||
        discount > 90 ||
        !categories.contains(category) ||
        !seasons.contains(season)) {
      throw const StoreError('Invalid product details');
    }
    await checkNewName(name);
    await (await db).insert('products', {
      'name': name.trim(),
      'price': price,
      'image': image,
      'category': category,
      'season': season,
      'discount': discount,
    });
  }

  static Future<void> checkNewName(String name, [int? id]) async {
    final rows = await (await db).query(
      'products',
      where: 'deleted = 0 AND LOWER(TRIM(name)) = ? AND id != ?',
      whereArgs: [name.trim().toLowerCase(), id ?? -1],
    );
    if (rows.isNotEmpty) {
      throw const StoreError('A product with this name already exists');
    }
  }

  // The product is hidden so that old orders keep their details.
  static Future<void> deleteProduct(int id) async {
    AdminDb.require('products');
    await (await db).transaction((t) async {
      await t.delete('cart', where: 'product_id = ?', whereArgs: [id]);
      await t.delete('favorites', where: 'product_id = ?', whereArgs: [id]);
      await t.update(
        'products',
        {'deleted': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  // One row per product: it can't be added twice.
  // Returns the size already in the cart, or null if the product is new.
  static Future<String?> addToCart(
    int productId,
    String size, [
    int qty = 1,
  ]) async {
    final user = _requireUser();
    _checkQty(qty);
    if (size.isEmpty) throw const StoreError('Choose a size');
    final existing = await (await db).transaction<String?>((t) async {
      await _checkProduct(t, productId);
      const where = 'user_id = ? AND product_id = ?';
      final args = [user, productId];
      final rows = await t.query('cart', where: where, whereArgs: args);
      if (rows.isEmpty) {
        await t.insert('cart', {
          'user_id': user,
          'product_id': productId,
          'size': size,
          'qty': qty,
        });
        return null;
      }
      // Already in the cart: nothing is added. The cart's + changes quantity.
      return rows.first['size'] as String;
    });
    await refreshCartCount();
    return existing;
  }

  static Future<void> updateCart(int rowId, String size, int qty) async {
    final user = _requireUser();
    _checkQty(qty);
    await (await db).update(
      'cart',
      {'size': size, 'qty': qty},
      where: 'id = ? AND user_id = ?',
      whereArgs: [rowId, user],
    );
    await refreshCartCount();
  }

  // Customer reviews with the writer's own profile photo.
  static Future<List<Item>> comments() async => (await db).rawQuery(
    'SELECT c.name, c.stars, c.body, p.photo FROM comments c LEFT JOIN profiles p ON p.user_id = c.user_id WHERE c.user_id IS NOT NULL ORDER BY c.id DESC LIMIT 5',
  );

  // Each account has one review; writing again replaces it.
  static Future<void> addComment(int stars, String body) async {
    final user = _requireUser();
    _checkStars(stars);
    if (body.trim().isEmpty) throw const StoreError('Write your review first');
    final name = '${(await profile())['name'] ?? ''}'.trim();
    await (await db).transaction((t) async {
      await t.delete('comments', where: 'user_id = ?', whereArgs: [user]);
      await t.insert('comments', {
        'user_id': user,
        'name': name.isEmpty ? 'Elegance customer' : name,
        'stars': stars,
        'body': body.trim(),
        'date': DateTime.now().toIso8601String(),
      });
    });
  }

  static Future<List<Item>> _cartRows(
    DatabaseExecutor d,
    int user,
  ) => d.rawQuery(
    'SELECT $_product, c.id AS row_id, c.size, c.qty FROM cart c JOIN products p ON p.id = c.product_id WHERE c.user_id = ? AND p.deleted = 0',
    [user],
  );

  static Future<List<Item>> cart() async =>
      Session.isGuest ? <Item>[] : await _cartRows(await db, Session.userId!);

  // Both changes also match the user, so one account can't touch another's cart.
  static Future<void> setQty(int rowId, int qty) async {
    final user = _requireUser();
    _checkQty(qty);
    await (await db).update(
      'cart',
      {'qty': qty},
      where: 'id = ? AND user_id = ?',
      whereArgs: [rowId, user],
    );
    await refreshCartCount();
  }

  static Future<void> removeFromCart(int rowId) async {
    final user = _requireUser();
    await (await db).delete(
      'cart',
      where: 'id = ? AND user_id = ?',
      whereArgs: [rowId, user],
    );
    await refreshCartCount();
  }

  static Future<void> checkout(
    Item profile, [
    String payment = 'Cash on delivery',
  ]) async {
    final user = _requireUser();
    final problem = customerProblem(profile);
    if (problem != null) throw StoreError(problem);
    // Reading and writing in one transaction keeps the order consistent.
    await (await db).transaction((t) async {
      final items = await _cartRows(t, user);
      if (items.isEmpty) throw const StoreError('Your cart is empty');
      final earlier = await t.query(
        'orders',
        where: 'user_id = ?',
        whereArgs: [user],
        limit: 1,
      );
      final rate = earlier.isEmpty ? .5 : 1.0;
      final last = await t.rawQuery(
        'SELECT COALESCE(MAX(order_no), 0) AS n FROM orders',
      );
      final number = (last.first['n'] as int) + 1;
      for (final i in items) {
        final qty = i['qty'] as int;
        final price = i['price'] as int;
        _checkQty(qty);
        if (i['available'] == 0) {
          throw StoreError('${i['name']} is out of stock');
        }
        if (price <= 0) throw const StoreError('A product has a wrong price');
        await t.insert('orders', {
          'user_id': user,
          'product_id': i['id'],
          'qty': qty,
          'step': 1,
          'date': DateTime.now().toIso8601String(),
          'paid': price * qty * rate,
          'size': i['size'],
          'order_no': number,
          'payment': payment,
          'customer': '${profile['name']}'.trim(),
          'phone': '${profile['phone']}'.trim(),
          'address': '${profile['address']}'.trim(),
        });
      }
      await t.delete('cart', where: 'user_id = ?', whereArgs: [user]);
    });
    await refreshCartCount();
  }

  // 50% off the user's first order.
  static Future<bool> firstOrder() async =>
      Session.isGuest ||
      (await (await db).query(
        'orders',
        where: 'user_id = ?',
        whereArgs: [Session.userId],
        limit: 1,
      )).isEmpty;

  static Future<bool> isFavorite(int productId) async =>
      !Session.isGuest &&
      (await (await db).query(
        'favorites',
        where: 'user_id = ? AND product_id = ?',
        whereArgs: [Session.userId, productId],
      )).isNotEmpty;

  static Future<void> removeFavorite(int productId) async => (await db).delete(
    'favorites',
    where: 'user_id = ? AND product_id = ?',
    whereArgs: [Session.userId, productId],
  );

  static Future<Item> rating(int productId) async => (await (await db).rawQuery(
    'SELECT COUNT(*) AS total, AVG(stars) AS average FROM reviews WHERE product_id = ?',
    [productId],
  )).first;

  static Future<void> rate(int productId, int stars) async {
    final user = _requireUser();
    _checkStars(stars);
    final d = await db;
    await _checkProduct(d, productId);
    await d.insert('reviews', {
      'user_id': user,
      'product_id': productId,
      'stars': stars,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<Item> profile() async {
    final rows = await (await db).query(
      'profiles',
      where: 'user_id = ?',
      whereArgs: [Session.userId],
    );
    return rows.isEmpty ? <String, Object?>{} : rows.first;
  }

  // Updates only the given columns and keeps the rest.
  static Future<void> saveProfile(Map<String, Object?> values) async =>
      (await db).insert('profiles', {
        ...await profile(),
        ...values,
        'user_id': Session.userId,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  static Future<bool> changePassword(String current, String next) async {
    final d = await db;
    final rows = await d.query(
      'users',
      where: 'id = ?',
      whereArgs: [Session.userId],
    );
    if (rows.isEmpty ||
        !await _verifyInBackground(
          Session.email,
          current,
          rows.first['password'] as String,
        )) {
      return false;
    }
    final hashed = await _hashInBackground(next);
    await d.update(
      'users',
      {'password': hashed},
      where: 'id = ?',
      whereArgs: [Session.userId],
    );
    return true;
  }

  // Numbers shown on the profile page.
  static Future<(int, int, int)> stats() async {
    final d = await db;
    Future<int> count(String table) async =>
        (await d.rawQuery(
              'SELECT COUNT(*) AS n FROM $table WHERE user_id = ?',
              [Session.userId],
            )).first['n']
            as int;
    final orders =
        (await d.rawQuery(
              'SELECT COUNT(DISTINCT order_no) AS n FROM orders WHERE user_id = ?',
              [Session.userId],
            )).first['n']
            as int;
    return (orders, await count('favorites'), await count('reviews'));
  }

  static Future<void> addFavorite(int productId) async {
    final user = _requireUser();
    await (await db).insert('favorites', {
      'user_id': user,
      'product_id': productId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  static Future<List<Item>> favorites() async => (await db).rawQuery(
    'SELECT $_product FROM favorites f JOIN products p ON p.id = f.product_id WHERE f.user_id = ?',
    [Session.userId],
  );

  static Future<List<Item>> orders() async => (await db).rawQuery(
    'SELECT $_product, o.id AS row_id, o.qty, o.step, o.date, o.paid, o.size, o.order_no, o.customer, o.phone, o.address, o.payment FROM orders o JOIN products p ON p.id = o.product_id '
    '${Session.can('orders') ? '' : 'WHERE o.user_id = ? '}ORDER BY o.id DESC',
    Session.can('orders') ? [] : [Session.userId],
  );

  // step: 1 Pending .. 5 Delivered, 0 Rejected, -1 Cancelled.
  static Future<void> setStep(int orderNo, int step) async {
    AdminDb.require('orders');
    await (await db).transaction((t) async {
      final rows = await t.query(
        'orders',
        where: 'order_no = ?',
        whereArgs: [orderNo],
        limit: 1,
      );
      if (rows.isEmpty) throw const StoreError('Order not found');
      final now = rows.first['step'] as int;
      final next = now >= 1 && now < 5 && step == now + 1;
      final reject = now == 1 && step == 0;
      final cancel = now >= 2 && now <= 4 && step == -1;
      if (!next && !reject && !cancel) {
        throw const StoreError('This status change is not allowed');
      }
      await t.update(
        'orders',
        {'step': step},
        where: 'order_no = ?',
        whereArgs: [orderNo],
      );
    });
  }
}

// ===== admin_db.dart =====
// Admin-only operations. Every operation checks the permission.
class AdminDb {
  static void require(String permission) {
    if (!Session.can(permission)) throw const StoreError('Not allowed');
  }

  static Future<void> setup() async {
    final d = await Db.db;
    final columns = await d.rawQuery('PRAGMA table_info(users)');
    if (!columns.any((c) => c['name'] == 'active')) {
      await d.execute('ALTER TABLE users ADD COLUMN active INTEGER DEFAULT 1');
    }
  }

  static Future<List<Item>> counts() async => (await Db.db).rawQuery(
    'SELECT COUNT(*) AS total, SUM(active) AS active, '
    "SUM(role = 'admin') AS admins FROM users",
  );

  static Future<void> updateProduct(int id, String name, int price, int discount, String category, String image, String season) async {
    require('products');
    if (name.trim().isEmpty || price <= 0 || discount < 0 || discount > 90 || image.isEmpty) {
      throw const StoreError('Check the name, price and discount (0 to 90)');
    }
    await Db.checkNewName(name, id);
    await (await Db.db).update(
      'products',
      {'name': name.trim(), 'price': price, 'discount': discount, 'category': category, 'image': image, 'season': season},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

// ===== photos.dart =====
// Picks a photo and keeps a permanent copy. Null if the user cancels.
// Errors are passed to the caller so it can tell the user.
Future<String?> pickPhoto(double maxWidth) async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: maxWidth,
  );
  if (file == null) return null;
  // A new name each time, so one photo never overwrites another.
  final name =
      'photo_${DateTime.now().microsecondsSinceEpoch}${extension(file.path)}';
  final copy = await File(file.path).copy(join(await getDatabasesPath(), name));
  return copy.path;
}
