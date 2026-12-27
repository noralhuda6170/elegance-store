import 'package:flutter/material.dart';
import '../data/db.dart';
import '../widgets/widgets.dart';
import 'orders.dart';
import 'shop/add_product.dart';
import 'shop/main_screen.dart';

// ===== admin_main.dart =====
class AdminMain extends StatefulWidget {
  const AdminMain({super.key});

  @override
  State<AdminMain> createState() => _AdminMainState();
}

class _AdminMainState extends State<AdminMain> {
  String tab = 'Dashboard';

  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> signOut() async {
    await Db.saveSetting('user', '');
    Session.start(null);
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (_) => false,
    );
  }

  Widget stat(IconData icon, Object value, String label) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            Icon(icon, color: rose),
            Text('$value', style: heading.copyWith(fontSize: 22)),
            Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      ),
    ),
  );

  Widget dashboard() => FutureBuilder<List<List<Item>>>(
    future: Future.wait([Db.products(), Db.orders(), AdminDb.counts()]),
    builder: (_, s) {
      if (s.hasError) return const Center(child: Text('Could not load'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final [products, rows, counts] = s.data!;
      final orders = groupOrders(rows);
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              stat(Icons.inventory_2_outlined, products.length, 'Products'),
              stat(Icons.receipt_long, orders.length, 'Orders'),
              stat(Icons.people_outline, counts.first['total'] ?? 0, 'Users'),
            ],
          ),
          const SizedBox(height: 10),
          if (Session.can('products'))
            BlackButton('Add Product', () async {
              if (await productDialog(context)) refresh();
            }),
          if (Session.can('orders')) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => setState(() => tab = 'Orders'),
              child: const Text('Manage Orders'),
            ),
            const SizedBox(height: 14),
            const Text('Latest orders', style: heading),
            if (orders.isEmpty) const Text('No orders yet'),
            for (final o in orders.take(3)) orderCard(context, o, refresh),
          ],
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final tabs = [
      ('Dashboard', Icons.dashboard_outlined),
      if (Session.can('orders')) ('Orders', Icons.receipt_long),
      if (Session.can('products')) ('Products', Icons.inventory_2_outlined),
    ];
    return Scaffold(
      appBar: tab == 'Dashboard'
          ? AppBar(
              title: const Text('Dashboard'),
              actions: [
                IconButton(tooltip: 'Log out', icon: const Icon(Icons.logout), onPressed: signOut),
              ],
            )
          : null,
      body: switch (tab) {
        'Orders' => const AdminOrdersScreen(),
        'Products' => const ProductsScreen(),
        _ => dashboard(),
      },
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBar(
              selectedIndex: tabs.indexWhere((t) => t.$1 == tab),
              onDestinationSelected: (i) => setState(() => tab = tabs[i].$1),
              destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.$2), label: t.$1)],
            ),
    );
  }
}

// ===== admin_orders_screen.dart =====
const orderStatus = {
  1: ('New', Colors.orange),
  2: ('Confirmed', Colors.blue),
  3: ('Processing', Colors.indigo),
  4: ('Shipped', Colors.purple),
  5: ('Delivered', Colors.green),
  -1: ('Cancelled', Colors.grey),
  0: ('Rejected', Colors.red),
};

Widget statusChip(int step) {
  final (label, color) = orderStatus[step] ?? orderStatus[1]!;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: color.withAlpha(30),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
    ),
  );
}

double orderTotal(List<Item> items) =>
    items.fold<double>(0, (s, i) => s + (i['paid'] as num));

Widget orderCard(
  BuildContext context,
  List<Item> items,
  VoidCallback onReturn,
) {
  final o = items.first;
  return Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrderDetailsScreen(items)),
        );
        onReturn();
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Order #${o['order_no']}', style: heading.copyWith(fontSize: 16)),
                statusChip(o['step'] as int),
              ],
            ),
            Text('${o['customer'] ?? '-'}  •  ${'${o['date']}'.substring(0, 10)}'),
            Text(
              items.map((i) => '${i['name']} ×${i['qty']}').join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Text(
              '\$${orderTotal(items).toStringAsFixed(2)}',
              style: const TextStyle(color: rose, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    ),
  );
}

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  int? filter; // null = all orders
  String search = '';
  DateTimeRange? dates; // null = any date

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Orders')),
    body: Load(Db.orders(), (rows) {
      final q = search.trim().toLowerCase();
      final shown = groupOrders(rows).where((items) {
        final o = items.first;
        final day = DateUtils.dateOnly(DateTime.parse('${o['date']}'));
        return (filter == null || o['step'] == filter) &&
            (dates == null ||
                (!day.isBefore(dates!.start) && !day.isAfter(dates!.end))) &&
            '#${o['order_no']} ${o['customer']} ${o['phone']}'
                .toLowerCase()
                .contains(q);
      }).toList();
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextFormField(
            initialValue: search,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Order number, name or phone',
            ),
            onChanged: (v) => setState(() => search = v),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                for (final (step, label) in <(int?, String)>[
                  (null, 'All'),
                  for (final e in orderStatus.entries) (e.key, e.value.$1),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: filter == step,
                      onSelected: (_) => setState(() => filter = step),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    dates == null
                        ? 'Filter by date'
                        : '${'${dates!.start}'.substring(0, 10)}  to  ${'${dates!.end}'.substring(0, 10)}',
                  ),
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      initialDateRange: dates,
                    );
                    if (picked != null && mounted) {
                      setState(() => dates = picked);
                    }
                  },
                ),
              ),
              if (dates != null)
                IconButton(
                  tooltip: 'Clear date',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => dates = null),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (shown.isEmpty) const Text('No orders here'),
          for (final items in shown)
            orderCard(context, items, () {
              if (mounted) setState(() {});
            }),
        ],
      );
    }),
  );
}

// ===== order_details_screen.dart =====
class OrderDetailsScreen extends StatefulWidget {
  final List<Item> items;
  const OrderDetailsScreen(this.items, {super.key});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late int step = widget.items.first['step'] as int;

  Future<void> change(int next) async {
    if (next < 1) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(next == 0 ? 'Reject this order?' : 'Cancel this order?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('No')),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Yes'),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
    }
    final no = widget.items.first['order_no'] as int;
    if (await guard(context, () => Db.setStep(no, next)) && mounted) {
      setState(() => step = next);
    }
  }

  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: heading.copyWith(fontSize: 16)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );

  Widget info(IconData icon, Object? text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 18, color: rose),
        const SizedBox(width: 10),
        Expanded(child: Text('${text ?? '-'}')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final o = widget.items.first;
    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${o['order_no']}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: statusChip(step)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          section('Customer', [
            info(Icons.person_outline, o['customer']),
            info(Icons.phone_outlined, o['phone']),
            info(Icons.location_on_outlined, o['address']),
            info(Icons.payments_outlined, o['payment'] ?? 'Cash on delivery'),
          ]),
          section('Items', [
            for (final i in widget.items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SizedBox(
                  width: 48,
                  child: Photo('${i['image']}', fit: BoxFit.contain),
                ),
                title: Text('${i['name']} ×${i['qty']}'),
                subtitle: Text(
                  'Size: ${i['size'] ?? '-'}  •  '
                  'Unit price: \$${((i['paid'] as num) / (i['qty'] as int)).toStringAsFixed(2)}',
                ),
                trailing: Text('\$${i['paid']}'),
              ),
            const Divider(),
            Text(
              'Total: \$${orderTotal(widget.items).toStringAsFixed(2)}',
              style: heading.copyWith(color: rose),
            ),
          ]),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (step >= 1 && step < 5)
                BlackButton(
                  step == 1 ? 'Confirm order' : 'Mark ${orderStatus[step + 1]!.$1}',
                  () => change(step + 1),
                ),
              if (step >= 1 && step <= 4)
                TextButton(
                  onPressed: () => change(step == 1 ? 0 : -1),
                  child: Text(
                    step == 1 ? 'Reject order' : 'Cancel order',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===== products_screen.dart =====
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  Future<void> run(Future<void> Function() action) async {
    await guard(context, action);
    if (mounted) setState(() {});
  }

  Widget products() => Load(Db.products(), (list) => ListView(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 80),
    children: [
      for (final p in list)
        Card(
          child: ListTile(
            leading: SizedBox(width: 44, child: Photo('${p['image']}', fit: BoxFit.contain)),
            title: Text('${p['name']}'),
            subtitle: Text('#${p['id']} • \$${p['price']} • -${p['discount'] ?? 0}%'),
            onTap: () async {
              if (await productDialog(context, p) && mounted) setState(() {});
            },
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    if (await productDialog(context, p) && mounted) {
                      setState(() {});
                    }
                  },
                ),
                IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () async {
                final sure = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text('Delete ${p['name']}?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                      TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
                    ],
                  ),
                );
                if (sure == true && mounted) await run(() => Db.deleteProduct(p['id'] as int));
              },
            ),
              ],
            ),
          ),
        ),
    ],
  ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Products')),
    floatingActionButton: FloatingActionButton(
      onPressed: () async {
        if (await productDialog(context) && mounted) setState(() {});
      },
      child: const Icon(Icons.add),
    ),
    body: products(),
  );
}
