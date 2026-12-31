import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final root = await getDatabasesPath();
    _db = await openDatabase(
      p.join(root, 'mmax_local.db'),
      version: 8,
      onConfigure: (db) async {
        // Enforce declared foreign-key relationships on every connection.
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute("CREATE TABLE customers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '', price_category TEXT NOT NULL DEFAULT 'مفرد', credit_limit REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL)");
        await db.execute('CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, price REAL NOT NULL CHECK(price >= 0), stock INTEGER NOT NULL DEFAULT 0 CHECK(stock >= 0), barcode TEXT, wholesale_price REAL NOT NULL DEFAULT 0, special_price REAL NOT NULL DEFAULT 0, expiry_date TEXT, cost_price REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL)');
        await db.execute('CREATE UNIQUE INDEX idx_products_barcode ON products(barcode) WHERE barcode IS NOT NULL AND barcode != ""');
        await db.execute('CREATE TABLE invoices (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER, total REAL NOT NULL, discount REAL NOT NULL DEFAULT 0, payment_type TEXT NOT NULL, created_at TEXT NOT NULL, FOREIGN KEY(customer_id) REFERENCES customers(id))');
        await db.execute('CREATE TABLE invoice_items (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_id INTEGER NOT NULL, product_id INTEGER NOT NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price REAL NOT NULL, line_total REAL NOT NULL, cost_price REAL NOT NULL DEFAULT 0, FOREIGN KEY(invoice_id) REFERENCES invoices(id), FOREIGN KEY(product_id) REFERENCES products(id))');
        await db.execute('CREATE TABLE customer_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER NOT NULL, amount REAL NOT NULL CHECK(amount > 0), note TEXT NOT NULL DEFAULT "", created_at TEXT NOT NULL, FOREIGN KEY(customer_id) REFERENCES customers(id))');
        await db.execute('CREATE TABLE audit_events (id INTEGER PRIMARY KEY AUTOINCREMENT, action TEXT NOT NULL, details TEXT NOT NULL, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        await db.execute('CREATE TABLE monthly_closures (id INTEGER PRIMARY KEY AUTOINCREMENT, section TEXT NOT NULL, year INTEGER NOT NULL, month INTEGER NOT NULL, summary TEXT NOT NULL, created_at TEXT NOT NULL, UNIQUE(section, year, month))');
        await db.execute('CREATE TABLE installments (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER NOT NULL, installment_no INTEGER NOT NULL, amount REAL NOT NULL CHECK(amount > 0), paid_amount REAL NOT NULL DEFAULT 0, due_date TEXT NOT NULL, created_at TEXT NOT NULL, FOREIGN KEY(customer_id) REFERENCES customers(id))');
        await db.execute('CREATE INDEX idx_installments_customer_due ON installments(customer_id, due_date)');
        await db.insert('customers', {'name': 'زبون نقدي عام', 'phone': '', 'created_at': DateTime.now().toIso8601String()});
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('CREATE TABLE customer_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER NOT NULL, amount REAL NOT NULL CHECK(amount > 0), note TEXT NOT NULL DEFAULT "", created_at TEXT NOT NULL, FOREIGN KEY(customer_id) REFERENCES customers(id))');
        }
        if (oldVersion < 3) {
          await db.execute('CREATE TABLE audit_events (id INTEGER PRIMARY KEY AUTOINCREMENT, action TEXT NOT NULL, details TEXT NOT NULL, created_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        }
        if (oldVersion < 4) {
          await db.execute('CREATE TABLE installments (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER NOT NULL, installment_no INTEGER NOT NULL, amount REAL NOT NULL CHECK(amount > 0), paid_amount REAL NOT NULL DEFAULT 0, due_date TEXT NOT NULL, created_at TEXT NOT NULL, FOREIGN KEY(customer_id) REFERENCES customers(id))');
          await db.execute('CREATE INDEX idx_installments_customer_due ON installments(customer_id, due_date)');
        }
        if (oldVersion < 5) {
          await db.execute('ALTER TABLE products ADD COLUMN barcode TEXT');
          await db.execute('CREATE UNIQUE INDEX idx_products_barcode ON products(barcode) WHERE barcode IS NOT NULL AND barcode != ""');
        }
        if (oldVersion < 6) {
          await db.execute("ALTER TABLE customers ADD COLUMN price_category TEXT NOT NULL DEFAULT 'مفرد'");
          await db.execute('ALTER TABLE customers ADD COLUMN credit_limit REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE products ADD COLUMN wholesale_price REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE products ADD COLUMN special_price REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE products ADD COLUMN expiry_date TEXT');
        }
        if (oldVersion < 7) {
          await db.execute('ALTER TABLE products ADD COLUMN cost_price REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE invoice_items ADD COLUMN cost_price REAL NOT NULL DEFAULT 0');
        }
        if (oldVersion < 8) {
          await db.execute('CREATE TABLE monthly_closures (id INTEGER PRIMARY KEY AUTOINCREMENT, section TEXT NOT NULL, year INTEGER NOT NULL, month INTEGER NOT NULL, summary TEXT NOT NULL, created_at TEXT NOT NULL, UNIQUE(section, year, month))');
        }
      },
    );
    return _db!;
  }

  Future<List<Map<String, Object?>>> getProducts() async {
    final db = await database;
    return db.query('products', orderBy: 'name COLLATE NOCASE');
  }

  Future<List<Map<String, Object?>>> getCustomers() async {
    final db = await database;
    return db.query('customers', orderBy: 'id');
  }

  Future<int> insertProduct({required String name, required double price, required int stock, String? barcode, double wholesalePrice = 0, double specialPrice = 0, String? expiryDate, double costPrice = 0}) async {
    final db = await database;
    final code = barcode?.trim();
    return db.insert('products', {'name': name, 'price': price, 'stock': stock, 'barcode': code == null || code.isEmpty ? null : code, 'wholesale_price': wholesalePrice, 'special_price': specialPrice, 'expiry_date': expiryDate, 'cost_price': costPrice, 'created_at': DateTime.now().toIso8601String()});
  }

  Future<int> insertCustomer({required String name, required String phone, String priceCategory = 'مفرد', double creditLimit = 0}) async {
    final db = await database;
    return db.insert('customers', {'name': name, 'phone': phone, 'price_category': priceCategory, 'credit_limit': creditLimit, 'created_at': DateTime.now().toIso8601String()});
  }

  Future<void> updateCustomer({required int id, required String name, required String phone, required String priceCategory, required double creditLimit}) async {
    final db = await database;
    await db.update('customers', {'name': name, 'phone': phone, 'price_category': priceCategory, 'credit_limit': creditLimit}, where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, double>> customerTotals(int customerId) async {
    final db = await database;
    final rows = await db.rawQuery("SELECT COALESCE((SELECT SUM(total) FROM invoices WHERE customer_id=? AND payment_type='credit'),0) AS debt, COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id=?),0) AS paid, COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id=? AND strftime('%Y-%m',created_at)=strftime('%Y-%m','now','localtime')),0) AS month_paid FROM (SELECT 1)", [customerId, customerId, customerId]);
    final r=rows.first;
    return {'debt':(r['debt'] as num).toDouble(),'paid':(r['paid'] as num).toDouble(),'month_paid':(r['month_paid'] as num).toDouble()};
  }

  Future<List<Map<String, Object?>>> customerLedgerEntries(int customerId, {String filter = 'all', DateTime? start, DateTime? end}) async {
    final db = await database;
    final args=<Object?>[customerId];
    var where="customer_id = ?";
    if(filter=='debt') where += " AND payment_type = 'credit'";
    if(filter=='payments') where += " AND payment_type = 'payment'";
    final dateParts=<String>[];
    if(start!=null){dateParts.add('created_at >= ?');args.add(start.toIso8601String());}
    if(end!=null){dateParts.add('created_at < ?');args.add(end.toIso8601String());}
    if(dateParts.isNotEmpty) where += ' AND '+dateParts.join(' AND ');
    final invoices= filter=='payments' ? <Map<String,Object?>>[] : await db.rawQuery("SELECT id, total AS amount, created_at, 'invoice' AS kind, payment_type FROM invoices WHERE $where",args);
    final payArgs=<Object?>[customerId]; var payWhere='customer_id = ?';
    if(filter=='debt') payWhere += ' AND 1=0';
    final payDates=<String>[];
    if(start!=null){payDates.add('created_at >= ?');payArgs.add(start.toIso8601String());}
    if(end!=null){payDates.add('created_at < ?');payArgs.add(end.toIso8601String());}
    if(payDates.isNotEmpty) payWhere += ' AND '+payDates.join(' AND ');
    final payments=filter=='debt'?<Map<String,Object?>>[]:await db.rawQuery("SELECT id, amount, created_at, 'payment' AS kind, 'cash' AS payment_type FROM customer_payments WHERE $payWhere",payArgs);
    final all=<Map<String,Object?>>[...invoices,...payments];
    all.sort((a,b)=>(b['created_at'] as String).compareTo(a['created_at'] as String));
    return all;
  }

  Future<void> completeSale({required int? customerId, required double total, required double discount, required String paymentType, required List<Map<String, Object?>> items}) async {
    if (!total.isFinite || total < 0 || !discount.isFinite || discount < 0) {
      throw StateError('قيمة الفاتورة أو الخصم غير صحيحة');
    }
    if (paymentType != 'cash' && paymentType != 'credit') {
      throw StateError('نوع الدفع غير صحيح');
    }
    if (items.isEmpty) throw StateError('لا يمكن حفظ فاتورة فارغة');

    final db = await database;
    await db.transaction((txn) async {
      for (final item in items) {
        final id = item['product_id'] as int;
        final quantity = item['quantity'] as int;
        if (quantity <= 0) throw StateError('كمية المادة يجب أن تكون أكبر من صفر');
        final rows = await txn.query('products', columns: ['stock'], where: 'id = ?', whereArgs: [id], limit: 1);
        if (rows.isEmpty || (rows.first['stock'] as int) < quantity) {
          throw StateError('الكمية المتوفرة غير كافية للمادة ' + (item['product_name'] as String));
        }
        final unitPrice = (item['unit_price'] as num).toDouble();
        final lineTotal = (item['line_total'] as num).toDouble();
        final costPrice = ((item['cost_price'] as num?) ?? 0).toDouble();
        if (!unitPrice.isFinite || unitPrice < 0 || !lineTotal.isFinite || lineTotal < 0 || !costPrice.isFinite || costPrice < 0) {
          throw StateError('بيانات سعر المادة غير صحيحة');
        }
      }
      final invoiceId = await txn.insert('invoices', {
        'customer_id': customerId, 'total': total, 'discount': discount,
        'payment_type': paymentType, 'created_at': DateTime.now().toIso8601String(),
      });
      for (final item in items) {
        await txn.insert('invoice_items', {
          'invoice_id': invoiceId, 'product_id': item['product_id'],
          'product_name': item['product_name'], 'quantity': item['quantity'],
          'unit_price': item['unit_price'], 'line_total': item['line_total'], 'cost_price': item['cost_price'] ?? 0,
        });
        final changed = await txn.rawUpdate(
          'UPDATE products SET stock = stock - ? WHERE id = ? AND stock >= ?',
          [item['quantity'], item['product_id'], item['quantity']],
        );
        if (changed != 1) throw StateError('تغير المخزون أثناء إتمام البيع؛ أعد المحاولة');
      }
    });
  }

  Future<double> customerDebt(int customerId) async {
    final db = await database;
    final rows = await db.rawQuery('SELECT COALESCE((SELECT SUM(total) FROM invoices WHERE customer_id = ? AND payment_type = \'credit\'), 0) - COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id = ?), 0) AS balance', [customerId, customerId]);
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }

  Future<List<Map<String, Object?>>> customerCreditInvoices(int customerId) async {
    final db = await database;
    return db.query('invoices', where: 'customer_id = ? AND payment_type = ?', whereArgs: [customerId, 'credit'], orderBy: 'created_at DESC');
  }

  Future<List<Map<String, Object?>>> customerPayments(int customerId) async {
    final db = await database;
    return db.query('customer_payments', where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'created_at DESC');
  }

  Future<void> addCustomerPayment({required int customerId, required double amount, String note = ''}) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.rawQuery('SELECT COALESCE((SELECT SUM(total) FROM invoices WHERE customer_id = ? AND payment_type = \'credit\'), 0) - COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id = ?), 0) AS balance', [customerId, customerId]);
      final balance = ((rows.first['balance'] as num?) ?? 0).toDouble();
      if (amount <= 0 || amount > balance + 0.0001) {
        throw StateError('مبلغ التسديد أكبر من الدين المتبقي أو غير صحيح');
      }
      await txn.insert('customer_payments', {'customer_id': customerId, 'amount': amount, 'note': note, 'created_at': DateTime.now().toIso8601String()});
      var unapplied = amount;
      final schedules = await txn.query('installments', where: 'customer_id = ? AND amount > paid_amount', whereArgs: [customerId], orderBy: 'due_date ASC, installment_no ASC');
      for (final installment in schedules) {
        if (unapplied <= 0.0001) break;
        final left = (installment['amount'] as num).toDouble() - (installment['paid_amount'] as num).toDouble();
        final applied = unapplied < left ? unapplied : left;
        await txn.update('installments', {'paid_amount': (installment['paid_amount'] as num).toDouble() + applied}, where: 'id = ?', whereArgs: [installment['id']]);
        unapplied -= applied;
      }
    });
  }



  Future<List<Map<String, Object?>>> customerInstallments(int customerId) async {
    final db = await database;
    return db.query('installments', where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'due_date ASC, installment_no ASC');
  }

  Future<void> createInstallmentSchedule({required int customerId, required int count, required DateTime firstDueDate}) async {
    final db = await database;
    await db.transaction((txn) async {
      final debtRows = await txn.rawQuery("SELECT COALESCE((SELECT SUM(total) FROM invoices WHERE customer_id = ? AND payment_type = 'credit'),0) - COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id = ?),0) AS balance", [customerId, customerId]);
      final balance = ((debtRows.first['balance'] as num?) ?? 0).toDouble();
      final scheduledRows = await txn.rawQuery('SELECT COALESCE(SUM(amount - paid_amount),0) AS remaining FROM installments WHERE customer_id = ?', [customerId]);
      final scheduled = ((scheduledRows.first['remaining'] as num?) ?? 0).toDouble();
      final unscheduled = balance - scheduled;
      if (count < 1 || count > 60 || unscheduled <= 0.009) throw StateError('لا يوجد دين غير مجدول أو عدد الأقساط غير صحيح');
      final part = unscheduled / count;
      for (var i = 0; i < count; i++) {
        final targetMonth = DateTime(firstDueDate.year, firstDueDate.month + i, 1);
        final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
        final due = DateTime(targetMonth.year, targetMonth.month, firstDueDate.day > lastDay ? lastDay : firstDueDate.day);
        await txn.insert('installments', {'customer_id': customerId, 'installment_no': i + 1, 'amount': i == count - 1 ? unscheduled - (part * (count - 1)) : part, 'paid_amount': 0, 'due_date': due.toIso8601String(), 'created_at': DateTime.now().toIso8601String()});
      }
    });
  }

  Future<void> payInstallment({required int installmentId, required int customerId, required double amount}) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('installments', where: 'id = ? AND customer_id = ?', whereArgs: [installmentId, customerId], limit: 1);
      if (rows.isEmpty) throw StateError('القسط غير موجود');
      final row = rows.first;
      final remaining = (row['amount'] as num).toDouble() - (row['paid_amount'] as num).toDouble();
      if (amount <= 0 || amount > remaining + 0.0001) throw StateError('مبلغ التسديد أكبر من المتبقي للقسط');
      final debtRows = await txn.rawQuery("SELECT COALESCE((SELECT SUM(total) FROM invoices WHERE customer_id = ? AND payment_type = 'credit'),0) - COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id = ?),0) AS balance", [customerId, customerId]);
      final debt = ((debtRows.first['balance'] as num?) ?? 0).toDouble();
      if (amount > debt + 0.0001) throw StateError('مبلغ التسديد أكبر من الدين الكلي');
      await txn.update('installments', {'paid_amount': (row['paid_amount'] as num).toDouble() + amount}, where: 'id = ?', whereArgs: [installmentId]);
      await txn.insert('customer_payments', {'customer_id': customerId, 'amount': amount, 'note': 'تسديد القسط رقم ' + (row['installment_no'] as int).toString(), 'created_at': DateTime.now().toIso8601String()});
    });
  }


  Future<List<Map<String, Object?>>> calendarEvents({required DateTime start, required DateTime end}) async {
    final db = await database;
    final from = start.toIso8601String();
    final until = end.toIso8601String();
    final invoices = await db.rawQuery(
      "SELECT invoices.created_at AS event_date, 'invoice' AS event_type, 'فاتورة #' || invoices.id AS title, printf('%.0f د.ع • %s', invoices.total, CASE WHEN invoices.payment_type='credit' THEN 'آجل' ELSE 'نقدي' END) AS details FROM invoices WHERE invoices.created_at >= ? AND invoices.created_at < ?",
      [from, until],
    );
    final installments = await db.rawQuery(
      "SELECT installments.due_date AS event_date, 'installment' AS event_type, 'قسط رقم ' || installments.installment_no || ' • ' || customers.name AS title, printf('المتبقي: %.0f د.ع', installments.amount - installments.paid_amount) AS details FROM installments JOIN customers ON customers.id = installments.customer_id WHERE installments.due_date >= ? AND installments.due_date < ? AND installments.amount > installments.paid_amount",
      [from, until],
    );
    final combined = <Map<String, Object?>>[...invoices, ...installments];
    combined.sort((a, b) => (a['event_date'] as String).compareTo(b['event_date'] as String));
    return combined;
  }

  Future<Map<String, double>> salesSummary() async {
    final db = await database;
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).toIso8601String();
    final rows = await db.rawQuery(
      "SELECT COALESCE(SUM(total),0) AS all_sales, COALESCE(SUM(CASE WHEN payment_type='cash' THEN total ELSE 0 END),0) AS cash_sales, COALESCE(SUM(CASE WHEN payment_type='credit' THEN total ELSE 0 END),0) AS credit_sales, COALESCE(SUM(CASE WHEN created_at >= ? THEN total ELSE 0 END),0) AS today_sales, COUNT(*) AS invoice_count FROM invoices",
      [start],
    );
    final r = rows.first;
    return {
      'all': (r['all_sales'] as num).toDouble(),
      'cash': (r['cash_sales'] as num).toDouble(),
      'credit': (r['credit_sales'] as num).toDouble(),
      'today': (r['today_sales'] as num).toDouble(),
      'count': (r['invoice_count'] as num).toDouble(),
    };
  }

  Future<Map<String, double>> salesSummaryPeriod({DateTime? start, DateTime? end}) async {
    final db = await database;
    final conditions = <String>[];
    final args = <Object?>[];
    if (start != null) {
      conditions.add('created_at >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      conditions.add('created_at < ?');
      args.add(end.toIso8601String());
    }
    final invoiceWhere = conditions.isEmpty
        ? ''
        : 'WHERE ' + conditions.map((c) => 'invoices.$c').join(' AND ');
    final itemWhere = conditions.isEmpty
        ? ''
        : 'WHERE ' + conditions.map((c) => 'i.$c').join(' AND ');
    final missingCostWhere = conditions.isEmpty
        ? 'WHERE invoice_items.cost_price<=0'
        : '$itemWhere AND invoice_items.cost_price<=0';

    final rows = await db.rawQuery("""
      SELECT COALESCE(SUM(invoices.total),0) AS sales,
      COALESCE(SUM(CASE WHEN invoices.payment_type='cash' THEN invoices.total ELSE 0 END),0) AS cash,
      COALESCE(SUM(CASE WHEN invoices.payment_type='credit' THEN invoices.total ELSE 0 END),0) AS credit,
      COALESCE((SELECT SUM(invoice_items.quantity * invoice_items.cost_price)
        FROM invoice_items JOIN invoices i ON i.id=invoice_items.invoice_id
        ${itemWhere}),0) AS cost,
      COALESCE((SELECT COUNT(*)
        FROM invoice_items JOIN invoices i ON i.id=invoice_items.invoice_id
        ${missingCostWhere}),0) AS missing_cost,
      COUNT(invoices.id) AS count
      FROM invoices ${invoiceWhere}
    """, [...args, ...args, ...args]);
    final r = rows.first;
    final sales = (r['sales'] as num).toDouble();
    final cost = (r['cost'] as num).toDouble();
    return {
      'sales': sales,
      'cash': (r['cash'] as num).toDouble(),
      'credit': (r['credit'] as num).toDouble(),
      'cost': cost,
      'gross_profit': sales - cost,
      'missing_cost': (r['missing_cost'] as num).toDouble(),
      'count': (r['count'] as num).toDouble(),
    };
  }

  Future<List<Map<String, Object?>>> recentInvoices({int limit = 30}) async {
    final db = await database;
    return db.rawQuery(
      'SELECT invoices.*, customers.name AS customer_name FROM invoices LEFT JOIN customers ON customers.id = invoices.customer_id ORDER BY invoices.id DESC LIMIT ?',
      [limit],
    );
  }


  Future<Map<String, Object?>> monthlyClosurePreview(String section, int year, int month) async {
    final db = await database;
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    if (section == 'الكاشير') {
      final s = await salesSummaryPeriod(start: start, end: end);
      return {'sales': s['sales'] ?? 0, 'cash': s['cash'] ?? 0, 'credit': s['credit'] ?? 0, 'cost': s['cost'] ?? 0, 'gross_profit': s['gross_profit'] ?? 0, 'invoice_count': s['count'] ?? 0};
    }
    if (section == 'المخازن') {
      final r = await db.rawQuery('SELECT COUNT(*) AS products, COALESCE(SUM(stock),0) AS units FROM products');
      return {'products': r.first['products'] ?? 0, 'units': r.first['units'] ?? 0};
    }
    final r = await db.rawQuery(
      "SELECT COUNT(*) AS customers, "
      "COALESCE((SELECT SUM(total) FROM invoices WHERE payment_type='credit' AND created_at < ?),0) - "
      "COALESCE((SELECT SUM(amount) FROM customer_payments WHERE created_at < ?),0) AS debt, "
      "COALESCE((SELECT SUM(amount) FROM customer_payments WHERE created_at >= ? AND created_at < ?),0) AS payments "
      "FROM customers",
      [end.toIso8601String(), end.toIso8601String(), start.toIso8601String(), end.toIso8601String()],
    );
    return {'customers': r.first['customers'] ?? 0, 'outstanding_debt': r.first['debt'] ?? 0, 'month_payments': r.first['payments'] ?? 0};
  }

  Future<bool> saveMonthlyClosure(String section, int year, int month) async {
    final db = await database;
    final existing = await db.query('monthly_closures', where: 'section = ? AND year = ? AND month = ?', whereArgs: [section, year, month], limit: 1);
    if (existing.isNotEmpty) return false;
    final summary = await monthlyClosurePreview(section, year, month);
    await db.insert('monthly_closures', {'section': section, 'year': year, 'month': month, 'summary': jsonEncode(summary), 'created_at': DateTime.now().toIso8601String()});
    await logEvent('إقفال شهري', 'تم إقفال قسم $section لشهر $month/$year مع الاحتفاظ بالبيانات الأصلية');
    return true;
  }

  Future<List<Map<String, Object?>>> monthlyClosures() async {
    final db = await database;
    return db.query('monthly_closures', orderBy: 'year DESC, month DESC, section ASC');
  }

  Future<void> updateProduct({required int id, required String name, required double price, required int stock, String? barcode, double wholesalePrice = 0, double specialPrice = 0, String? expiryDate, double costPrice = 0}) async {
    final db = await database;
    final code = barcode?.trim();
    await db.update('products', {'name': name, 'price': price, 'stock': stock, 'barcode': code == null || code.isEmpty ? null : code, 'wholesale_price': wholesalePrice, 'special_price': specialPrice, 'expiry_date': expiryDate, 'cost_price': costPrice}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteProduct(int id) async {
    final db = await database;
    final used = await db.query('invoice_items', columns: ['id'], where: 'product_id = ?', whereArgs: [id], limit: 1);
    if (used.isNotEmpty) throw StateError('لا يمكن حذف مادة مرتبطة بفواتير سابقة؛ عدّل الكمية إلى صفر بدلاً من ذلك');
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> logEvent(String action, String details) async {
    final db = await database;
    await db.insert('audit_events', {'action': action, 'details': details, 'created_at': DateTime.now().toIso8601String()});
  }

  Future<List<Map<String, Object?>>> auditEvents({int limit = 100}) async {
    final db = await database;
    return db.query('audit_events', orderBy: 'id DESC', limit: limit);
  }

  Future<String?> setting(String key) async {
    final db = await database;
    final rows = await db.query('app_settings', columns: ['value'], where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> saveSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> close() async {
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) await current.close();
  }

  Future<int> invoiceCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) AS count FROM invoices');
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
