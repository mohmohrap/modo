import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:modo/db/db_helper.dart';
import 'package:modo/screens/dashboard.dart';

class Months extends StatefulWidget {
  final VoidCallback onThemeToggle;

  const Months({super.key, required this.onThemeToggle});

  @override
  State<Months> createState() => _Months();
}

class _Months extends State<Months> {
  final db = DBHelper.instance;
  late Future<List<Map<String, dynamic>>> monthExpenses;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    monthExpenses = db.getAllExpenses();
  }

  Future<void> _refresh() async {
    setState(() => _load());
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
  }

  bool _matchesSelectedMonth(Map<String, dynamic> expense) {
    final expenseDate = DateTime.tryParse(
      expense['expense_date']?.toString() ?? '',
    );
    if (expenseDate == null) return false;

    return expenseDate.year == _selectedMonth.year &&
        expenseDate.month == _selectedMonth.month;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Months History'),
        actions: [
          IconButton(
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: widget.onThemeToggle,
            tooltip: 'Toggle theme',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: monthExpenses,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final allExpenses = snapshot.data ?? [];
            final expenses = allExpenses.where(_matchesSelectedMonth).toList();

            return GestureDetector(
              onHorizontalDragEnd: (details) {
                if (details.primaryVelocity == null) return;

                if (details.primaryVelocity! < 0) {
                  _changeMonth(1);
                } else if (details.primaryVelocity! > 0) {
                  _changeMonth(-1);
                }
              },
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => _changeMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Text(
                            DateFormat('MMMM yyyy').format(_selectedMonth),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _changeMonth(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: expenses.isEmpty
                        ? const Center(
                            child: Text("No transactions for this month"),
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: expenses.length,
                            itemBuilder: (context, index) {
                              final e = expenses[index];

                              return ListTile(
                                leading: const Icon(Icons.receipt_long),
                                title: Text(e['title']),
                                subtitle: Text(
                                  "${e['category']} • ${e['expense_time']}",
                                ),
                                trailing: Text(
                                  "KES ${e['amount']}",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (context) {
                                      final description =
                                          (e['description'] as String?)?.trim();

                                      return AlertDialog(
                                        title: Text(e['title'] ?? 'Expense'),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              description != null &&
                                                      description.isNotEmpty
                                                  ? description
                                                  : 'No description available.',
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            child: const Text('Close'),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      floatingActionButton: context.mounted
          ? FloatingActionButton(
              onPressed: () {
                MaterialPageRoute(
                  builder: (context) =>
                      DashboardScreen(onThemeToggle: widget.onThemeToggle),
                );
              },
              child: const Icon(Icons.home_rounded),
            )
          : null,
    );
  }
}
