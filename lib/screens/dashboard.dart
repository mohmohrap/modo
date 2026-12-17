import 'package:material_ui/material_ui.dart';
import 'package:modo/db/db_helper.dart';
import 'package:modo/screens/add.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:modo/screens/months.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onThemeToggle;

  const DashboardScreen({super.key, required this.onThemeToggle});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<double> today;
  late Future<double> daily;
  late Future<double> week;
  late Future<double> monthly;
  late Future<double> month;
  late Future<List<Map<String, dynamic>>> topCategory;
  //late Future<List<Map<String, dynamic>>> categoryAverages;
  late Future<List<Map<String, dynamic>>> availableMonths;
  late Future<List<Map<String, dynamic>>> topAllTime;
  //late Future<List<Map<String, dynamic>>> recent;
  late Future<List<Map<String, dynamic>>> weeklyData;
  late Future<List<Map<String, dynamic>>> thisMonthCategories;

  final db = DBHelper.instance;
  int _monthOffset = 0;

  DateTime get _selectedMonth =>
      DateTime(DateTime.now().year, DateTime.now().month + _monthOffset);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    today = db.getTodaySpending();
    //week = db.getWeekSpending();
    daily = db.getAverageDailySpending();
    week = db.getAverageWeeklySpending();
    monthly = db.getAverageMonthlySpending();
    month = db.getMonthSpending();
    topCategory = db.getCategoryDailyAverages();
    availableMonths = db.getAvailableMonths();
    topAllTime = db.getTopCategoriesAllTime();
    //recent = db.getRecentTransactions();
    weeklyData = db.getWeeklySpendingPast12Weeks();
    thisMonthCategories = db.getTopCategoriesThisMonth();
  }

  Future<void> _refresh() async {
    setState(() => _load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Dashboard'),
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
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSummaryCards(),
            const SizedBox(height: 5),
            _buildAverageCards(),
            const SizedBox(height: 5),
            _buildWeeklyChart(),
            const SizedBox(height: 5),
            _buildTopCategory(),
            const SizedBox(height: 5),
            _buildTopAllTime(),
            const SizedBox(height: 5),
            _buildThisMonth(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddExpenseScreen()),
          );
          _refresh();
        },
        tooltip: 'Add Expense',
        child: const Icon(Icons.add_circle_rounded),
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _card("Today", today)),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: showWeeklyHistory,
                child: Stack(
                  children: [
                    _card("Weekly Avg", week),
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: Icon(Icons.expand_more_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: _card("This Month", month)),
          ],
        ),
      ],
    );
  }

  Widget _buildAverageCards() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _card("Daily", daily)),
            const SizedBox(width: 10),
            Expanded(child: _card("Monthly", monthly)),
          ],
        ),
      ],
    );
  }

  Widget _buildWeeklyChart() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: weeklyData,
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];

        if (data.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No spending data for the past 12 weeks',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          );
        }

        final bars = <BarChartGroupData>[];

        for (int i = 0; i < data.length; i++) {
          final amount = (data[i]['total'] as num?)?.toDouble() ?? 0;

          bars.add(
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: amount,
                  width: 18,
                  borderRadius: BorderRadius.circular(4),
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          );
        }

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Weekly Spending (Last 12 Weeks)",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  height: 260,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,

                      gridData: const FlGridData(show: true),

                      borderData: FlBorderData(show: false),

                      barGroups: bars,

                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),

                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 48,
                            getTitlesWidget: (value, meta) {
                              if (value == 0) {
                                return const Text("0");
                              }

                              if (value >= 1000) {
                                return Text(
                                  "${(value / 1000).toStringAsFixed(value % 1000 == 0 ? 0 : 1)}k",
                                  style: const TextStyle(fontSize: 10),
                                );
                              }

                              return Text(
                                value.toInt().toString(),
                                style: const TextStyle(fontSize: 10),
                              );
                            },
                          ),
                        ),

                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (value, meta) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  "W${value.toInt() + 1}",
                                  style: const TextStyle(fontSize: 10),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _card(String label, Future<double> future) {
    return FutureBuilder<double>(
      future: future,
      builder: (context, snapshot) {
        final value = snapshot.data ?? 0.0;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                "KES ${value.toStringAsFixed(0)}",
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  //avg/week, onclick we see avg per day then per month but per category
  Widget _buildTopCategory() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: topCategory,
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];
        const label = "Daily Average Per Category";
        if (data.isEmpty) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.arrow_upward_rounded),
              title: const Text(label),
              subtitle: const Text("No data"),
              onTap: () => _showCategoryAveragesSheet(),
            ),
          );
        }
        final items = <String>[];
        for (int i = 0; i < data.length && i < 5; i++) {
          final entry = data[i];
          final cat = entry['category'] ?? '';
          final total = (entry['total'] as num?)?.toDouble() ?? 0.0;
          items.add("${i + 1}. $cat - KES ${total.toStringAsFixed(0)}");
        }

        return Card(
          child: ListTile(
            leading: const Icon(Icons.arrow_upward_rounded),
            title: const Text(label),
            subtitle: Text(items.join('\n')),
            isThreeLine: items.length > 1,
            trailing: const Icon(Icons.expand_more_rounded, size: 18),
            onTap: () => _showCategoryAveragesSheet(),
          ),
        );
      },
    );
  }

  Widget _buildTopAllTime() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: topAllTime,
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];
        //final monthName = DateFormat('MMMM').format(DateTime.now());

        if (data.isEmpty) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.arrow_upward_rounded),
              trailing: const Icon(Icons.expand_more_rounded, size: 18),
              title: Text("Cummulative expenditure"),
              subtitle: const Text("No data"),
            ),
          );
        }

        // Build a string for top 5 categories
        final items = <String>[];
        for (int i = 0; i < data.length && i < 5; i++) {
          final entry = data[i];
          final cat = entry['category'] ?? '';
          final total = entry['total'] ?? 0;
          items.add("${i + 1}. $cat - KES $total");
        }

        return Card(
          child: ListTile(
            leading: const Icon(Icons.arrow_upward_rounded),
            trailing: const Icon(Icons.expand_more_rounded, size: 18),
            title: Text("Cummulative expenditure"),
            subtitle: Text(items.join('\n')),
            //isThreeLine: items.length > 1,
            onTap: () => _showAllExpenses(data),
          ),
        );
      },
    );
  }

  Widget _buildThisMonth() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: thisMonthCategories,
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];
        final monthName = DateFormat('MMMM yyyy').format(_selectedMonth);
        final label = "Top Categories in $monthName";

        Future<void> openSheet() async {
          final total = await db.getMonthSpending();
          if (!mounted) return;
          _showMonthExpenses(data, monthName, total);
        }

        if (data.isEmpty) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.arrow_upward_rounded),
              title: Text(label),
              subtitle: const Text("No data"),
              trailing: const Icon(Icons.expand_more_rounded, size: 18),
              onTap: openSheet,
            ),
          );
        }

        final items = <String>[];
        for (int i = 0; i < data.length && i < 5; i++) {
          final entry = data[i];
          final cat = entry['category'] ?? '';
          final total = (entry['total'] as num?)?.toDouble() ?? 0.0;
          items.add("${i + 1}. $cat - KES ${total.toStringAsFixed(0)}");
        }

        return Card(
          child: ListTile(
            leading: const Icon(Icons.arrow_upward_rounded),
            title: Text(label),
            subtitle: Text(items.join('\n')),
            isThreeLine: items.length > 1,
            trailing: const Icon(Icons.expand_more_rounded, size: 18),
            onTap: openSheet,
          ),
        );
      },
    );
  }

  void _showMonthExpenses(
    List<Map<String, dynamic>> categories,
    String monthName,
    double monthTotal,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "$monthName expenditure",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.75,
                  child: ListView(
                    children: [
                      ...categories.asMap().entries.map((entry) {
                        final item = entry.value;

                        return ListTile(
                          leading: CircleAvatar(
                            child: Text("${entry.key + 1}"),
                          ),
                          title: Text(item['category']),
                          trailing: Text("KES ${item['total']}"),
                        );
                      }),
                      const Divider(height: 32),

                      ListTile(
                        leading: const Icon(Icons.payments),
                        title: const Text(
                          "Total expenditure",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        trailing: Text(
                          "KES ${monthTotal.toStringAsFixed(0)}",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 20),

                      const Text(
                        "Other months",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      FutureBuilder<List<Map<String, dynamic>>>(
                        future: availableMonths,
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          final months = snapshot.data!;

                          return Column(
                            children: months.map((m) {
                              final label = DateFormat(
                                'MMMM yyyy',
                              ).format(DateTime.parse("${m['month_key']}-01"));

                              return ListTile(
                                leading: const Icon(Icons.calendar_month),
                                title: Text(label),
                                subtitle: Text(
                                  "${m['transactions']} transactions",
                                ),
                                trailing: Text("KES ${m['total']}"),
                                onTap: () {
                                  Navigator.pop(
                                    context,
                                  ); //close bottom sheet 1st
                                  Navigator.of(this.context).push(
                                    MaterialPageRoute(
                                      builder: (_) => Months(
                                        monthKey: m['month_key'],
                                        onThemeToggle: widget.onThemeToggle,
                                      ),
                                    ),
                                  );
                                },
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void showWeeklyHistory() async {
    final categories = await db.getWeeklySpending();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Weekly expenditure",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: categories.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text("No weekly expenditure data"),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: categories.length,
                          itemBuilder: (context, index) {
                            final item = categories[index];
                            final total =
                                (item['total'] as num?)?.toDouble() ?? 0;

                            return ListTile(
                              leading: CircleAvatar(
                                child: Text("${index + 1}"),
                              ),
                              title: Text(formatWeek(item['week_start'])),
                              trailing: Text("KES ${total.toStringAsFixed(0)}"),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAllExpenses(List<Map<String, dynamic>> categories) {
    final cumulativeTotal = categories.fold<double>(
      0,
      (sum, item) => sum + ((item['total'] as num?)?.toDouble() ?? 0),
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Cummulative expenditure",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: categories.length,
                    itemBuilder: (context, index) {
                      final item = categories[index];

                      return ListTile(
                        leading: CircleAvatar(child: Text("${index + 1}")),
                        title: Text(item['category']),
                        trailing: Text("KES ${item['total']}"),
                      );
                    },
                  ),
                ),
                const Divider(height: 32),

                ListTile(
                  leading: const Icon(Icons.payments),
                  title: const Text(
                    "Total ever since tracking",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: Text(
                    "KES ${cumulativeTotal.toStringAsFixed(0)}",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String formatWeek(String weekStart) {
    final start = DateTime.parse(weekStart);
    final end = start.add(const Duration(days: 6));

    return "${start.day}/${start.month} - ${end.day}/${end.month}";
  }

  Future<void> _showCategoryAveragesSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.75,
            child: FutureBuilder<List<List<Map<String, dynamic>>>>(
              future: Future.wait([
                db.getCategoryWeeklyAverages(),
                db.getCategoryMonthlyAverages(),
              ]),
              builder: (ctx, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final weekly = snapshot.data?[0] ?? [];
                final monthly = snapshot.data?[1] ?? [];

                Widget section(String title, List<Map<String, dynamic>> rows) {
                  if (rows.isEmpty) {
                    return ListTile(
                      title: Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text('No data'),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      for (int i = 0; i < rows.length; i++)
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(child: Text('${i + 1}')),
                          title: Text(rows[i]['category'] ?? ''),
                          trailing: Text(
                            'KES ${(rows[i]['total'] as num).toStringAsFixed(0)}',
                          ),
                        ),
                    ],
                  );
                }

                return ListView(
                  children: [
                    section('Weekly average per category', weekly),
                    const Divider(height: 24),
                    section('Monthly average per category', monthly),
                    const SizedBox(height: 16),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
