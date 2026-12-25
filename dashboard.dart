import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'main.dart';

const palette = [
  Colors.teal, Colors.orange, Colors.purple, Colors.blue, Colors.pink,
  Colors.brown, Colors.indigo, Colors.green, Colors.grey,
];

class DashboardScreen extends StatefulWidget {
  final List<Tx> items;
  const DashboardScreen({super.key, required this.items});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int period = 0;
  static const periods = ['هذا الشهر', 'الشهر اللي فات', 'آخر ٧ أيام', 'الكل'];

  List<Tx> filtered(int per) {
    final now = DateTime.now();
    return widget.items.where((t) {
      switch (per) {
        case 0:
          return t.date.year == now.year && t.date.month == now.month;
        case 1:
          final l = DateTime(now.year, now.month - 1, 1);
          return t.date.year == l.year && t.date.month == l.month;
        case 2:
          return t.date.isAfter(now.subtract(const Duration(days: 7)));
        default:
          return true;
      }
    }).toList();
  }

  double sumExp(List<Tx> l) =>
      l.where((t) => !t.isIncome).fold<double>(0, (s, t) => s + t.amount);

  @override
  Widget build(BuildContext context) {
    final list = filtered(period);
    final expenses = list.where((t) => !t.isIncome).toList();
    final income = list
        .where((t) => t.isIncome)
        .fold<double>(0, (s, t) => s + t.amount);
    final total = sumExp(list);

    final byCat = <String, double>{};
    for (final t in expenses) {
      byCat[t.category] = (byCat[t.category] ?? 0) + t.amount;
    }
    final entries = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final keys = categories.keys.toList();
    Color colorOf(String c) =>
        palette[(keys.indexOf(c) < 0 ? 8 : keys.indexOf(c)) % palette.length];

    Widget compare = const SizedBox.shrink();
    if (period == 0) {
      final prev = sumExp(filtered(1));
      if (prev > 0) {
        final diff = (total - prev) / prev * 100;
        final up = diff > 0;
        compare = Card(
          child: ListTile(
            leading: Icon(up ? Icons.trending_up : Icons.trending_down,
                color: up ? Colors.red : Colors.green),
            title: Text(
                '${up ? 'زاد' : 'قل'} المنصرف ${diff.abs().toStringAsFixed(0)}% عن الشهر اللي فات'),
            subtitle: Text('الشهر اللي فات: ${prev.toStringAsFixed(0)} ج'),
          ),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('الداشبورد')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(
          spacing: 8,
          children: List.generate(
              periods.length,
              (i) => ChoiceChip(
                    label: Text(periods[i]),
                    selected: period == i,
                    onSelected: (_) => setState(() => period = i),
                  )),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(
              width: 200,
              height: 200,
              child: CustomPaint(
                painter: DonutPainter(
                    entries.map((e) => e.value).toList(),
                    entries.map((e) => colorOf(e.key)).toList()),
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('إجمالي المنصرف'),
              Text('${total.toStringAsFixed(0)} ج',
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          Text('وارد: ${income.toStringAsFixed(0)} ج',
              style: const TextStyle(color: Colors.green)),
          Text('صافي: ${(income - total).toStringAsFixed(0)} ج',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 8),
        compare,
        const SizedBox(height: 8),
        if (entries.isEmpty)
          const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('مفيش مصروفات في الفترة دي')))
        else
          ...entries.map((e) {
            final pct = total == 0 ? 0.0 : e.value / total;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Row(children: [
                  Icon(categories[e.key] ?? Icons.category,
                      color: colorOf(e.key), size: 20),
                  const SizedBox(width: 8),
                  Text(e.key),
                  const Spacer(),
                  Text(
                      '${e.value.toStringAsFixed(0)} ج  (${(pct * 100).toStringAsFixed(0)}%)'),
                ]),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                    value: pct,
                    minHeight: 8,
                    color: colorOf(e.key),
                    borderRadius: BorderRadius.circular(4)),
              ]),
            );
          }),
      ]),
    );
  }
}

class DonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  DonutPainter(this.values, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (a, b) => a + b);
    final r = (Offset.zero & size).deflate(14);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28;
    if (total == 0) {
      paint.color = Colors.grey.shade300;
      canvas.drawArc(r, 0, 2 * math.pi, false, paint);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * 2 * math.pi;
      paint.color = colors[i];
      canvas.drawArc(r, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant DonutPainter old) => true;
}
