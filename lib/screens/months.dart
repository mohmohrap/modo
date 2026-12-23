import 'package:material_ui/material_ui.dart';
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
  late DateTime
  _selectedMonth; //= DateTime(DateTime.now().year, DateTime.now().month);
  @override
  void initState() {
    super.initState();
    _selectedMonth = _parseMonthKey(widget.monthKey) ?? DateTime.now();
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month);
    _load();
    _loadBounds();
  }

  Future<void> _refresh() async {
    setState(() => _load());
    await _loadBounds();
  }

  void _load() {
    monthExpenses = db.getAllExpenses();

    monthExpenses.then((expenses) {
      if (!mounted) return;

      final filtered = expenses.where(_matchesSelectedMonth);

      filtered.fold<double>(
        0,
        (sum, expense) => sum + ((expense['amount'] as num?)?.toDouble() ?? 0),
      );

      setState(() {});
    });
  }

  DateTime? _parseMonthKey(String key) {
    final parts = key.split('-');

    if (parts.length != 2) return null;

    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);

    if (year == null || month == null || month < 1 || month > 12) return null;

    return DateTime(year, month);
  }

  @override
  void didUpdateWidget(covariant Months oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monthKey != widget.monthKey) {
      _selectedMonth = _parseMonthKey(widget.monthKey) ?? _selectedMonth;
      _load();
    }
  }

  DateTime? _minMonth;
  DateTime? _maxMonth;

  Future<void> _loadBounds() async {
    final months = await db.getAvailableMonths();
    if (!mounted) return;
    final parsed = months
        .map((m) => _parseMonthKey(m['month_key'].toString()))
        .whereType<DateTime>()
        .toList();
    if (parsed.isEmpty) {
      setState(() {
        _minMonth = null;
        _maxMonth = null;
      });
      return;
    }
    setState(() {
      _maxMonth = parsed.first; // newest
      _minMonth = parsed.last; // oldest
    });
  }

  int _slideDirection = 1;
  void _changeMonth(int delta) {
    final next = DateTime(_selectedMonth.year, _selectedMonth.month + delta);

    if (_minMonth != null && next.isBefore(_minMonth!)) return;
    if (_maxMonth != null && next.isAfter(_maxMonth!)) return;
    setState(() {
      _slideDirection = delta;
      _selectedMonth = next;
      // _selectedMonth = DateTime(
      //   _selectedMonth.year,
      //   _selectedMonth.month + delta,
      // );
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
        automaticallyImplyLeading: false,
        title: FutureBuilder<List<Map<String, dynamic>>>(
          future: monthExpenses,
          builder: (context, snapshot) {
            final allExpenses = snapshot.data ?? [];
            final expenses = allExpenses.where(_matchesSelectedMonth).toList();
            final monthTotal = expenses.fold<double>(
              0,
              (sum, e) => sum + ((e['amount'] as num?)?.toDouble() ?? 0),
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
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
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
              return const Center(child: CircularProgressIndicator());
            }

            final allExpenses = snapshot.data ?? [];
            final expenses = allExpenses.where(_matchesSelectedMonth).toList();
            final monthTotal = expenses.fold<double>(
              0,
              (sum, e) => sum + ((e['amount'] as num?)?.toDouble() ?? 0),
            );
            // Days in this month to divide by:
            //  - past month  -> full month length
            //  - current month -> days elapsed so far (today's day-of-month)
            //  - future month -> 1 (avoids divide-by-zero, avg = 0 anyway)
            final now = DateTime.now();
            final lastDayOfMonth = DateTime(
              _selectedMonth.year,
              _selectedMonth.month + 1,
              0,
            ).day;
            final int divisorDays;
            if (_selectedMonth.year == now.year &&
                _selectedMonth.month == now.month) {
              divisorDays = now.day;
            } else if (_selectedMonth.isBefore(DateTime(now.year, now.month))) {
              divisorDays = lastDayOfMonth;
            } else {
              divisorDays = 1; // future month
            }
            final dailyAvg = monthTotal / (divisorDays < 1 ? 1 : divisorDays);

            final byCategory = <String, double>{};
            for (final e in expenses) {
              final cat = e['category']?.toString() ?? 'Other';
              byCategory[cat] =
                  (byCategory[cat] ?? 0) +
                  ((e['amount'] as num?)?.toDouble() ?? 0);
            }
            final monthCategories =
                byCategory.entries
                    .map((e) => {'category': e.key, 'total': e.value})
                    .toList()
                  ..sort(
                    (a, b) =>
                        (b['total'] as double).compareTo(a['total'] as double),
                  );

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
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    alignment: Alignment
                        .topCenter, // Prevents jumping between 5-row and 6-row months
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  );
                },
                transitionBuilder: (child, animation) {
                  final currentKey = ValueKey(
                    '${_selectedMonth.year}-${_selectedMonth.month}',
                  );
                  final isIncoming = child.key == currentKey;
                  final direction = _slideDirection > 0 ? 1.0 : -1.0;

                  // Incoming enters from +direction; outgoing exits toward -direction
                  final offset = isIncoming
                      ? Offset(direction, 0.0)
                      : Offset(-direction, 0.0);

                  final curvedAnimation = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  );
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: offset,
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(
                      opacity: curvedAnimation,
                      child: child,
                    ),
                  );
                },
                child: Column(
                  key: ValueKey(
                    '${_selectedMonth.year}-${_selectedMonth.month}',
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed:
                                _minMonth != null &&
                                    _selectedMonth.isAfter(_minMonth!)
                                ? () => _changeMonth(-1)
                                : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          // Expanded(
                          //   child: Text(
                          //     "Swipe screen",
                          //     textAlign: TextAlign.center,
                          //     style: const TextStyle(
                          //       fontSize: 16,
                          //       fontWeight: FontWeight.bold,
                          //     ),
                          //   ),
                          // ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Daily avg · $divisorDays day${divisorDays == 1 ? '' : 's'}",
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "KES ${dailyAvg.toStringAsFixed(0)}/day",
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed:
                                _maxMonth != null &&
                                    _selectedMonth.isBefore(_maxMonth!)
                                ? () => _changeMonth(1)
                                : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          if (monthCategories.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                              child: Text(
                                'Totals per Category',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            ...monthCategories.asMap().entries.map((entry) {
                              final item = entry.value;
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 14,
                                  child: Text(
                                    '${entry.key + 1}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                title: Text(
                                  item['category']?.toString() ?? 'Other',
                                ),
                                trailing: Text(
                                  'KES${(item['total'] as double).toStringAsFixed(0)}',
                                ),
                              );
                            }),
                            const Divider(height: 20),
                          ],
                        ],
                      ),
                    ),
                    //transactions list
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
                                            (e['description'] as String?)
                                                ?.trim();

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
              ),
            );
          },
        ),
      ),

      floatingActionButton: context.mounted
          ? FloatingActionButton(
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: const Icon(Icons.home_rounded),
            )
          : null,
    );
  }
}
