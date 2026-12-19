import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const ExpenseApp());

const categories = ['කෑම', 'ගමන්', 'බිල්පත්', 'සාප්පු', 'වෙනත්'];

class Expense {
  final String id;
  final String title;
  final double amount;
  final String category;
  final DateTime date;

  Expense(this.id, this.title, this.amount, this.category, this.date);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'category': category,
        'date': date.toIso8601String(),
      };

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        j['id'],
        j['title'],
        (j['amount'] as num).toDouble(),
        j['category'],
        DateTime.parse(j['date']),
      );
}

class ExpenseApp extends StatelessWidget {
  const ExpenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'වියදම්',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Expense> items = [];
  String? filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('expenses');
    if (raw != null) {
      final list = jsonDecode(raw) as List;
      setState(() {
        items = list.map((e) => Expense.fromJson(e)).toList();
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'expenses', jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  double get monthTotal {
    final now = DateTime.now();
    return items
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .fold(0.0, (s, e) => s + e.amount);
  }

  Map<String, double> get byCategory {
    final m = <String, double>{};
    for (final e in items) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return m;
  }

  void _add(Expense e) {
    setState(() => items.insert(0, e));
    _save();
  }

  void _delete(Expense e) {
    setState(() => items.removeWhere((x) => x.id == e.id));
    _save();
  }

  void _openAdd() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddSheet(onAdd: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown =
        filter == null ? items : items.where((e) => e.category == filter).toList();
    final cats = byCategory;

    return Scaffold(
      appBar: AppBar(title: const Text('මගේ වියදම්')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        icon: const Icon(Icons.add),
        label: const Text('එකතු කරන්න'),
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('මේ මාසයේ මුළු වියදම', style: TextStyle(fontSize: 16)),
                  Text('Rs. ${monthTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: const Text('සියල්ල'),
                    selected: filter == null,
                    onSelected: (_) => setState(() => filter = null),
                  ),
                ),
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text('$c  ${(cats[c] ?? 0).toStringAsFixed(0)}'),
                      selected: filter == c,
                      onSelected: (_) => setState(() => filter = c),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? const Center(child: Text('වියදම් නැහැ. + ඔබලා එකතු කරන්න.'))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final e = shown[i];
                      return Dismissible(
                        key: ValueKey(e.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => _delete(e),
                        child: ListTile(
                          title: Text(e.title),
                          subtitle: Text(
                              '${e.category} • ${e.date.year}-${e.date.month.toString().padLeft(2, '0')}-${e.date.day.toString().padLeft(2, '0')}'),
                          trailing: Text('Rs. ${e.amount.toStringAsFixed(2)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class AddSheet extends StatefulWidget {
  final void Function(Expense) onAdd;
  const AddSheet({super.key, required this.onAdd});

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  final titleCtl = TextEditingController();
  final amountCtl = TextEditingController();
  String category = categories.first;

  @override
  void dispose() {
    titleCtl.dispose();
    amountCtl.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(amountCtl.text.trim());
    final title = titleCtl.text.trim();
    if (title.isEmpty || amount == null || amount <= 0) return;
    widget.onAdd(Expense(
      DateTime.now().microsecondsSinceEpoch.toString(),
      title,
      amount,
      category,
      DateTime.now(),
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: titleCtl,
            decoration: const InputDecoration(labelText: 'විස්තරය'),
          ),
          TextField(
            controller: amountCtl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'මුදල (Rs.)'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in categories)
                DropdownMenuItem(value: c, child: Text(c))
            ],
            onChanged: (v) => setState(() => category = v ?? category),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _submit, child: const Text('සුරකින්න')),
          ),
        ],
      ),
    );
  }
}
