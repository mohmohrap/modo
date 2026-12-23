import 'package:material_ui/material_ui.dart';
import 'package:modo/db/db_helper.dart';
import 'package:modo/screens/add.dart';

class SearchScreen extends StatefulWidget {
  final VoidCallback onThemeToggle;

  const SearchScreen({super.key, required this.onThemeToggle});

  @override
  State<SearchScreen> createState() => _SearchScreen();
}

class _SearchScreen extends State<SearchScreen> {
  final db = DBHelper.instance;
  final TextEditingController _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> expenses;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _load([String query = '']) {
    if (query.trim().isEmpty) {
      expenses = db.getAllExpenses();
    } else {
      expenses = db.searchExpenses(query);
    }
  }

  Future<void> _refresh() async {
    setState(() => _load(_searchController.text));
  }

  Map<String, List<Map<String, dynamic>>> groupByDate(
    List<Map<String, dynamic>> data,
  ) {
    Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var item in data) {
      String date = item['expense_date'];
      if (!grouped.containsKey(date)) {
        grouped[date] = [];
      }
      grouped[date]!.add(item);
    }
    return grouped;
  }

  String formatDateLabel(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final expenseDate = DateTime(date.year, date.month, date.day);

      if (expenseDate == today) return "Today";
      if (expenseDate == yesterday) return "Yesterday";
      return "${date.day}/${date.month}/${date.year}";
    } catch (e) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Search"),
        actions: [
          SizedBox(
            width: 220,
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search by title, description, category',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 12),
              ),
              onChanged: (value) {
                setState(() => _load(value));
              },
            ),
          ),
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
          future: expenses,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Center(child: Text("No transactions yet"));
            }

            final grouped = groupByDate(snapshot.data!);
            final keys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: keys.length,
              itemBuilder: (context, index) {
                final date = keys[index];
                final items = grouped[date]!;

                return ExpansionTile(
                  initiallyExpanded: true,
                  title: Text(
                    formatDateLabel(date),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  children: items.map((e) {
                    return ListTile(
                      leading: const Icon(Icons.receipt_long),
                      title: Text(e['title']),
                      subtitle: Text("${e['category']} • ${e['expense_time']}"),
                      trailing: Text(
                        "KES ${e['amount']}",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) {
                            final description = (e['description'] as String?)
                                ?.trim();
                            //final dateValue = e['expense_date'] ?? '';
                            //String importedDate = '';

                            return StatefulBuilder(
                              builder: (context, setState) {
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
                                      onPressed: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                AddExpenseScreen(expense: e),
                                          ),
                                        );
                                        _refresh();
                                      },
                                      child: const Text(
                                        'Edit',
                                        style: TextStyle(
                                          color: Colors.deepPurpleAccent,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (confirmCtx) => AlertDialog(
                                            title: const Text(
                                              'Delete expense?',
                                            ),
                                            content: Text(
                                              'Delete "${e['title'] ?? 'this expense'}"? '
                                              'This action cannot be undone.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(
                                                  confirmCtx,
                                                  false,
                                                ),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                style: FilledButton.styleFrom(
                                                  backgroundColor: Colors.red,
                                                ),
                                                onPressed: () => Navigator.pop(
                                                  confirmCtx,
                                                  true,
                                                ),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );

                                        if (confirmed != true) return;

                                        try {
                                          await db.deleteExpense(e['id']);
                                          await _refresh();

                                          if (!mounted) return;
                                          Navigator.pop(
                                            context,
                                          ); // close the details dialog
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text('Expense deleted'),
                                            ),
                                          );
                                        } catch (err) {
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Delete failed: $err',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                      child: const Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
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
                      },
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
