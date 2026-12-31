import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sqflite/sqflite.dart';
import 'dart:io';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'data/app_database.dart';
void main() => runApp(const MmaxApp());

const teal = Color(0xFF11796F);
const pale = Color(0xFFDDF2EF);
const page = Color(0xFFF3F5F6);
const ink = Color(0xFF263331);
final ValueNotifier<Color> mmaxSeedColor = ValueNotifier<Color>(teal);
final ValueNotifier<double> mmaxFontScale = ValueNotifier<double>(1.0);
const List<Color> mmaxPalette = [Color(0xFF11796F), Color(0xFF1565C0), Color(0xFF6A1B9A), Color(0xFFAD5A00), Color(0xFF37474F)];

class Product {
  Product({required this.id, required this.name, required this.price, required this.stock, this.barcode, this.wholesalePrice = 0, this.specialPrice = 0, this.expiryDate, this.costPrice = 0});
  final int id;
  final String name;
  final double price;
  final String? barcode;
  final double wholesalePrice;
  final double specialPrice;
  final String? expiryDate;
  final double costPrice;
  int stock;
}

class Customer {
  Customer({required this.id, required this.name, this.phone = '', this.priceCategory = 'مفرد', this.creditLimit = 0});
  final int id;
  final String name;
  final String phone;
  final String priceCategory;
  final double creditLimit;
}

class MmaxApp extends StatefulWidget {
  const MmaxApp({super.key});
  @override
  State<MmaxApp> createState() => _MmaxAppState();
}

class _MmaxAppState extends State<MmaxApp> {
  @override
  void initState() {
    super.initState();
    _loadAppearance();
  }

  Future<void> _loadAppearance() async {
    try {
      final colorValue = await AppDatabase.instance.setting('appearance_color');
      final scaleValue = await AppDatabase.instance.setting('appearance_font_scale');
      if (colorValue != null) {
        final parsed = int.tryParse(colorValue);
        if (parsed != null) mmaxSeedColor.value = Color(parsed);
      }
      final scale = double.tryParse(scaleValue ?? '');
      if (scale != null) mmaxFontScale.value = scale.clamp(0.85, 1.30);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
    valueListenable: mmaxSeedColor,
    builder: (context, seed, _) => ValueListenableBuilder<double>(
      valueListenable: mmaxFontScale,
      builder: (context, scale, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'نظام المبيعات MMAX',
        theme: ThemeData(
          useMaterial3: true,
          primaryColor: seed,
          scaffoldBackgroundColor: page,
          colorScheme: ColorScheme.fromSeed(seedColor: seed, surface: page),
          appBarTheme: AppBarTheme(backgroundColor: seed, foregroundColor: Colors.white, iconTheme: const IconThemeData(color: Colors.white)),
          iconTheme: IconThemeData(color: seed),
          floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: seed, foregroundColor: Colors.white),
          filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: seed, foregroundColor: Colors.white)),
          elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: seed, foregroundColor: Colors.white)),
          progressIndicatorTheme: ProgressIndicatorThemeData(color: seed),
          fontFamily: 'Roboto',
          textTheme: ThemeData.light().textTheme.apply(fontSizeFactor: scale),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const MmaxHome(),
      ),
    ),
  );
}

class MmaxHome extends StatefulWidget {
  const MmaxHome({super.key});
  @override
  State<MmaxHome> createState() => _MmaxHomeState();
}

class _MmaxHomeState extends State<MmaxHome> {
  int tab = 0;
  final products = <Product>[];
  final customers = <Customer>[];
  final debts = <int, double>{};
  final cart = <Product, int>{};
  Customer? selectedCustomer;
  String productQuery = '';
  String customerQuery = '';
  String priceType = 'مفرد';
  String storeName = 'MMAX';
  bool loading = true;
  bool saving = false;
  final discountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    discountController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final db = AppDatabase.instance;
      final productRows = await db.getProducts();
      final savedStoreName = await db.setting('store_name');
      final customerRows = await db.getCustomers();
      final loadedCustomers = customerRows.map((r) => Customer(id: r['id'] as int, name: r['name'] as String, phone: (r['phone'] as String?) ?? '', priceCategory: (r['price_category'] as String?) ?? 'مفرد', creditLimit: (r['credit_limit'] as num?)?.toDouble() ?? 0)).toList();
      final loadedDebts = <int, double>{};
      for (final customer in loadedCustomers) { loadedDebts[customer.id] = await db.customerDebt(customer.id); }
      if (!mounted) return;
      setState(() {
        products
          ..clear()
          ..addAll(productRows.map((r) => Product(
            id: r['id'] as int,
            name: r['name'] as String,
            price: (r['price'] as num).toDouble(),
            stock: r['stock'] as int,
            barcode: r['barcode'] as String?,
            wholesalePrice: (r['wholesale_price'] as num?)?.toDouble() ?? 0,
            specialPrice: (r['special_price'] as num?)?.toDouble() ?? 0,
            expiryDate: r['expiry_date'] as String?,
            costPrice: (r['cost_price'] as num?)?.toDouble() ?? 0,
          )));
        customers
          ..clear()
          ..addAll(loadedCustomers);
        debts
          ..clear()
          ..addAll(loadedDebts);
        selectedCustomer = customers.isEmpty ? null : customers.first;
        storeName = (savedStoreName == null || savedStoreName.isEmpty) ? 'MMAX' : savedStoreName;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      _notify('تعذر فتح قاعدة البيانات: $e');
    }
  }

  double unitPrice(Product p) => priceType == 'جملة' && p.wholesalePrice > 0 ? p.wholesalePrice : priceType == 'خاص' && p.specialPrice > 0 ? p.specialPrice : p.price;
  double get subtotal => cart.entries.fold(0, (s, e) => s + unitPrice(e.key) * e.value);
  double get discount => double.tryParse(discountController.text) ?? 0;
  double get total => (subtotal - discount).clamp(0, double.infinity).toDouble();

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }


  Future<void> showMonthlyCloseDialog() async {
    const sections = ['الكاشير', 'المخازن', 'الحسابات'];
    var section = sections[tab];
    final now = DateTime.now();
    final year = now.year;
    final month = now.month;
    var preview = await AppDatabase.instance.monthlyClosurePreview(section, year, month);
    if (!mounted) return;
    String fmt(Object? value) => value is num ? value.toStringAsFixed(0) : '$value';
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('الإقفال الشهري'),
      content: SizedBox(width: double.maxFinite, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('اختر القسم. لن تُحذف أي بيانات أصلية.'),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(value: section, decoration: const InputDecoration(labelText: 'القسم'), items: sections.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), onChanged: (v) async { if (v == null) return; final p = await AppDatabase.instance.monthlyClosurePreview(v, year, month); refresh(() { section = v; preview = p; }); }),
        const SizedBox(height: 10),
        Text('الفترة: $month/$year', style: const TextStyle(fontWeight: FontWeight.bold)),
        ...preview.entries.map((e) => Text('${e.key}: ${fmt(e.value)}')),
        const SizedBox(height: 8),
        const Text('سيُحفظ ملخص الشهر في الأرشيف. الفواتير والديون والتسديدات والأقساط والمخزون لن تتغير.', style: TextStyle(color: teal)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد الإقفال'))],
    )));
    if (confirmed != true) return;
    try {
      final saved = await AppDatabase.instance.saveMonthlyClosure(section, year, month);
      _notify(saved ? 'تم حفظ إقفال $section لشهر $month/$year' : 'هذا القسم مقفل مسبقاً لهذا الشهر');
    } catch (e) { _notify('تعذر الإقفال: $e'); }
  }

  Future<void> showMonthlyArchive() async {
    final rows = await AppDatabase.instance.monthlyClosures();
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('أرشيف الإقفالات الشهرية'),
      content: SizedBox(width: double.maxFinite, child: rows.isEmpty ? const Text('لا توجد إقفالات محفوظة بعد.') : ListView(shrinkWrap: true, children: rows.map((r) => ListTile(
        dense: true,
        leading: const Icon(Icons.archive_outlined, color: teal),
        title: Text('${r['section']} - ${r['month']}/${r['year']}'),
        subtitle: Text('تاريخ الحفظ: ${(r['created_at'] as String).replaceFirst('T', ' ').split('.').first}'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () {
          Map<String, dynamic> summary = {};
          try { summary = Map<String, dynamic>.from(jsonDecode(r['summary'] as String) as Map); } catch (_) {}
          showDialog<void>(context: ctx, builder: (detailContext) => AlertDialog(
            title: Text('ملخص ${r['section']} - ${r['month']}/${r['year']}'),
            content: SizedBox(width: double.maxFinite, child: summary.isEmpty ? const Text('لا تتوفر تفاصيل لهذا الإقفال.') : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: summary.entries.map((e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(e.key.replaceAll('_', ' '))), Text(e.value is num ? (e.value as num).toStringAsFixed(0) : '${e.value}', style: const TextStyle(fontWeight: FontWeight.bold))]),
            )).toList())),
            actions: [TextButton(onPressed: () => Navigator.pop(detailContext), child: const Text('إغلاق'))],
          ));
        },
      )).toList())),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
    ));
  }
  Future<void> showReports() async {
    DateTime? start;
    DateTime? end;
    String period='الكل';
    var summary=await AppDatabase.instance.salesSummaryPeriod();
    var invoices=await AppDatabase.instance.recentInvoices();
    if(!mounted)return;
    String money(double v)=>'${v.toStringAsFixed(0)} د.ع';
    await showDialog<void>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,refresh)=>AlertDialog(
      title:const Text('التقارير المالية والأرباح'),
      content:SizedBox(width:double.maxFinite,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
        Wrap(spacing:6,runSpacing:6,children:[
          for(final option in ['الكل','اليوم','هذا الشهر','اختر فترة'])
            ChoiceChip(label:Text(option),selected:period==option,onSelected:(v)async{
              if(!v)return;
              DateTime? a;DateTime? b;
              if(option=='اليوم'){final n=DateTime.now();a=DateTime(n.year,n.month,n.day);b=a.add(const Duration(days:1));}
              if(option=='هذا الشهر'){final n=DateTime.now();a=DateTime(n.year,n.month,1);b=DateTime(n.year,n.month+1,1);}
              if(option=='اختر فترة'){
                final today=DateTime.now();
                final picked=await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  initialDateRange: DateTimeRange(
                    start: DateTime(today.year,today.month,today.day).subtract(const Duration(days:6)),
                    end: DateTime(today.year,today.month,today.day),
                  ),
                  helpText: 'حدد فترة التقرير',
                  saveText: 'تطبيق',
                  cancelText: 'إلغاء',
                );
                if(picked==null || !dialogContext.mounted)return;
                a=DateTime(picked.start.year,picked.start.month,picked.start.day);
                b=DateTime(picked.end.year,picked.end.month,picked.end.day).add(const Duration(days:1));
              }
              try {
                final result=await AppDatabase.instance.salesSummaryPeriod(start:a,end:b);
                if(!dialogContext.mounted)return;
                refresh(() { period=option; start=a; end=b; summary=result; });
              } catch(e) {
                if(dialogContext.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث التقرير: $e')));
                }
              }
            })
        ]),
        const SizedBox(height:8),
        Text('الفترة المعروضة: $period',style:const TextStyle(color:Colors.black54,fontWeight:FontWeight.w600)),
        _reportTile('إجمالي المبيعات',money(summary['sales']??0),Icons.point_of_sale),
        _reportTile('المبيعات النقدية',money(summary['cash']??0),Icons.payments,color:Colors.green),
        _reportTile('المبيعات الآجلة',money(summary['credit']??0),Icons.receipt_long,color:Colors.orange),
        _reportTile('كلفة البضاعة المسجلة',money(summary['cost']??0),Icons.inventory_2),
        _reportTile('الربح الإجمالي التقديري',money(summary['gross_profit']??0),Icons.trending_up,color:teal),
        _reportTile('عدد الفواتير',(summary['count']??0).toStringAsFixed(0),Icons.description),
        if((summary['missing_cost']??0)>0)
          Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text('تنبيه: توجد مواد مباعة بلا كلفة شراء مسجلة. الربح المعروض غير مكتمل وقد يكون أعلى من الحقيقي.',style:const TextStyle(color:Colors.deepOrange,fontWeight:FontWeight.w600))),
        const Divider(),
        const Text('مقارنة النقدي والآجل',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
        _reportBar('نقدي',summary['cash']??0,summary['sales']??0,Colors.green),
        _reportBar('آجل / أقساط',summary['credit']??0,summary['sales']??0,Colors.orange),
        const Divider(),
        const Text('آخر الفواتير',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
        if(invoices.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('لا توجد فواتير بعد')),
        ...invoices.map((invoice)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text('فاتورة #${invoice['id']} - ${invoice['customer_name']??'زبون نقدي عام'}'),subtitle:Text('${(invoice['created_at'] as String).replaceFirst('T',' ').split('.').first} • ${invoice['payment_type']=='credit'?'آجل':'نقدي'}'),trailing:Text(money((invoice['total'] as num).toDouble())))),
      ]))),
      actions:[
        IconButton(tooltip:'طباعة التقرير A4',onPressed:()=>printA4Report(summary,period),icon:const Icon(Icons.print)),
        TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('إغلاق')),
      ],
    )));
  }

  Widget _reportBar(String label,double value,double total,Color color){
    final fraction=total<=0?0.0:(value/total).clamp(0.0,1.0).toDouble();
    return Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(label),Text('${value.toStringAsFixed(0)} د.ع')]),
      const SizedBox(height:4),
      LinearProgressIndicator(value:fraction,color:color,minHeight:9,backgroundColor:Colors.black12),
    ]));
  }

  Widget _reportTile(String label, String value, IconData icon, {Color color = teal}) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: color),
    title: Text(label),
    trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: teal)),
  );

  Future<void> addProduct() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final stock = TextEditingController(text: '1');
    final barcode = TextEditingController();
    final wholesale = TextEditingController();
    final special = TextEditingController();
    final expiry = TextEditingController();
    final cost = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة مادة'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'اسم المادة')),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
          TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
          TextField(controller: barcode, keyboardType: TextInputType.text, decoration: InputDecoration(labelText: 'الباركود (اختياري)', suffixIcon: IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: () async { final value = await _readBarcode(); if (value != null) barcode.text = value; }))),
          TextField(controller: wholesale, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الجملة (اختياري)')),
          TextField(controller: special, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر الخاص (اختياري)')),
          TextField(controller: cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الشراء / الكلفة (لحساب الربح)')),
          TextField(controller: expiry, readOnly: true, decoration: InputDecoration(labelText: 'تاريخ الصلاحية (اختياري)', suffixIcon: IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async { final d = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: DateTime.now()); if (d != null) expiry.text = d.toIso8601String().split('T').first; }))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true) {
      final parsedPrice = double.tryParse(price.text);
      final parsedStock = int.tryParse(stock.text);
      final wholesaleValue = double.tryParse(wholesale.text.trim()) ?? 0;
      final specialValue = double.tryParse(special.text.trim()) ?? 0;
      final costValue = double.tryParse(cost.text.trim()) ?? 0;
      if (name.text.trim().isEmpty || parsedPrice == null || parsedPrice < 0 || parsedStock == null || parsedStock < 0 || wholesaleValue < 0 || specialValue < 0 || costValue < 0) {
        _notify('تحقق من الاسم والأسعار والكمية');
      } else {
        try {
          final id = await AppDatabase.instance.insertProduct(name: name.text.trim(), price: parsedPrice, stock: parsedStock, barcode: barcode.text, wholesalePrice: wholesaleValue, specialPrice: specialValue, expiryDate: expiry.text.trim().isEmpty ? null : expiry.text.trim(), costPrice: costValue);
          await AppDatabase.instance.logEvent('إضافة مادة', 'تمت إضافة المادة: ${name.text.trim()}');
          if (mounted) setState(() => products.add(Product(id: id, name: name.text.trim(), price: parsedPrice, stock: parsedStock, barcode: barcode.text.trim().isEmpty ? null : barcode.text.trim(), wholesalePrice: wholesaleValue, specialPrice: specialValue, expiryDate: expiry.text.trim().isEmpty ? null : expiry.text.trim(), costPrice: costValue)));
        } catch (e) {
          _notify('تعذر حفظ المادة: $e');
        }
      }
    }
    name.dispose(); price.dispose(); stock.dispose(); barcode.dispose(); wholesale.dispose(); special.dispose(); expiry.dispose(); cost.dispose();
  }


  Future<void> editProduct(Product product) async {
    final name = TextEditingController(text: product.name);
    final price = TextEditingController(text: product.price.toStringAsFixed(0));
    final stock = TextEditingController(text: product.stock.toString());
    final barcode = TextEditingController(text: product.barcode ?? '');
    final wholesale = TextEditingController(text: product.wholesalePrice.toStringAsFixed(0));
    final special = TextEditingController(text: product.specialPrice.toStringAsFixed(0));
    final expiry = TextEditingController(text: product.expiryDate ?? '');
    final cost = TextEditingController(text: product.costPrice.toStringAsFixed(0));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('تعديل المادة'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم المادة')),
        TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
        TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
        TextField(controller: barcode, decoration: InputDecoration(labelText: 'الباركود (اختياري)', suffixIcon: IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: () async { final value = await _readBarcode(); if (value != null) barcode.text = value; }))),
        TextField(controller: wholesale, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الجملة')),
        TextField(controller: special, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر الخاص')),
        TextField(controller: cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الشراء / الكلفة')),
        TextField(controller: expiry, readOnly: true, decoration: InputDecoration(labelText: 'تاريخ الصلاحية', suffixIcon: IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async { final d = await showDatePicker(context: ctx, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: DateTime.tryParse(expiry.text) ?? DateTime.now()); if (d != null) expiry.text = d.toIso8601String().split('T').first; }))),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ التعديل')),
      ],
    ));
    if (ok == true) {
      final p = double.tryParse(price.text.trim());
      final q = int.tryParse(stock.text.trim());
      final w = double.tryParse(wholesale.text.trim()) ?? 0;
      final s = double.tryParse(special.text.trim()) ?? 0;
      final costValue = double.tryParse(cost.text.trim()) ?? 0;
      if (name.text.trim().isEmpty || p == null || p < 0 || q == null || q < 0 || w < 0 || s < 0 || costValue < 0) {
        _notify('تحقق من الاسم والسعر والكمية');
      } else {
        try {
          await AppDatabase.instance.updateProduct(id: product.id, name: name.text.trim(), price: p, stock: q, barcode: barcode.text, wholesalePrice: w, specialPrice: s, expiryDate: expiry.text.trim().isEmpty ? null : expiry.text.trim(), costPrice: costValue);
          await AppDatabase.instance.logEvent('تعديل مادة', 'تم تعديل المادة: ${name.text.trim()}');
          if (mounted) setState(() { final index = products.indexOf(product); products[index] = Product(id: product.id, name: name.text.trim(), price: p, stock: q, barcode: barcode.text.trim().isEmpty ? null : barcode.text.trim(), wholesalePrice: w, specialPrice: s, expiryDate: expiry.text.trim().isEmpty ? null : expiry.text.trim(), costPrice: costValue); });
          _notify('تم تحديث المادة');
        } catch (e) { _notify('تعذر تعديل المادة: $e'); }
      }
    }
    name.dispose(); price.dispose(); stock.dispose(); barcode.dispose(); wholesale.dispose(); special.dispose(); expiry.dispose(); cost.dispose();
  }

  Future<void> deleteProduct(Product product) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('حذف المادة'),
      content: Text('هل تريد حذف "${product.name}"؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
      ],
    ));
    if (ok == true) {
      try {
        await AppDatabase.instance.deleteProduct(product.id);
        await AppDatabase.instance.logEvent('حذف مادة', 'تم حذف المادة: ${product.name}');
        if (mounted) setState(() { products.remove(product); cart.remove(product); });
        _notify('تم حذف المادة');
      } catch (e) { _notify('تعذر الحذف: $e'); }
    }
  }

  Future<void> showAuditLog() async {
    final events = await AppDatabase.instance.auditEvents();
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('سجل العمليات'),
      content: SizedBox(width: double.maxFinite, child: events.isEmpty
        ? const Text('لا توجد عمليات مسجلة بعد')
        : ListView.builder(shrinkWrap: true, itemCount: events.length, itemBuilder: (context, i) {
            final e = events[i];
            return ListTile(dense: true, leading: const Icon(Icons.history, color: teal),
              title: Text(e['action'] as String), subtitle: Text('${e['details']}\n${(e['created_at'] as String).replaceFirst('T', ' ').split('.').first}'));
          })),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
    ));
  }

  Future<void> backupDatabase() async {
    try {
      final dbPath = p.join(await getDatabasesPath(), 'mmax_local.db');
      await AppDatabase.instance.close();
      final source = File(dbPath);
      if (!await source.exists()) { _notify('لا توجد قاعدة بيانات لنسخها'); return; }
      final dir = await getTemporaryDirectory();
      final backup = await source.copy(p.join(dir.path, 'MMAX-backup-${DateTime.now().millisecondsSinceEpoch}.db'));
      await _loadData();
      await Share.shareXFiles([XFile(backup.path)], text: 'نسخة احتياطية من بيانات MMAX');
      await AppDatabase.instance.logEvent('نسخ احتياطي', 'تم تجهيز نسخة احتياطية من قاعدة البيانات');
    } catch (e) { _notify('تعذر إنشاء النسخة الاحتياطية: $e'); }
  }

  Future<void> restoreDatabase() async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('استعادة نسخة احتياطية'),
      content: const Text('سيتم استبدال بيانات التطبيق الحالية بالنسخة المختارة. خذ نسخة احتياطية أولاً. هل تريد المتابعة؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('متابعة'))],
    ));
    if (confirm != true) return;
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['db'], withData: true);
      if (picked == null || picked.files.single.bytes == null) return;
      final bytes = picked.files.single.bytes!;
      if (bytes.length < 16 || String.fromCharCodes(bytes.take(15)) != 'SQLite format 3') {
        _notify('الملف المحدد ليس نسخة SQLite صالحة'); return;
      }
      final dbPath = p.join(await getDatabasesPath(), 'mmax_local.db');
      await AppDatabase.instance.close();
      await File(dbPath).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      setState(() { loading = true; cart.clear(); discountController.clear(); });
      await _loadData();
      if (mounted) _notify('تمت استعادة النسخة الاحتياطية');
    } catch (e) { if (mounted) { setState(() => loading = false); _notify('فشلت الاستعادة: $e'); } }
  }

  Future<pw.Font> _arabicPdfFont() async {
    return await PdfGoogleFonts.amiriRegular();
  }

  Future<void> printA4Report(Map<String, double> summary, String period) async {
    try {
      final font = await _arabicPdfFont();
      final doc = pw.Document();
      String money(double value) => '${value.toStringAsFixed(0)} د.ع';
      final rows = <List<String>>[
        ['إجمالي المبيعات', money(summary['sales'] ?? 0)],
        ['المبيعات النقدية', money(summary['cash'] ?? 0)],
        ['المبيعات الآجلة', money(summary['credit'] ?? 0)],
        ['كلفة البضاعة المسجلة', money(summary['cost'] ?? 0)],
        ['الربح الإجمالي التقديري', money(summary['gross_profit'] ?? 0)],
        ['عدد الفواتير', (summary['count'] ?? 0).toStringAsFixed(0)],
      ];
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Text(storeName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('التقرير المالي والأرباح', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.Text('الفترة: $period', textAlign: pw.TextAlign.center),
          pw.SizedBox(height: 22),
          pw.Table.fromTextArray(headers: ['البيان', 'القيمة'], data: rows, headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold), cellStyle: const pw.TextStyle(fontSize: 11), border: pw.TableBorder.all(color: PdfColors.grey400)),
          if ((summary['missing_cost'] ?? 0) > 0) ...[
            pw.SizedBox(height: 14),
            pw.Text('تنبيه: توجد مواد مباعة بلا كلفة شراء مسجلة؛ الربح المعروض غير مكتمل.', style: const pw.TextStyle(color: PdfColors.deepOrange)),
          ],
          pw.Spacer(),
          pw.Text('تاريخ الطباعة: ${DateTime.now().toString().split('.').first}', textAlign: pw.TextAlign.left, style: const pw.TextStyle(fontSize: 9)),
        ]),
      ));
      await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'MMAX-financial-report.pdf');
    } catch (e) {
      _notify('تعذرت الطباعة: $e');
    }
  }

  Future<void> printA4Inventory() async {
    try {
      final font = await _arabicPdfFont();
      final doc = pw.Document();
      final rows = products.map((item) => [
        item.name,
        item.stock.toString(),
        '${item.price.toStringAsFixed(0)} د.ع',
        '${item.costPrice.toStringAsFixed(0)} د.ع',
        item.expiryDate ?? '-',
      ]).toList();
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (_) => [
          pw.Text(storeName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('قائمة المخزون', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 16),
          pw.Table.fromTextArray(headers: ['المادة', 'الكمية', 'سعر البيع', 'الكلفة', 'الصلاحية'], data: rows, headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold), cellStyle: const pw.TextStyle(fontSize: 9), border: pw.TableBorder.all(color: PdfColors.grey400)),
        ],
      ));
      await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'MMAX-inventory.pdf');
    } catch (e) {
      _notify('تعذرت طباعة المخزون: $e');
    }
  }

  Future<void> printA4CustomerLedger(Customer customer, double balance, Map<String, double> totals, List<Map<String, Object?>> invoices, List<Map<String, Object?>> payments, List<Map<String, Object?>> installments) async {
    try {
      final font = await _arabicPdfFont();
      final doc = pw.Document();
      final rows = <List<String>>[];
      for (final invoice in invoices) {
        rows.add(['فاتورة #${invoice['id']}', invoice['created_at'].toString().split('T').first, '${(invoice['total'] as num).toStringAsFixed(0)} د.ع', 'آجل']);
      }
      for (final payment in payments) {
        rows.add(['تسديد', payment['created_at'].toString().split('T').first, '${(payment['amount'] as num).toStringAsFixed(0)} د.ع', payment['note']?.toString() ?? '']);
      }
      for (final installment in installments) {
        rows.add(['قسط #${installment['installment_no']}', installment['due_date'].toString(), '${(installment['amount'] as num).toStringAsFixed(0)} د.ع', 'مدفوع: ${(installment['paid_amount'] as num).toStringAsFixed(0)}']);
      }
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (_) => [
          pw.Text(storeName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('كشف حساب الزبون: ${customer.name}', style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold)),
          pw.Text('الهاتف: ${customer.phone.isEmpty ? '-' : customer.phone}'),
          pw.Text('الدين الحالي: ${balance.toStringAsFixed(0)} د.ع'),
          pw.Text('إجمالي الديون: ${(totals['debt'] ?? 0).toStringAsFixed(0)} د.ع'),
          pw.Text('إجمالي المسدد: ${(totals['paid'] ?? 0).toStringAsFixed(0)} د.ع'),
          pw.SizedBox(height: 14),
          pw.Table.fromTextArray(headers: ['النوع', 'التاريخ', 'المبلغ', 'التفاصيل'], data: rows, headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold), cellStyle: const pw.TextStyle(fontSize: 9), border: pw.TableBorder.all(color: PdfColors.grey400)),
        ],
      ));
      await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'MMAX-customer-ledger.pdf');
    } catch (e) {
      _notify('تعذرت طباعة كشف الحساب: $e');
    }
  }

  Future<void> showAppearanceSettings() async {
    var selectedColor = mmaxSeedColor.value;
    var scale = mmaxFontScale.value;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('تخصيص واجهة البرنامج'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('لون الواجهة'),
        const SizedBox(height: 8),
        Wrap(spacing: 10, children: mmaxPalette.map((color) => InkWell(
          onTap: () => refresh(() => selectedColor = color),
          child: Container(width: 38, height: 38, decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: selectedColor == color ? Colors.black : Colors.transparent, width: 3))),
        )).toList()),
        const SizedBox(height: 18),
        Text('حجم الخط: ${(scale * 100).round()}%'),
        Slider(min: 0.85, max: 1.30, divisions: 9, value: scale, onChanged: (v) => refresh(() => scale = v)),
        const Text('سيتم حفظ المظهر على هذا الجهاز.'),
      ]),
      actions: [
        TextButton(onPressed: () async {
          await AppDatabase.instance.saveSetting('appearance_color', selectedColor.value.toString());
          await AppDatabase.instance.saveSetting('appearance_font_scale', scale.toString());
          mmaxSeedColor.value = selectedColor;
          mmaxFontScale.value = scale;
          if (ctx.mounted) Navigator.pop(ctx);
          _notify('تم حفظ مظهر البرنامج');
        }, child: const Text('حفظ')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
      ],
    )));
  }

  Future<void> showSettings() async {
    final controller = TextEditingController(text: storeName);
    final phone = TextEditingController(text: await AppDatabase.instance.setting('store_phone') ?? '');
    final address = TextEditingController(text: await AppDatabase.instance.setting('store_address') ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('إعدادات المحل والفاتورة'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: controller, decoration: const InputDecoration(labelText: 'اسم المحل / الشركة *')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'العنوان')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ الإعدادات'))],
    ));
    if (ok == true && controller.text.trim().isNotEmpty) {
      await AppDatabase.instance.saveSetting('store_name', controller.text.trim());
      await AppDatabase.instance.saveSetting('store_phone', phone.text.trim());
      await AppDatabase.instance.saveSetting('store_address', address.text.trim());
      await AppDatabase.instance.logEvent('تعديل الإعدادات', 'تم تحديث بيانات المحل والفاتورة');
      if (mounted) setState(() => storeName = controller.text.trim());
      _notify('تم حفظ إعدادات المحل');
    }
    controller.dispose(); phone.dispose(); address.dispose();
  }

  Future<void> addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final limit = TextEditingController(text: '500000');
    String category = 'مفرد';
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('إضافة زبون جديد'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'اسم الزبون *')),
        DropdownButtonFormField<String>(value: category, decoration: const InputDecoration(labelText: 'فئة السعر'), items: const ['مفرد','جملة','خاص'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(), onChanged:(v)=>refresh(()=>category=v??'مفرد')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
        TextField(controller: limit, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سقف الدين المسموح (د.ع)')),
      ]),
      actions: [TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ الزبون'))],
    )));
    if(ok==true){
      final cap=double.tryParse(limit.text.trim());
      if(name.text.trim().isEmpty||cap==null||cap<0){_notify('تحقق من الاسم وسقف الدين');}
      else try{
        final id=await AppDatabase.instance.insertCustomer(name:name.text.trim(),phone:phone.text.trim(),priceCategory:category,creditLimit:cap);
        await AppDatabase.instance.logEvent('إضافة زبون','تمت إضافة الزبون: ${name.text.trim()}');
        if(mounted){final customer=Customer(id:id,name:name.text.trim(),phone:phone.text.trim(),priceCategory:category,creditLimit:cap);setState(()=>customers.add(customer));}
      }catch(err){_notify('تعذر حفظ الزبون: $err');}
    }
    name.dispose();phone.dispose();limit.dispose();
  }

  Future<void> editCustomer(Customer customer) async {
    final name=TextEditingController(text:customer.name);
    final phone=TextEditingController(text:customer.phone);
    final limit=TextEditingController(text:customer.creditLimit.toStringAsFixed(0));
    String category=customer.priceCategory;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:Text('تعديل الزبون: ${customer.name}'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'اسم الزبون *')),
        DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'فئة السعر'),items:const ['مفرد','جملة','خاص'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>refresh(()=>category=v??'مفرد')),
        TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم الهاتف')),
        TextField(controller:limit,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'سقف الدين المسموح (د.ع)')),
        Text('الرصيد الحالي: ${(debts[customer.id]??0).toStringAsFixed(0)} د.ع'),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ التعديلات'))],
    )));
    if(ok==true){
      final cap=double.tryParse(limit.text.trim());
      if(name.text.trim().isEmpty||cap==null||cap<0){_notify('تحقق من الاسم وسقف الدين');}
      else try{
        await AppDatabase.instance.updateCustomer(id:customer.id,name:name.text.trim(),phone:phone.text.trim(),priceCategory:category,creditLimit:cap);
        await AppDatabase.instance.logEvent('تعديل زبون','تم تعديل بيانات الزبون: ${name.text.trim()}');
        if(mounted)setState(()=>customers[customers.indexOf(customer)]=Customer(id:customer.id,name:name.text.trim(),phone:phone.text.trim(),priceCategory:category,creditLimit:cap));
      }catch(err){_notify('تعذر تعديل الزبون: $err');}
    }
    name.dispose();phone.dispose();limit.dispose();
  }

  Future<void> recordCustomerPayment(Customer customer) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final balance = debts[customer.id] ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تسديد من ${customer.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('الدين المتبقي: ${balance.toStringAsFixed(0)} د.ع'),
          TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'مبلغ التسديد (د.ع)')),
          TextField(controller: noteController, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تسجيل التسديد')),
        ],
      ),
    );
    if (ok == true) {
      final amount = double.tryParse(amountController.text.trim());
      if (amount == null || amount <= 0 || amount > balance) {
        _notify('أدخل مبلغاً صحيحاً لا يتجاوز الدين المتبقي');
      } else {
        try {
          await AppDatabase.instance.addCustomerPayment(customerId: customer.id, amount: amount, note: noteController.text.trim());
          await AppDatabase.instance.logEvent('تسديد دين', 'الزبون: ${customer.name} - المبلغ: ${amount.toStringAsFixed(0)} د.ع');
          await _loadData();
          if (mounted) _notify('تم تسجيل التسديد بنجاح');
        } catch (e) { _notify('تعذر تسجيل التسديد: $e'); }
      }
    }
    amountController.dispose();
    noteController.dispose();
  }


  Future<void> createCustomerSchedule(Customer customer) async {
    final countController = TextEditingController(text: '3');
    DateTime firstDue = DateTime.now().add(const Duration(days: 30));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('جدولة الدين على أقساط'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('سيتم توزيع الدين غير المجدول بالتساوي على الأقساط.'),
        TextField(controller: countController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الأقساط (1–60)')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final chosen = await showDatePicker(context: ctx, initialDate: firstDue, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
            if (chosen != null) refresh(() => firstDue = chosen);
          },
          icon: const Icon(Icons.calendar_month),
          label: Text('أول استحقاق: ${firstDue.year}/${firstDue.month.toString().padLeft(2, '0')}/${firstDue.day.toString().padLeft(2, '0')}'),
        ),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إنشاء الجدول'))],
    )));
    if (ok == true) {
      final count = int.tryParse(countController.text.trim());
      try {
        if (count == null || count < 1 || count > 60) throw StateError('عدد الأقساط يجب أن يكون بين 1 و60');
        await AppDatabase.instance.createInstallmentSchedule(customerId: customer.id, count: count, firstDueDate: firstDue);
        await AppDatabase.instance.logEvent('جدولة أقساط', 'الزبون: ${customer.name} - عدد الأقساط: $count');
        if (mounted) { _notify('تم إنشاء جدول الأقساط'); showCustomerLedger(customer); }
      } catch (e) { _notify('تعذر إنشاء الجدول: $e'); }
    }
    countController.dispose();
  }

  Future<void> payScheduledInstallment(Customer customer, Map<String, Object?> installment) async {
    final remaining = (installment['amount'] as num).toDouble() - (installment['paid_amount'] as num).toDouble();
    final amountController = TextEditingController(text: remaining.toStringAsFixed(0));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('تسديد القسط رقم ${installment['installment_no']}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('المتبقي من القسط: ${remaining.toStringAsFixed(0)} د.ع'),
        TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'مبلغ التسديد')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تسجيل'))],
    ));
    if (ok == true) {
      final amount = double.tryParse(amountController.text.trim());
      try {
        if (amount == null) throw StateError('أدخل مبلغاً صحيحاً');
        await AppDatabase.instance.payInstallment(installmentId: installment['id'] as int, customerId: customer.id, amount: amount);
        await AppDatabase.instance.logEvent('تسديد قسط', 'الزبون: ${customer.name} - القسط: ${installment['installment_no']} - المبلغ: ${amount.toStringAsFixed(0)} د.ع');
        await _loadData();
        if (mounted) { _notify('تم تسجيل تسديد القسط'); showCustomerLedger(customer); }
      } catch (e) { _notify('تعذر تسجيل التسديد: $e'); }
    }
    amountController.dispose();
  }

  Future<void> showCustomerLedger(Customer customer) async {
    final db = AppDatabase.instance;
    final balance = await db.customerDebt(customer.id);
    final totals = await db.customerTotals(customer.id);
    final invoices = await db.customerCreditInvoices(customer.id);
    final payments = await db.customerPayments(customer.id);
    final installments = await db.customerInstallments(customer.id);
    if (!mounted) return;
    final now = DateTime.now();
    String dateLabel(String raw) => raw.split('T').first;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('حساب ${customer.name}'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(color: pale, child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('الدين الحالي:'), Text('${balance.toStringAsFixed(0)} د.ع', style: const TextStyle(fontWeight: FontWeight.bold, color: teal, fontSize: 18))]),
                const Divider(),
                Text('إجمالي الديون: ${(totals['debt'] ?? 0).toStringAsFixed(0)} د.ع'),
                Text('سقف الدين: ${customer.creditLimit.toStringAsFixed(0)} د.ع'),
                Text('إجمالي المسدد: ${(totals['paid'] ?? 0).toStringAsFixed(0)} د.ع', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w600)),
                Text('مسدد هذا الشهر: ${(totals['month_paid'] ?? 0).toStringAsFixed(0)} د.ع', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w600)),
              ]))),
              const SizedBox(height: 8),
              Text('الدين المتبقي: ${balance.toStringAsFixed(0)} د.ع', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: teal)),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('جدول الأقساط', style: TextStyle(fontWeight: FontWeight.bold)),
                if (balance > 0) TextButton.icon(onPressed: () { Navigator.pop(dialogContext); createCustomerSchedule(customer); }, icon: const Icon(Icons.add), label: const Text('جدولة')),
              ]),
              if (installments.isEmpty) const Text('لم تتم جدولة الدين على أقساط.'),
              ...installments.map((item) {
                final amount = (item['amount'] as num).toDouble();
                final paid = (item['paid_amount'] as num).toDouble();
                final left = amount - paid;
                final due = DateTime.tryParse(item['due_date'] as String) ?? now;
                final overdue = left > 0.009 && due.isBefore(DateTime(now.year, now.month, now.day));
                final status = left <= 0.009 ? 'مكتمل' : overdue ? 'متأخر' : paid > 0 ? 'مدفوع جزئياً' : 'بانتظار التسديد';
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    dense: true,
                    title: Text('القسط ${item['installment_no']} • ${amount.toStringAsFixed(0)} د.ع'),
                    subtitle: Text('الاستحقاق: ${dateLabel(item['due_date'] as String)}\nالمدفوع: ${paid.toStringAsFixed(0)} • المتبقي: ${left.toStringAsFixed(0)} د.ع\n$status', style: TextStyle(color: overdue ? Colors.red : null)),
                    isThreeLine: true,
                    trailing: left > 0.009 ? IconButton(tooltip: 'تسديد القسط', icon: const Icon(Icons.payments, color: teal), onPressed: () { Navigator.pop(dialogContext); payScheduledInstallment(customer, item); }) : const Icon(Icons.check_circle, color: Colors.green),
                  ),
                );
              }),
              const Divider(),
              const Text('فواتير الآجل', style: TextStyle(fontWeight: FontWeight.bold)),
              if (invoices.isEmpty) const Text('لا توجد فواتير آجلة'),
              ...invoices.map((invoice) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('فاتورة #${invoice['id']}'),
                subtitle: Text(dateLabel(invoice['created_at'] as String)),
                trailing: Text('${(invoice['total'] as num).toStringAsFixed(0)} د.ع'),
              )),
              const Divider(),
              const Text('التسديدات', style: TextStyle(fontWeight: FontWeight.bold)),
              if (payments.isEmpty) const Text('لا توجد تسديدات'),
              ...payments.map((payment) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${(payment['amount'] as num).toStringAsFixed(0)} د.ع'),
                subtitle: Text('${dateLabel(payment['created_at'] as String)} • ${payment['note'] ?? ''}'),
              )),
            ],
          )),
        ),
        actions: [
          IconButton(tooltip: 'طباعة A4', onPressed: () => printA4CustomerLedger(customer, balance, totals, invoices, payments, installments), icon: const Icon(Icons.print)),
          if (balance > 0) FilledButton.icon(onPressed: () { Navigator.pop(dialogContext); recordCustomerPayment(customer); }, icon: const Icon(Icons.payments), label: const Text('تسديد عام')),
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  void addToCart(Product product) {
    if (product.stock <= (cart[product] ?? 0)) {
      _notify('الكمية المتوفرة غير كافية');
      return;
    }
    setState(() => cart[product] = (cart[product] ?? 0) + 1);
  }

  Future<void> pay(bool credit) async {
    if (cart.isEmpty) {
      _notify('السلة فارغة');
      return;
    }
    if (credit && (selectedCustomer == null || customers.isEmpty || selectedCustomer!.id == customers.first.id)) {
      _notify('اختر زبوناً لإثبات البيع الآجل');
      return;
    }
    if (discount < 0 || discount > subtotal) {
      _notify('قيمة الخصم غير صحيحة');
      return;
    }
    if (credit && selectedCustomer != null && selectedCustomer!.creditLimit > 0 && (debts[selectedCustomer!.id] ?? 0) + total > selectedCustomer!.creditLimit) {
      _notify('تجاوزت الفاتورة سقف الدين المسموح لهذا الزبون');
      return;
    }
    setState(() => saving = true);
    try {
      final items = cart.entries.map((e) => <String, Object?>{
        'product_id': e.key.id,
        'product_name': e.key.name,
        'quantity': e.value,
        'unit_price': unitPrice(e.key),
        'line_total': unitPrice(e.key) * e.value,
        'cost_price': e.key.costPrice,
      }).toList();
      await AppDatabase.instance.completeSale(
        customerId: selectedCustomer?.id,
        total: total,
        discount: discount,
        paymentType: credit ? 'credit' : 'cash',
        items: items,
      );
      await AppDatabase.instance.logEvent('إتمام بيع', 'فاتورة ${credit ? 'آجلة' : 'نقدية'} - الإجمالي: ${total.toStringAsFixed(0)} د.ع');
      await _loadData();
      if (!mounted) return;
      setState(() {
        cart.clear();
        discountController.clear();
        saving = false;
      });
      _notify(credit ? 'تم حفظ الفاتورة الآجلة وتحديث المخزون' : 'تم حفظ الفاتورة وتحديث المخزون');
    } catch (e) {
      if (mounted) setState(() => saving = false);
      _notify('لم تتم عملية البيع: $e');
    }
  }


  Future<String?> _readBarcode() async {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('مسح باركود المادة'),
        content: SizedBox(
          width: 320,
          height: 360,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: MobileScanner(
              onDetect: (capture) {
                final value = capture.barcodes
                    .map((barcode) => barcode.rawValue)
                    .firstWhere((value) => value != null && value.trim().isNotEmpty, orElse: () => null);
                if (value != null && Navigator.of(dialogContext).canPop()) {
                  Navigator.of(dialogContext).pop(value.trim());
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
        ],
      ),
    );
  }

  Future<void> scanBarcode() async {
    final code = await _readBarcode();
    if (code == null || !mounted) return;
    final matches = products.where((product) => product.barcode == code).toList();
    if (matches.isEmpty) {
      setState(() => productQuery = code);
      _notify('هذا الباركود غير مسجل. أضفه للمادة من المخازن أولاً.');
      return;
    }
    final product = matches.first;
    if (product.stock <= 0) {
      _notify('المادة غير متوفرة حالياً في المخزن');
      return;
    }
    setState(() {
      cart[product] = (cart[product] ?? 0) + 1;
      productQuery = '';
    });
    _notify('تمت إضافة ${product.name} إلى الفاتورة');
  }

  Future<void> showCalendar() async {
    var month = DateTime(DateTime.now().year, DateTime.now().month);
    var selected = DateTime.now();
    var events = <Map<String, Object?>>[];
    Future<void> loadMonth() async {
      final start = DateTime(month.year, month.month, 1);
      final end = DateTime(month.year, month.month + 1, 1);
      events = await AppDatabase.instance.calendarEvents(start: start, end: end);
    }
    await loadMonth();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, refresh) {
        // Saturday is the first column; Dart weekday values are Monday=1 through Sunday=7.
        final firstWeekday = (DateTime(month.year, month.month, 1).weekday + 1) % 7;
        const monthNames = ['كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران', 'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول'];
        final monthTitle = monthNames[month.month - 1];
        final days = DateTime(month.year, month.month + 1, 0).day;
        final dayEvents = events.where((e) {
          final d = DateTime.parse(e['event_date'] as String);
          return d.year == selected.year && d.month == selected.month && d.day == selected.day;
        }).toList();
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
          title: const Text('تقويم المبيعات والاستحقاقات'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(onPressed: () async { month = DateTime(month.year, month.month - 1); selected = DateTime(month.year, month.month, 1); await loadMonth(); refresh(() {}); }, icon: const Icon(Icons.chevron_right)),
                Text('$monthTitle ${month.year}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: teal)),
                IconButton(onPressed: () async { month = DateTime(month.year, month.month + 1); selected = DateTime(month.year, month.month, 1); await loadMonth(); refresh(() {}); }, icon: const Icon(Icons.chevron_left)),
              ]),
              const Row(children: [
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('السبت', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الأحد', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الاثنين', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الثلاثاء', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الأربعاء', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الخميس', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الجمعة', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teal))))),
              ]),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: firstWeekday + days,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisExtent: 42),
                itemBuilder: (ctx, index) {
                  if (index < firstWeekday) return const SizedBox.shrink();
                  final day = (index - firstWeekday + 1).toInt();
                  final date = DateTime(month.year, month.month, day);
                  final hasEvents = events.any((e) { final d = DateTime.parse(e['event_date'] as String); return d.year == date.year && d.month == date.month && d.day == date.day; });
                  final isSelected = selected.year == date.year && selected.month == date.month && selected.day == date.day;
                  return Padding(padding: const EdgeInsets.all(2), child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => refresh(() => selected = date),
                    child: Container(
                      decoration: BoxDecoration(color: isSelected ? teal : null, borderRadius: BorderRadius.circular(20), border: hasEvents && !isSelected ? Border.all(color: teal) : null),
                      alignment: Alignment.center,
                      child: Text('$day', style: TextStyle(color: isSelected ? Colors.white : null, fontWeight: hasEvents ? FontWeight.bold : FontWeight.normal)),
                    ),
                  ));
                },
              ),
              const Divider(),
              Align(alignment: Alignment.centerRight, child: Text('أحداث يوم ${selected.day} ${monthNames[selected.month - 1]} ${selected.year}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: teal))),
              Flexible(child: dayEvents.isEmpty
                ? const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد أحداث في هذا اليوم'))
                : ListView(shrinkWrap: true, children: dayEvents.map((e) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(e['event_type'] == 'installment' ? Icons.event_busy : Icons.receipt_long, color: e['event_type'] == 'installment' ? Colors.deepOrange : teal),
                    title: Text(e['title'] as String),
                    subtitle: Text(e['details'] as String),
                  )).toList())),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
          ),
        );
      }),
    );
  }

  Future<void> showMainMenu() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('القائمة الرئيسية', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text('التقارير والإدارة', style: TextStyle(color: teal, fontWeight: FontWeight.bold)),
                ListTile(leading: const Icon(Icons.bar_chart), title: const Text('التقارير المالية'), onTap: () { Navigator.pop(sheetContext); showReports(); }),
                ListTile(leading: const Icon(Icons.calendar_month), title: const Text('التقويم والاستحقاقات'), onTap: () { Navigator.pop(sheetContext); showCalendar(); }),
                ListTile(leading: const Icon(Icons.lock_clock), title: const Text('إقفال القسم الحالي'), onTap: () { Navigator.pop(sheetContext); showMonthlyCloseDialog(); }),
                ListTile(leading: const Icon(Icons.archive_outlined), title: const Text('أرشيف الإقفالات'), onTap: () { Navigator.pop(sheetContext); showMonthlyArchive(); }),
                const Divider(),
                const Text('النسخ والسجلات', style: TextStyle(color: teal, fontWeight: FontWeight.bold)),
                ListTile(leading: const Icon(Icons.backup_outlined), title: const Text('إنشاء نسخة احتياطية'), onTap: () { Navigator.pop(sheetContext); backupDatabase(); }),
                ListTile(leading: const Icon(Icons.restore), title: const Text('استعادة نسخة احتياطية'), onTap: () { Navigator.pop(sheetContext); restoreDatabase(); }),
                ListTile(leading: const Icon(Icons.history), title: const Text('سجل العمليات'), onTap: () { Navigator.pop(sheetContext); showAuditLog(); }),
                const Divider(),
                const Text('الإعدادات', style: TextStyle(color: teal, fontWeight: FontWeight.bold)),
                ListTile(leading: const Icon(Icons.store_outlined), title: const Text('بيانات المحل'), onTap: () { Navigator.pop(sheetContext); showSettings(); }),
                ListTile(leading: const Icon(Icons.palette_outlined), title: const Text('لون الواجهة وحجم الخط'), onTap: () { Navigator.pop(sheetContext); showAppearanceSettings(); }),
                if (tab == 1)
                  ListTile(leading: const Icon(Icons.print_outlined), title: const Text('طباعة قائمة المخزون A4'), onTap: () { Navigator.pop(sheetContext); printA4Inventory(); }),
              ],
            ),
          ),
        ),
      ),
    );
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
          title: Text(storeName, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600)),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                onPressed: showMainMenu,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                icon: const Icon(Icons.menu_open),
                label: const Text('القائمة', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
        body: loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(index: tab, children: [buildCashier(), buildInventory(), buildAccounts()]),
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
    final visible = products.where((p) => (p.name.toLowerCase().contains(productQuery.toLowerCase()) || (p.barcode ?? '').contains(productQuery.trim())) && p.stock > 0).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
        child: Row(children: [
          Expanded(child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56), foregroundColor: ink, side: const BorderSide(color: Colors.black54)),
            onPressed: scanBarcode,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('امسح الباركود...', overflow: TextOverflow.ellipsis),
          )),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<Customer>(
            value: selectedCustomer,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'الزبون', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
            items: customers.map((c) => DropdownMenuItem(value: c, child: Text(c.name, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (c) => setState(() { selectedCustomer = c; if (c != null) priceType = c.priceCategory; }),
          )),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(74, 56), backgroundColor: pale, foregroundColor: ink),
            onPressed: () => setState(() => priceType = priceType == 'مفرد' ? 'جملة' : priceType == 'جملة' ? 'خاص' : 'مفرد'),
            child: Text('السعر: $priceType'),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: TextField(onChanged: (v) => setState(() => productQuery = v), decoration: InputDecoration(
          hintText: 'ابحث باسم المادة أو الباركود...', prefixIcon: const Icon(Icons.search),
          filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        )),
      ),
      Expanded(child: visible.isEmpty
        ? Center(child: Text(products.isEmpty ? 'لا توجد مواد في المخزن. أضف مواد من تبويب "المخازن" أولاً.' : 'لا توجد مواد مطابقة.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)))
        : ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: visible.length,
          itemBuilder: (context, i) {
            final product = visible[i];
            return Card(child: ListTile(
              title: Text(product.name),
              subtitle: Text('المتوفر: ${product.stock}'),
              leading: const Icon(Icons.inventory_2_outlined),
              trailing: Text('${unitPrice(product).toStringAsFixed(0)} د.ع', style: const TextStyle(color: teal, fontWeight: FontWeight.bold)),
              onTap: () => addToCart(product),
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
          else ...cart.entries.map((entry) => ListTile(
            dense: true,
            title: Text(entry.key.name),
            subtitle: Text('${entry.value} × ${unitPrice(entry.key).toStringAsFixed(0)} د.ع'),
            trailing: IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => setState(() { if (entry.value <= 1) { cart.remove(entry.key); } else { cart[entry.key] = entry.value - 1; } })),
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: TextField(controller: discountController, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'خصم مباشر (د.ع)', prefixIcon: Icon(Icons.sell_outlined), border: OutlineInputBorder())),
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
              Expanded(child: OutlinedButton.icon(onPressed: saving ? null : () => pay(true), icon: const Icon(Icons.fact_check_outlined), label: const Text('آجل / أقساط'), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton.icon(onPressed: saving ? null : () => pay(false), icon: const Icon(Icons.payments), label: const Text('دفع نقدي'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF009688), minimumSize: const Size(0, 52)))),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget buildInventory() {
    final visible = products.where((p) => p.name.toLowerCase().contains(productQuery.toLowerCase()) || (p.barcode ?? '').contains(productQuery.trim())).toList();
    return Stack(children: [
      Positioned(left: 16, top: 16, child: IconButton.filledTonal(tooltip: 'طباعة قائمة المخزون A4', onPressed: printA4Inventory, icon: const Icon(Icons.print))),
      Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: TextField(
          onChanged: (v) => setState(() => productQuery = v),
          decoration: InputDecoration(hintText: 'ابحث باسم المادة أو الباركود...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18))),
        )),
        Expanded(child: visible.isEmpty
          ? const Center(child: Text('لا توجد مواد مطابقة. اضغط على "إضافة مادة" للبدء.', style: TextStyle(fontSize: 17), textAlign: TextAlign.center))
          : ListView.builder(padding: const EdgeInsets.all(12), itemCount: visible.length, itemBuilder: (context, i) {
              final product = visible[i];
              return Card(child: ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(product.name),
                subtitle: Text('الكمية: ${product.stock}${product.stock <= 5 ? ' • مخزون منخفض' : ''}${product.expiryDate == null ? '' : ' • الصلاحية: ${product.expiryDate}'}', style: TextStyle(color: product.stock <= 5 ? Colors.deepOrange : null)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text('${product.price.toStringAsFixed(0)} د.ع', style: const TextStyle(color: teal, fontWeight: FontWeight.bold)), PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') editProduct(product); if (v == 'delete') deleteProduct(product); }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('تعديل')), PopupMenuItem(value: 'delete', child: Text('حذف'))])]),
                onTap: () => editProduct(product),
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
    final visible = customers.where((c) => customerQuery == '__debt__' ? (debts[c.id] ?? 0) > 0 : c.name.toLowerCase().contains(customerQuery.toLowerCase())).toList();
    return Stack(children: [
      Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14, 16, 14, 8), child: Row(children: [
          Expanded(child: TextField(onChanged: (v) => setState(() => customerQuery = v), decoration: InputDecoration(hintText: 'ابحث باسم الزبون...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18))))),
          const SizedBox(width: 8),
          OutlinedButton.icon(onPressed: () => setState(() => customerQuery = customerQuery == '__debt__' ? '' : '__debt__'), icon: const Icon(Icons.warning_amber, color: Colors.orange), label: const Text('عليهم ديون')),
        ])),
        Expanded(child: visible.isEmpty
          ? Center(child: Text(customerQuery == '__debt__' ? 'لا توجد ديون مستحقة حالياً.' : 'لا يوجد زبائن مطابقون. اضغط على "إضافة زبون" للبدء.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)))
          : ListView.builder(itemCount: visible.length, itemBuilder: (context, i) {
              final customer = visible[i];
              return Card(child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(customer.name),
                subtitle: Text('${customer.phone.isEmpty ? 'بدون هاتف' : customer.phone}  •  الدين: ${(debts[customer.id] ?? 0).toStringAsFixed(0)} د.ع'),
                trailing: PopupMenuButton<String>(onSelected:(v){if(v=='edit')editCustomer(customer);if(v=='ledger')showCustomerLedger(customer);},itemBuilder:(_)=>const [PopupMenuItem(value:'ledger',child:Text('كشف الحساب')),PopupMenuItem(value:'edit',child:Text('تعديل الزبون'))]),
                onTap: () => showCustomerLedger(customer),
              ));
            })),
      ]),
      Positioned(right: 18, bottom: 22, child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: teal, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18), elevation: 5),
        onPressed: addCustomer, icon: const Icon(Icons.person_add_alt_1), label: const Text('إضافة زبون', style: TextStyle(fontSize: 18)),
      )),
    ]);
  }
}
