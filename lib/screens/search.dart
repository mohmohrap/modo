import 'package:material_ui/material_ui.dart';
import 'package:modo/db/db_helper.dart';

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
