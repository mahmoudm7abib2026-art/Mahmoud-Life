import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'dashboard.dart';

void main() => runApp(const MasrofiApp());

const categories = <String, IconData>{
  'أكل': Icons.restaurant,
  'مواصلات': Icons.directions_bus,
  'اشتراكات': Icons.subscriptions,
  'فواتير': Icons.receipt_long,
  'تسوق': Icons.shopping_bag,
  'صحة': Icons.favorite,
  'ترفيه': Icons.movie,
  'مرتب': Icons.payments,
  'أخرى': Icons.category,
};

class Tx {
  final int? id;
  final double amount;
  final bool isIncome;
  final String category;
  final String note;
  final DateTime date;
  final String source;
  Tx({
    this.id,
    required this.amount,
    required this.isIncome,
    required this.category,
    this.note = '',
    required this.date,
    this.source = 'manual',
  });

  Map<String, Object?> toMap() => {
        'amount': amount,
        'is_income': isIncome ? 1 : 0,
        'category': category,
        'note': note,
        'date': date.millisecondsSinceEpoch,
        'source': source,
      };

  factory Tx.fromMap(Map<String, Object?> m) => Tx(
        id: m['id'] as int,
        amount: (m['amount'] as num).toDouble(),
        isIncome: m['is_income'] == 1,
        category: m['category'] as String,
        note: (m['note'] as String?) ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
        source: (m['source'] as String?) ?? 'manual',
      );
}

class Db {
  static Database? _db;
  static Future<Database> get() async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'masrofi.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, v) async {
      await db.execute(
          'CREATE TABLE tx(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL, '
          'is_income INTEGER, category TEXT, note TEXT, date INTEGER, source TEXT)');
    });
    return _db!;
  }

  static Future<List<Tx>> all() async {
    final db = await get();
    final rows = await db.query('tx', orderBy: 'date DESC');
    return rows.map(Tx.fromMap).toList();
  }

  static Future<void> insert(Tx t) async =>
      (await get()).insert('tx', t.toMap());

  static Future<void> delete(int id) async =>
      (await get()).delete('tx', where: 'id = ?', whereArgs: [id]);
}

class MasrofiApp extends StatelessWidget {
  const MasrofiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'مصروفي',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const HomeScreen(),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Tx> items = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await Db.all();
    if (mounted) setState(() => items = r);
  }

  Widget stat(String label, double v, Color c) => Column(children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 4),
        Text(v.toStringAsFixed(0),
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: c)),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = items
        .where((t) => t.date.year == now.year && t.date.month == now.month);
    final inc = month
        .where((t) => t.isIncome)
        .fold<double>(0, (s, t) => s + t.amount);
    final exp = month
        .where((t) => !t.isIncome)
        .fold<double>(0, (s, t) => s + t.amount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مصروفي'),
        actions: [
          IconButton(
            icon: const Icon(Icons.pie_chart),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => DashboardScreen(items: items)),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  stat('وارد الشهر', inc, Colors.green),
                  stat('منصرف الشهر', exp, Colors.red),
                  stat('الباقي', inc - exp, Colors.teal),
                ]),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('لسه مفيش حركات'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (c, i) {
                    final t = items[i];
                    return Dismissible(
                      key: ValueKey(t.id),
                      background: Container(color: Colors.red),
                      onDismissed: (_) {
                        setState(() => items.remove(t));
                        Db.delete(t.id!);
                      },
                      child: ListTile(
                        leading: CircleAvatar(
                            child: Icon(categories[t.category] ??
                                Icons.category)),
                        title: Text(t.note.isEmpty ? t.category : t.note),
                        subtitle: Text(
                            '${t.category} • ${t.date.day}/${t.date.month}/${t.date.year}'),
                        trailing: Text(
                          '${t.isIncome ? '+' : '-'}${t.amount.toStringAsFixed(0)} ج',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: t.isIncome ? Colors.green : Colors.red),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('إضافة'),
        onPressed: () async {
          final ok = await Navigator.push<bool>(context,
              MaterialPageRoute(builder: (_) => const AddScreen()));
          if (ok == true) load();
        },
      ),
    );
  }
}

class AddScreen extends StatefulWidget {
  const AddScreen({super.key});
  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  bool income = false;
  String cat = 'أكل';
  final amountC = TextEditingController();
  final noteC = TextEditingController();

  double? parseAmount() {
    var s = amountC.text.trim();
    const ar = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      s = s.replaceAll(ar[i], '$i');
    }
    s = s.replaceAll('٫', '.').replaceAll(',', '.');
    return double.tryParse(s);
  }

  Future<void> save() async {
    final a = parseAmount();
    if (a == null || a <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اكتب مبلغ صحيح')));
      return;
    }
    await Db.insert(Tx(
        amount: a,
        isIncome: income,
        category: cat,
        note: noteC.text.trim(),
        date: DateTime.now()));
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('حركة جديدة')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('منصرف')),
              ButtonSegment(value: true, label: Text('وارد')),
            ],
            selected: {income},
            onSelectionChanged: (s) => setState(() {
              income = s.first;
              cat = income ? 'مرتب' : 'أكل';
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: amountC,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'المبلغ (جنيه)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: categories.keys
                .map((k) => ChoiceChip(
                      label: Text(k),
                      avatar: Icon(categories[k], size: 18),
                      selected: cat == k,
                      onSelected: (_) => setState(() => cat = k),
                    ))
                .toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: noteC,
            decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: save, child: const Text('حفظ')),
        ]),
      );
}
