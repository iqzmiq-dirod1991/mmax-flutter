import 'package:flutter/material.dart';

void main() {
  runApp(const MmaxApp());
}

class MmaxApp extends StatelessWidget {
  const MmaxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MMAX',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B57)),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const MmaxHomePage(),
    );
  }
}

class MmaxHomePage extends StatelessWidget {
  const MmaxHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('MMAX'),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('نسخة تطوير أولية',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text('تم إعداد هيكل Flutter والبناء السحابي. وظائف التطبيق الأصلي لم تُعد برمجتها بعد.'),
                  ],
                ),
              ),
            ),
            SizedBox(height: 12),
            _ModuleTile(title: 'المبيعات', subtitle: 'نقطة البيع والفواتير', icon: Icons.point_of_sale),
            _ModuleTile(title: 'المخزون', subtitle: 'المنتجات والكميات', icon: Icons.inventory_2),
            _ModuleTile(title: 'حسابات الزبائن', subtitle: 'الديون وكشوفات الحساب', icon: Icons.people),
            _ModuleTile(title: 'التقارير', subtitle: 'تقارير المبيعات والحركة', icon: Icons.assessment),
            _ModuleTile(title: 'الإعدادات والنسخ الاحتياطي', subtitle: 'إعدادات المتجر وحفظ البيانات', icon: Icons.settings),
          ],
        ),
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.lock_outline),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('هذا القسم لم تتم برمجته بعد')),
          );
        },
      ),
    );
  }
}
