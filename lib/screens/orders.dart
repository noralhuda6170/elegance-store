import 'package:flutter/material.dart';
import '../data/db.dart';
import '../widgets/widgets.dart';
import 'admin.dart';

// ===== cart_screen.dart =====
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  Future<bool> run(Future<void> Function() action) async {
    final ok = await guard(context, action);
    if (mounted) setState(() {});
    return ok;
  }

  Future<void> change(Item i, int by) => run(() {
    final row = i['row_id'] as int;
    var qty = (i['qty'] as int) + by;
    // An older cart may hold more than the limit; minus brings it back.
    if (by < 0 && qty > maxQty) qty = maxQty;
    return qty < 1 ? Db.removeFromCart(row) : Db.setQty(row, qty);
  });

  // Changes the size and quantity; a chosen colour is kept.
  Future<void> edit(Item i) async {
    final parts = '${i['size']}'.split(', ');
    var size = parts.first;
    var qty = (i['qty'] as int).clamp(1, maxQty);
    final sizes = inCategory(i, 'Shoes')
        ? ['36', '37', '38', '39', '40']
        : ['S', 'M', 'L', 'XL', 'XXL'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          title: Text('${i['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
                children: [
                  for (final v in sizes)
                    ChoiceChip(
                      label: Text(v),
                      selected: size == v,
                      onSelected: (_) => update(() => size = v),
                    ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove),
                    onPressed: qty > 1 ? () => update(() => qty--) : null,
                  ),
                  Text('$qty'),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: qty < maxQty ? () => update(() => qty++) : null,
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final choice = [size, ...parts.skip(1)].join(', ');
    await run(() => Db.updateCart(i['row_id'] as int, choice, qty));
  }

  Future<void> checkout() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: Db.firstOrder(),
    builder: (_, first) => Load(Db.cart(), (items) {
      if (items.isEmpty) {
        return const Empty(Icons.shopping_bag_outlined, 'Your cart is empty');
      }
      final total = items.fold<int>(
        0,
        (sum, i) => sum + (i['price'] as int) * (i['qty'] as int),
      );
      final discount = first.data == true ? total / 2 : 0.0;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('My Cart', style: heading),
          const SizedBox(height: 16),
          for (final i in items)
            // Swipe the item away to remove it
            Dismissible(
              key: ValueKey(i['row_id']),
              direction: DismissDirection.endToStart,
              background: const Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(right: 24),
                  child: Icon(Icons.delete_outline, color: brown, size: 32),
                ),
              ),
              confirmDismiss: (_) async {
                await run(() => Db.removeFromCart(i['row_id'] as int));
                return false;
              },
              child: Column(
                children: [
                  ItemCard(i, 'Size ${i['size']}  \$${i['price']}'),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => change(i, -1),
                      ),
                      Text('${i['qty']}'),
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: brown),
                        onPressed: () => change(i, 1),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                        onPressed: () => edit(i),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Delete'),
                        onPressed: () =>
                            run(() => Db.removeFromCart(i['row_id'] as int)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (discount > 0)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('First order -50%', style: TextStyle(color: brown)),
                Text(
                  '-\$${discount.toStringAsFixed(2)}',
                  style: const TextStyle(color: brown),
                ),
              ],
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total', style: heading),
              Text(
                '\$${(total - discount).toStringAsFixed(2)}',
                style: heading,
              ),
            ],
          ),
          const SizedBox(height: 16),
          BlackButton('Checkout', checkout),
        ],
      );
    }),
  );
}

// ===== checkout_screen.dart =====
// Step 1: review the order and delivery details, then confirm the booking.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  List<Item>? items;
  bool first = false;
  bool busy = false;
  String payment = 'Cash on delivery';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final profile = await Db.profile();
    final cart = await Db.cart();
    final isFirst = await Db.firstOrder();
    if (!mounted) return;
    name.text = '${profile['name'] ?? ''}';
    phone.text = '${profile['phone'] ?? ''}';
    address.text = '${profile['address'] ?? ''}';
    setState(() {
      items = cart;
      first = isFirst;
    });
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    address.dispose();
    super.dispose();
  }

  Future<void> confirm() async {
    if (busy) return;
    final details = <String, Object?>{
      'name': name.text.trim(),
      'phone': phone.text.replaceAll(' ', ''),
      'address': address.text.trim(),
    };
    final problem = Db.customerProblem(details);
    if (problem != null) return toast(context, problem);
    setState(() => busy = true);
    final ok = await guard(context, () async {
      await Db.saveProfile(details);
      await Db.checkout(details, payment);
    });
    if (!mounted) return;
    if (!ok) {
      setState(() => busy = false);
      return;
    }
    // The newest order comes first.
    final order = groupOrders(await Db.orders()).first;
    if (!mounted) return;
    final total = order.fold<double>(0, (s, i) => s + (i['paid'] as num));
    final view = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.check_circle, size: 70, color: Colors.green),
        title: const Text('Your order has been placed!', textAlign: TextAlign.center),
        content: Text(
          'Order #${order.first['order_no']}  •  \$${total.toStringAsFixed(2)}\n${order.first['payment'] ?? 'Cash on delivery'}',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Done')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('View Order')),
        ],
      ),
    );
    if (view == true && mounted) await sheet(context, TrackOrderScreen(order));
    if (mounted) Navigator.pop(context);
  }

  Widget method(String label) => Expanded(
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        backgroundColor: payment == label ? peach : null,
        side: BorderSide(
          color: payment == label ? rose : tan,
          width: payment == label ? 2 : 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: () => setState(() => payment = label),
      child: Text(label, textAlign: TextAlign.center),
    ),
  );

  Widget line(String left, String right, [TextStyle? style]) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(child: Text(left, style: style)),
        Text(right, style: style),
      ],
    ),
  );

  Widget field(
    String label,
    TextEditingController c,
    IconData icon, {
    int lines = 1,
    TextInputType? type,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: c,
      maxLines: lines,
      keyboardType: type,
      decoration: InputDecoration(
        hintText: label,
        isDense: true,
        filled: true,
        prefixIcon: Icon(icon, color: rose),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final list = items;
    final subtotal = (list ?? <Item>[]).fold<int>(
      0,
      (s, i) => s + (i['price'] as int) * (i['qty'] as int),
    );
    final discount = first ? subtotal / 2 : 0.0;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Delivery details', style: heading),
                const SizedBox(height: 8),
                field('Full name', name, Icons.person_outline),
                field('Phone number', phone, Icons.phone_outlined, type: TextInputType.phone),
                field(
                  'Delivery address (city, street, landmark)',
                  address,
                  Icons.location_on_outlined,
                  lines: 2,
                ),
                const SizedBox(height: 8),
                const Text('Payment method', style: heading),
                const SizedBox(height: 8),
                Row(
                  children: [
                    method('Cash on delivery'),
                    const SizedBox(width: 10),
                    method('Card on delivery'),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Order summary', style: heading),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        for (final i in list)
                          line(
                            '#${i['id']}  ${i['name']} (${i['size']}) ×${i['qty']}',
                            '\$${(i['price'] as int) * (i['qty'] as int)}',
                          ),
                        if (discount > 0)
                          line('First order discount', '-\$${discount.toStringAsFixed(2)}'),
                        const Divider(),
                        line(
                          'Total',
                          '\$${(subtotal - discount).toStringAsFixed(2)}',
                          heading.copyWith(color: rose),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                BlackButton(busy ? 'Please wait…' : 'Place Order', confirm),
              ],
            ),
    );
  }
}

// ===== orders_screen.dart =====
// One entry per order, holding all of its products.
List<List<Item>> groupOrders(List<Item> rows) {
  final groups = <int, List<Item>>{};
  for (final r in rows) {
    groups.putIfAbsent(r['order_no'] as int, () => []).add(r);
  }
  return groups.values.toList();
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  @override
  Widget build(BuildContext context) => Session.can('orders')
      ? const AdminOrdersScreen()
      : Scaffold(
    bottomNavigationBar: const StoreNavBar(index: 3),
    appBar: AppBar(title: const Text('Orders')),
    body: Load(Db.orders(), (rows) {
      if (rows.isEmpty) {
        return const Empty(Icons.local_shipping_outlined, 'No orders yet');
      }
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final items in groupOrders(rows))
            ItemCard(
              items.first,
              'Order #${items.first['order_no']} - ${items.length} product(s)',
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await sheet(context, TrackOrderScreen(items));
                if (mounted) setState(() {});
              },
            ),
        ],
      );
    }),
  );
}

// ===== track_order_screen.dart =====
class TrackOrderScreen extends StatefulWidget {
  final List<Item> items;
  const TrackOrderScreen(this.items, {super.key});

  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen> {
  static const green = Color(0xFF5BAA5E);
  static const steps = [
    ('Order Placed', 'We have received your order'),
    ('Order Confirmed', 'Your order has been confirmed'),
    ('Order Processed', 'We are preparing your order'),
    ('Ready To Ship', 'Your order is ready for shipping'),
    ('Out For Delivery', 'Your order is out for delivery'),
  ];

  late int current = widget.items.first['step'] as int;

  @override
  Widget build(BuildContext context) {
    final o = widget.items.first;
    final total = widget.items.fold<double>(
      0,
      (sum, i) => sum + (i['paid'] as num),
    );
    final date = '${o['date']}'.substring(0, 10);
    return Scaffold(
      appBar: AppBar(title: const Text('Track Order')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final i in widget.items)
            ListTile(
              leading: SizedBox(
                width: 56,
                child: Photo('${i['image']}', fit: BoxFit.contain),
              ),
              title: Text('${i['name']}'),
              subtitle: Text(
                'Product #${i['id']}   Size: ${i['size'] ?? '-'}   Qty: ${i['qty']}   \$${i['paid']}',
              ),
            ),
          Text('Order #${o['order_no']}', style: heading),
          Text('Total: \$${total.toStringAsFixed(2)}   $date', style: heading),
          if (o['address'] != null)
            Text('${o['customer']} - ${o['phone']}\n${o['address']}'),
          const Divider(height: 32),
          if (current < 1)
            Text(
              current == 0 ? 'Order rejected' : 'Order cancelled',
              style: heading.copyWith(color: Colors.red),
            ),
          for (var i = 0; i < steps.length; i++)
            ListTile(
              leading: Icon(
                i < current ? Icons.check_circle : Icons.circle_outlined,
                color: i < current ? green : Colors.grey,
              ),
              title: Text(
                steps[i].$1,
                style: TextStyle(color: i < current ? green : null),
              ),
              subtitle: Text(steps[i].$2),
            ),
          if (Session.can('orders') && current >= 1 && current < steps.length)
            BlackButton('Next step', () async {
              final next = current + 1;
              final ok = await guard(
                context,
                () => Db.setStep(o['order_no'] as int, next),
              );
              if (ok && mounted) setState(() => current = next);
            }),
        ],
      ),
    );
  }
}
