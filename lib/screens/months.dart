
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:modo/db/db_helper.dart';

class Months extends StatefulWidget {
  final VoidCallback onThemeToggle;
  final String monthKey;
  final String monthTotalKey = 'month_total';

  const Months({
    super.key,
    required this.onThemeToggle,
    required this.monthKey,
  });

  @override
  State<Months> createState() => _Months();
}

class _Months extends State<Months> {
  final db = DBHelper.instance;

  late Future<List<Map<String, dynamic>>> monthExpenses;
  late Future<List<Map<String, dynamic>>> topItems;

  late DateTime _selectedMonth;

  int _slideDirection = 1;

  @override
  void initState() {
    super.initState();

    final parsedMonth = DateTime.tryParse('${widget.monthKey}-01');

    _selectedMonth = parsedMonth == null
        ? DateTime(DateTime.now().year, DateTime.now().month)
        : DateTime(parsedMonth.year, parsedMonth.month);

    _load();
  }

  String get _monthKey {
    final year = _selectedMonth.year.toString().padLeft(4, '0');
    final month = _selectedMonth.month.toString().padLeft(2, '0');

    return '$year-$month';
  }

  void _load() {
    monthExpenses = db.getAllExpenses();
    topItems = db.getMonthlyTopItems(_monthKey);
  }

  Future<void> _refresh() async {
    setState(() {
      _load();
    });

    await Future.wait([
      monthExpenses,
      topItems,
    ]);
  }

  void _changeMonth(int delta) {
    setState(() {
      _slideDirection = delta;

      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );

      _load();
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

  Widget _buildTopItems() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: topItems,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Unable to load monthly top items.'),
          );
        }

        final items = snapshot.data ?? [];

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Top 3 Most Expensive Items',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              if (items.isEmpty)
                Text(
                  'No saved item insights for this month yet.',
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                  ),
                )
              else
                ...items.map((item) {
                  final title = item['title']?.toString() ?? 'Unknown item';
                  final category =
                      item['category']?.toString() ?? 'Uncategorised';

                  final amount =
                      (item['amount'] as num?)?.toDouble() ?? 0.0;

                  final date = DateTime.tryParse(
                    item['expense_date']?.toString() ?? '',
                  );

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      child: Text(
                        '${item['rank']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      date == null
                          ? category
                          : '$category • ${DateFormat('d MMM').format(date)}',
                    ),
                    trailing: Text(
                      'KES ${amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExpenseTile(Map<String, dynamic> expense) {
    return ListTile(
      leading: const Icon(Icons.receipt_long),
      title: Text(expense['title']?.toString() ?? 'Expense'),
      subtitle: Text(
        '${expense['category']} • ${expense['expense_time']}',
      ),
      trailing: Text(
        'KES ${expense['amount']}',
        style: const TextStyle(
          fontWeight: FontWeight.bold,
        ),
      ),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) {
            final description =
                (expense['description'] as String?)?.trim();

            return AlertDialog(
              title: Text(expense['title'] ?? 'Expense'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description != null && description.isNotEmpty
                        ? description
                        : 'No description available.',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: FutureBuilder<List<Map<String, dynamic>>>(
          future: monthExpenses,
          builder: (context, snapshot) {
            final allExpenses = snapshot.data ?? [];

            final expenses = allExpenses
                .where(_matchesSelectedMonth)
                .toList();

            final monthTotal = expenses.fold<double>(
              0,
              (sum, expense) =>
                  sum +
                  ((expense['amount'] as num?)?.toDouble() ?? 0),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMMM yyyy').format(_selectedMonth),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'KES ${monthTotal.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: widget.onThemeToggle,
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: monthExpenses,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return const Center(
                child: Text('Unable to load expenses.'),
              );
            }

            final allExpenses = snapshot.data ?? [];

            final expenses = allExpenses
                .where(_matchesSelectedMonth)
                .toList();

            return GestureDetector(
              onHorizontalDragEnd: (details) {
                if (details.primaryVelocity == null) return;

                if (details.primaryVelocity! < 0) {
                  _changeMonth(1);
                } else if (details.primaryVelocity! > 0) {
                  _changeMonth(-1);
                }
              },

              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,

                transitionBuilder: (child, animation) {
                  final beginOffset = _slideDirection > 0
                      ? const Offset(1.0, 0)
                      : const Offset(-1.0, 0);

                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: beginOffset,
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(
                      opacity: animation,
                      child: child,
                    ),
                  );
                },

                child: Column(
                  key: ValueKey(_monthKey),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => _changeMonth(-1),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          const Expanded(
                            child: Text(
                              'Swipe screen',
                              textAlign: TextAlign.center,
                              style: TextStyle(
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
                      child: ListView(
                        physics:
                            const AlwaysScrollableScrollPhysics(),
                        children: [
                          // Monthly top three items appear first.
                          _buildTopItems(),

                          const Divider(height: 1),

                          const Padding(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              16,
                              16,
                              8,
                            ),
                            child: Text(
                              'Individual Expenses',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          if (expenses.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                  'No transactions for this month',
                                ),
                              ),
                            )
                          else
                            ...expenses.map(_buildExpenseTile),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).popUntil(
            (route) => route.isFirst,
          );
        },
        child: const Icon(Icons.home_rounded),
      ),
    );
  }
}
