import 'package:flutter/material.dart';

void main() => runApp(const MmaxApp());

const teal = Color(0xFF11796F);
const pale = Color(0xFFDDF2EF);
const page = Color(0xFFF3F5F6);
const ink = Color(0xFF263331);

class MmaxApp extends StatelessWidget {
  const MmaxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'نظام المبيعات MMAX',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: page,
        colorScheme: ColorScheme.fromSeed(seedColor: teal, surface: page),
        fontFamily: 'Roboto',
      ),
      home: const MmaxHome(),
    );
  }
}

class Product {
  Product(this.name, this.price, this.stock);
  final String name;
  final double price;
  int stock;
}

class Customer {
  Customer(this.name, {this.phone = ''});
  final String name;
  final String phone;
}

class MmaxHome extends StatefulWidget {
  const MmaxHome({super.key});

  @override
  State<MmaxHome> createState() => _MmaxHomeState();
}

class _MmaxHomeState extends State<MmaxHome> {
  int tab = 0;
  final products = <Product>[];
  final customers = <Customer>[Customer('زبون نقدي عام')];
  final cart = <Product, int>{};
  Customer? selectedCustomer;
  String productQuery = '';
  String customerQuery = '';
  String priceType = 'مفرد';
  final discountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    selectedCustomer = customers.first;
  }

  @override
  void dispose() {
    discountController.dispose();
    super.dispose();
  }

  double get subtotal => cart.entries.fold(0, (s, e) => s + e.key.price * e.value);
  double get discount => double.tryParse(discountController.text) ?? 0;
  double get total => (subtotal - discount).clamp(0, double.infinity).toDouble();

  void notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> addProduct() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final stock = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة مادة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'اسم المادة')),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
          TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty && (double.tryParse(price.text) ?? 0) >= 0) {
      setState(() => products.add(Product(name.text.trim(), double.parse(price.text), int.tryParse(stock.text) ?? 0)));
    }
    name.dispose(); price.dispose(); stock.dispose();
  }

  Future<void> addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة زبون'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'اسم الزبون')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      setState(() {
        final c = Customer(name.text.trim(), phone: phone.text.trim());
        customers.add(c);
        selectedCustomer = c;
      });
    }
    name.dispose(); phone.dispose();
  }

  void addToCart(Product p) {
    if (p.stock <= (cart[p] ?? 0)) {
      notify('الكمية المتوفرة غير كافية');
      return;
    }
    setState(() => cart[p] = (cart[p] ?? 0) + 1);
  }

  void pay(bool credit) {
    if (cart.isEmpty) {
      notify('السلة فارغة');
      return;
    }
    if (credit && selectedCustomer == customers.first) {
      notify('اختر زبوناً لإثبات البيع الآجل');
      return;
    }
    setState(() {
      for (final e in cart.entries) {
        e.key.stock -= e.value;
      }
      cart.clear();
      discountController.clear();
    });
    notify(credit ? 'تم تسجيل البيع الآجل تجريبياً' : 'تم تسجيل الدفع النقدي تجريبياً');
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          toolbarHeight: 76,
          title: const Text('نظام المبيعات', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600)),
          actions: [
            IconButton(tooltip: 'التقويم', onPressed: () => notify('التقويم قيد التطوير'), icon: const Icon(Icons.calendar_month)),
            IconButton(tooltip: 'الإعدادات', onPressed: () => notify('الإعدادات قيد التطوير'), icon: const Icon(Icons.settings)),
            IconButton(tooltip: 'التقارير', onPressed: () => notify('التقارير قيد التطوير'), icon: const Icon(Icons.bar_chart)),
            IconButton(tooltip: 'النسخ الاحتياطي', onPressed: () => notify('النسخ الاحتياطي قيد التطوير'), icon: const Icon(Icons.cloud_upload)),
            IconButton(tooltip: 'السجل', onPressed: () => notify('سجل العمليات قيد التطوير'), icon: const Icon(Icons.history)),
          ],
        ),
        body: IndexedStack(index: tab, children: [
          buildCashier(),
          buildInventory(),
          buildAccounts(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          backgroundColor: const Color(0xFFE8F0EE),
          indicatorColor: pale,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'الكاشير'),
            NavigationDestination(icon: Icon(Icons.inventory_2), label: 'المخازن'),
            NavigationDestination(icon: Icon(Icons.analytics), label: 'الحسابات'),
          ],
        ),
      ),
    );
  }

  Widget buildCashier() {
    final visible = products.where((p) => p.name.toLowerCase().contains(productQuery.toLowerCase()) && p.stock > 0).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56), foregroundColor: ink, side: const BorderSide(color: Colors.black54)),
              onPressed: () => notify('ماسح الباركود قيد الربط'),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('امسح الباركود...', overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<Customer>(
              value: selectedCustomer,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'الزبون', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
              items: customers.map((c) => DropdownMenuItem(value: c, child: Text(c.name, overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (c) => setState(() => selectedCustomer = c),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(74, 56), backgroundColor: pale, foregroundColor: ink),
            onPressed: () => setState(() => priceType = priceType == 'مفرد' ? 'جملة' : 'مفرد'),
            child: Text('السعر: $priceType'),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: TextField(
          onChanged: (v) => setState(() => productQuery = v),
          decoration: InputDecoration(
            hintText: 'ابحث باسم المادة أو الباركود...',
            prefixIcon: const Icon(Icons.search),
            filled: true, fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
      ),
      Expanded(
        child: visible.isEmpty
            ? Center(child: Text(products.isEmpty ? 'لا توجد مواد في المخزن. أضف مواد من تبويب "المخازن" أولاً.' : 'لا توجد مواد مطابقة.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)))
            : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: visible.length,
                itemBuilder: (context, i) {
                  final p = visible[i];
                  return Card(child: ListTile(
                    title: Text(p.name),
                    subtitle: Text('المتوفر: ${p.stock}'),
                    leading: const Icon(Icons.inventory_2_outlined),
                    trailing: Text('${p.price.toStringAsFixed(0)} د.ع', style: const TextStyle(color: teal, fontWeight: FontWeight.bold)),
                    onTap: () => addToCart(p),
                  ));
                },
              ),
      ),
      Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(color: const Color(0xFFEEF4F2), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.black12), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 2))]),
        child: Column(children: [
          Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: const BoxDecoration(color: pale, borderRadius: BorderRadius.vertical(top: Radius.circular(20))), child: const Text('الفاتورة الحالية', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20))),
          if (cart.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('السلة فارغة'))
          else ...cart.entries.map((e) => ListTile(
            dense: true,
            title: Text(e.key.name),
            subtitle: Text('${e.value} × ${e.key.price.toStringAsFixed(0)} د.ع'),
            trailing: IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => setState(() { if (e.value <= 1) { cart.remove(e.key); } else { cart[e.key] = e.value - 1; } })),
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: TextField(
              controller: discountController,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'خصم مباشر (د.ع)', prefixIcon: Icon(Icons.sell_outlined), border: OutlineInputBorder()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('الصافي:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 21)),
              Text('${total.toStringAsFixed(0)} د.ع', style: const TextStyle(color: Color(0xFF009688), fontWeight: FontWeight.bold, fontSize: 22)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => pay(true), icon: const Icon(Icons.fact_check_outlined), label: const Text('آجل / أقساط'), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton.icon(onPressed: () => pay(false), icon: const Icon(Icons.payments), label: const Text('دفع نقدي'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF009688), minimumSize: const Size(0, 52)))),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget buildInventory() {
    final visible = products.where((p) => p.name.toLowerCase().contains(productQuery.toLowerCase())).toList();
    return Stack(children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            onChanged: (v) => setState(() => productQuery = v),
            decoration: InputDecoration(hintText: 'ابحث باسم المادة أو الباركود...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18))),
          ),
        ),
        Expanded(child: visible.isEmpty
          ? const Center(child: Text('لا توجد مواد مطابقة. اضغط على "إضافة مادة" للبدء.', style: TextStyle(fontSize: 17), textAlign: TextAlign.center))
          : ListView.builder(padding: const EdgeInsets.all(12), itemCount: visible.length, itemBuilder: (context, i) {
              final p = visible[i];
              return Card(child: ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(p.name),
                subtitle: Text('الكمية: ${p.stock}'),
                trailing: Text('${p.price.toStringAsFixed(0)} د.ع', style: const TextStyle(color: teal, fontWeight: FontWeight.bold)),
                onLongPress: () => setState(() => products.remove(p)),
              ));
            })),
      ]),
      Positioned(right: 18, bottom: 22, child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: teal, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18), elevation: 5),
        onPressed: addProduct, icon: const Icon(Icons.add_box), label: const Text('إضافة مادة', style: TextStyle(fontSize: 18)),
      )),
    ]);
  }

  Widget buildAccounts() {
    final visible = customers.where((c) => c.name.toLowerCase().contains(customerQuery.toLowerCase())).toList();
    return Stack(children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
          child: Row(children: [
            Expanded(child: TextField(onChanged: (v) => setState(() => customerQuery = v), decoration: InputDecoration(hintText: 'ابحث باسم الزبون...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18))))),
            const SizedBox(width: 8),
            OutlinedButton.icon(onPressed: () => notify('لا يوجد متأخرون مسجلون حالياً'), icon: const Icon(Icons.warning_amber, color: Colors.orange), label: const Text('متأخرون (0)')),
          ]),
        ),
        Expanded(child: visible.length <= 1
          ? const Center(child: Text('لا يوجد زبائن مطابقون. اضغط على "إضافة زبون" للبدء.', textAlign: TextAlign.center, style: TextStyle(fontSize: 17)))
          : ListView.builder(itemCount: visible.length, itemBuilder: (context, i) {
              final c = visible[i];
              if (c == customers.first) return const SizedBox.shrink();
              return Card(child: ListTile(leading: const Icon(Icons.person_outline), title: Text(c.name), subtitle: Text(c.phone), onTap: () { setState(() { selectedCustomer = c; tab = 0; }); }));
            })),
      ]),
      Positioned(right: 18, bottom: 22, child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: teal, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18), elevation: 5),
        onPressed: addCustomer, icon: const Icon(Icons.person_add_alt_1), label: const Text('إضافة زبون', style: TextStyle(fontSize: 18)),
      )),
    ]);
  }
}
