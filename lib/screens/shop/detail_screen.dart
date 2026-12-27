import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/db.dart';
import '../../widgets/elegance_art.dart';
import '../../widgets/widgets.dart';

class DetailScreen extends StatefulWidget {
  final Item product;
  const DetailScreen(this.product, {super.key});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  String size = ''; // nothing until the customer chooses
  late bool available = widget.product['available'] != 0;

  bool get isShoe => inCategory(widget.product, 'Shoes');
  List<String> get sizes =>
      isShoe ? ['36', '37', '38', '39', '40'] : ['S', 'M', 'L', 'XL', 'XXL'];
  int qty = 1;
  String color = ''; // empty means the colour in the photo
  static const colors = {
    'Beige': Color(0xFFE5CDB5),
    'Brown': Color(0xFF4A2F22),
    'Rose': Color(0xFFC98D87),
  };
  bool favorite = false;
  int reviews = 0;
  double average = 0;

  int get id => widget.product['id'] as int;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final liked = await Db.isFavorite(id);
    final rating = await Db.rating(id);
    if (!mounted) return;
    setState(() {
      favorite = liked;
      reviews = rating['total'] as int;
      average = (rating['average'] as num?)?.toDouble() ?? 0;
    });
  }

  Future<void> toggleFavorite() async {
    await save(
      () => favorite ? Db.removeFavorite(id) : Db.addFavorite(id),
      favorite ? 'Removed from favorites' : 'Added to favorites',
    );
    await refresh();
  }

  Future<void> rate(int stars) async {
    await save(() => Db.rate(id, stars), 'Thanks for your rating');
    await refresh();
  }

  static const about = {
    'cat_blouses': 'An ivory satin blouse with a tie neck.',
    'b1': 'An ivory double-breasted blazer with a flared peplum waist.',
    'b2': 'A brown wrap blazer with a draped side detail.',
    'b3': 'A red off-shoulder blazer with a wide collar and gold buttons.',
    'b4': 'An orange fitted blazer with an asymmetric hem.',
    'b5': 'A black tailored blazer with a gold side buckle.',
    's1': 'An ivory skirt suit with a printed neck scarf and slim belt.',
    's2': 'A taupe skirt suit with a white tie-neck blouse.',
    's3': 'A light blue tweed suit with gold buttons and a long skirt.',
    's4': 'A royal blue lace dress with a peplum waist.',
    's5': 'A lavender skirt suit with a belted peplum jacket.',
    'b6': 'An olive faux-leather jacket with a faux-fur collar.',
    'b7': 'A belted tweed jacket with faux-fur cuffs.',
    'b8': 'A burgundy faux-leather wrap jacket with a tie belt.',
    'b9': 'A grey short trench jacket with a tie belt.',
    'b10': 'A beige off-shoulder blouse gathered with a metal brooch.',
    'b11': 'A burgundy fitted blouse with gold buttons.',
    'b12': 'An ivory wrap blouse with a wide collar.',
    'b13': 'A plaid draped blouse with an asymmetric hem.',
    'k5': 'A camel suede-look flared midi skirt.',
    'k6': 'A dark brown suede-look long skirt.',
    'k1': 'A light blue satin midi skirt.',
    'k2': 'An ivory satin skirt with a black lace hem.',
    'k3': 'A red satin midi skirt.',
    'k4': 'A cream satin skirt with a small floral print.',
    's6': 'A burgundy two-piece suit with a buttoned vest and wide pants.',
    's7': 'A lilac suit with a wrap blazer and straight pants.',
    's8': 'A light blue vest and pleated pants set.',
    's9': 'A brown suit with a belted blazer and wide pants.',
    's10': 'A camel suit with rolled sleeves and wide-leg pants.',
    's11': 'A burgundy fitted blazer with gold buttons and wide pants.',
    's12': 'A dark brown suit with a neck tie and wide-leg pants.',
    's13': 'An ivory blazer, satin blouse and belted pants.',
    't1': 'Red high-waisted pants with a straight wide leg.',
    't2': 'Brown wide-leg pants with front pleat stitching.',
    't3': 'Taupe flared pants with a two-button waistband.',
    't4': 'Ivory wide-leg pants with a slim black belt.',
    't5': 'Khaki wide-leg pants with a high pleated waist.',
  };

  Future<void> save(Future<void> Function() action, String message) async {
    if (Session.isGuest) return toast(context, 'Please login first');
    if (await guard(context, action) && mounted) toast(context, message);
  }

  Widget round(IconData icon, VoidCallback onTap) => IconButton.filled(
    style: IconButton.styleFrom(
      backgroundColor: Colors.white.withAlpha(200),
      foregroundColor: ink,
    ),
    icon: Icon(icon, size: 20),
    onPressed: onTap,
  );

  void info(String title, String body) => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(title: Text(title), content: Text(body)),
  );

  Future<void> share() async {
    final p = widget.product;
    await Clipboard.setData(
      ClipboardData(text: '${p['name']} - \$${p['price']} at Elegance Store'),
    );
    if (mounted) toast(context, 'Product details copied');
  }

  Future<void> addToCart() async {
    if (size.isEmpty) return toast(context, 'Choose a size first');
    final choice = color.isEmpty ? size : '$size, $color';
    if (Session.isGuest) return toast(context, 'Please login first');
    String? existing;
    final ok = await guard(context, () async {
      existing = await Db.addToCart(id, choice, qty);
    });
    if (!ok || !mounted) return;
    toast(
      context,
      existing == null
          ? 'Added to bag'
          : 'Already in your bag (size $existing)',
    );
  }

  Widget swatch(String name, Widget child) => GestureDetector(
    onTap: () => setState(() => color = name),
    child: Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color == name ? brown : Colors.transparent,
          width: 2,
        ),
      ),
      child: ClipOval(child: SizedBox(width: 30, height: 30, child: child)),
    ),
  );

  Widget sizeBox(String value) => Expanded(
    child: GestureDetector(
      onTap: () => setState(() => size = value),
      child: Container(
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: size == value ? brown : null,
          border: Border.all(color: size == value ? brown : sand),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: size == value ? Colors.white : null,
          ),
        ),
      ),
    ),
  );

  Widget header() {
    final line = Container(width: 34, height: 1.2, color: tan);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            line,
            const SizedBox(width: 8),
            CustomPaint(size: const Size(20, 13), painter: Crown()),
            const SizedBox(width: 8),
            line,
          ],
        ),
        Text(
          'ELEGANCE',
          style: heading.copyWith(fontSize: 20, letterSpacing: 2, color: rose),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            height: MediaQuery.sizeOf(context).height * .42,
            color: peach,
            child: CustomPaint(
              painter: EleganceArt(),
              child: SafeArea(
                bottom: false,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(60, 52, 60, 10),
                      child: Photo('${p['image']}', fit: BoxFit.contain),
                    ),
                    Positioned(top: 8, left: 0, right: 0, child: Center(child: header())),
                    Positioned(
                      top: 6,
                      left: 8,
                      child: round(Icons.arrow_back_ios_new, () => Navigator.pop(context)),
                    ),
                    Positioned(top: 6, right: 8, child: round(Icons.share_outlined, share)),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: caramel,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text('Formal Collection', style: TextStyle(fontSize: 12)),
                    ),
                    Text('SKU: $id'),
                  ],
                ),
                const SizedBox(height: 6),
                Text('${p['name']}', style: heading.copyWith(fontSize: 20)),
                Row(
                  children: [
                    Expanded(child: PriceText(p, size: 24)),
                    TextButton.icon(
                      icon: const Icon(Icons.star_rounded),
                      label: Text(
                        reviews == 0
                            ? 'No ratings yet'
                            : '${average.toStringAsFixed(1)} ($reviews)',
                      ),
                      onPressed: null,
                    ),
                  ],
                ),
                Text(about[p['image']] ?? 'A new piece in our collection.'),
                const Divider(height: 22),
                const Text('Select Color', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    swatch('', Photo('${p['image']}', fit: BoxFit.cover)),
                    for (final c in colors.entries)
                      swatch(c.key, ColoredBox(color: c.value)),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Select Size', style: TextStyle(fontWeight: FontWeight.bold)),
                    TextButton(
                      onPressed: () => info(
                        'Size Guide',
                        isShoe
                            ? 'EU sizes 36 to 40. Choose your usual shoe size.'
                            : 'Sizes S to XXL. Choose your usual size.',
                      ),
                      child: const Text('Size Guide →'),
                    ),
                  ],
                ),
                Row(children: [for (final v in sizes) sizeBox(v)]),
                const Divider(height: 22),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Quantity', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.remove),
                      onPressed: qty > 1 ? () => setState(() => qty--) : null,
                    ),
                    SizedBox(width: 36, child: Text('$qty', textAlign: TextAlign.center)),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add),
                      onPressed: qty < maxQty ? () => setState(() => qty++) : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (Session.can('products'))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('In stock'),
                    value: available,
                    onChanged: (v) async {
                      if (await guard(context, () => Db.setAvailable(id, v)) && mounted) {
                        setState(() => available = v);
                      }
                    },
                  ),
                const Text('Rate this product'),
                Row(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.star_border, color: rose),
                        onPressed: () => rate(star),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      // Stays at the bottom of the screen
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Row(
            children: [
              IconButton.filledTonal(
                iconSize: 24,
                icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
                onPressed: toggleFavorite,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: brown,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: Text(
                    available
                        ? 'Add to Bag • \$${(p['price'] as int) * qty}'
                        : 'Out of Stock',
                  ),
                  onPressed: available ? addToCart : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
