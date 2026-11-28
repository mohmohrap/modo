
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DBHelper {
  DBHelper._privateConstructor();

  static final DBHelper instance = DBHelper._privateConstructor();

  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await initDB();
    return _db!;
  }

  Future<Database> initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'expenses.db');

    return openDatabase(
      path,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // --------------------------------------------------
  // DATE HELPERS
  // --------------------------------------------------

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime _weekStart(DateTime date) {
    final localDate = _dateOnly(date);
    return localDate.subtract(
      Duration(days: localDate.weekday % 7),
    );
  }

  DateTime _weekEnd(DateTime date) {
    return _weekStart(date).add(const Duration(days: 6));
  }

  DateTime _monthStart(DateTime date) {
    return DateTime(date.year, date.month, 1);
  }

  // --------------------------------------------------
  // DATABASE CREATION
  // --------------------------------------------------

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        expense_date TEXT NOT NULL,
        expense_time TEXT NOT NULL,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await _createReportingTables(db);
    await _createExpenseItemsTable(db);
  }

  Future<void> _createReportingTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS weekly_reports (
        week_start TEXT PRIMARY KEY,
        week_end TEXT NOT NULL,
        total REAL NOT NULL DEFAULT 0,
        transaction_count INTEGER NOT NULL DEFAULT 0,
        largest_expense_id INTEGER,
        largest_title TEXT,
        largest_category TEXT,
        largest_amount REAL,
        largest_expense_date TEXT,
        calculated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS monthly_insights (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        month_key TEXT NOT NULL,
        report_week_start TEXT NOT NULL,
        rank INTEGER NOT NULL,
        expense_id INTEGER,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        calculated_at TEXT NOT NULL,
        UNIQUE(month_key, report_week_start, rank)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS insight_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_week_start TEXT NOT NULL,
        message_type TEXT NOT NULL,
        message_text TEXT NOT NULL,
        item_title TEXT,
        category TEXT,
        amount REAL,
        created_at TEXT NOT NULL,
        UNIQUE(report_week_start, message_type)
      )
    ''');

    await _createIndexes(db);
  }

  Future<void> _createExpenseItemsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expense_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_id INTEGER NOT NULL,
        category TEXT NOT NULL,
        item_title TEXT NOT NULL,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        FOREIGN KEY (expense_id) REFERENCES expenses(id)
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expense_items_category
      ON expense_items(category)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expense_items_date
      ON expense_items(expense_date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expense_items_expense
      ON expense_items(expense_id)
    ''');
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expenses_date
      ON expenses(expense_date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expenses_category
      ON expenses(category)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expenses_date_category
      ON expenses(expense_date, category)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_monthly_insights_month
      ON monthly_insights(month_key)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_insight_messages_week
      ON insight_messages(report_week_start)
    ''');
  }

  Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createReportingTables(db);
    }

    if (oldVersion < 3) {
      await _createExpenseItemsTable(db);
      await _backfillExpenseItems(db);
    }

    if (oldVersion < 4) {
      await _createReportingTables(db);
      await _createExpenseItemsTable(db);
      await _backfillExpenseItems(db);
    }
  }

  // --------------------------------------------------
  // ITEM EXTRACTION
  // --------------------------------------------------

  // The largest continuous number on each line is treated as the amount.
  // All remaining text is retained as the item description.
  List<Map<String, dynamic>> _extractItems(String? description) {
    if (description == null || description.trim().isEmpty) {
      return [];
    }

    final extracted = <Map<String, dynamic>>[];

    final numberPattern = RegExp(
      r'\d[\d,]*(?:\.\d{1,2})?',
    );

    for (final rawLine in description.split('\n')) {
      var line = rawLine.trim();

      if (line.isEmpty) continue;

      final matches = numberPattern.allMatches(line).toList();

      if (matches.isEmpty) continue;

      Match selectedAmount = matches.first;

      for (final match in matches.skip(1)) {
        final currentValue = double.tryParse(
          match.group(0)!.replaceAll(',', ''),
        );

        final selectedValue = double.tryParse(
          selectedAmount.group(0)!.replaceAll(',', ''),
        );

        if (currentValue != null &&
            selectedValue != null &&
            currentValue > selectedValue) {
          selectedAmount = match;
        }
      }

      final amount = double.tryParse(
        selectedAmount.group(0)!.replaceAll(',', ''),
      );

      if (amount == null || amount <= 0) continue;

      // Remove only the selected monetary number.
      line = line.replaceRange(
        selectedAmount.start,
        selectedAmount.end,
        '',
      );

      // Remove common currency labels and connecting words.
      line = line
          .replaceAll(
            RegExp(r'\bKES\b', caseSensitive: false),
            '',
          )
          .replaceAll(
            RegExp(r'\bfor\b', caseSensitive: false),
            '',
          )
          .replaceAll(
            RegExp(r'\bKshs?\b', caseSensitive: false),
            '',
          )
          .replaceAll(RegExp(r'^[\s:.,\-=/]+'), '')
          .replaceAll(RegExp(r'[\s:.,\-=/]+$'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (line.isEmpty) continue;

      extracted.add({
        'item_title': line,
        'amount': amount,
      });
    }

    return extracted;
  }

  Future<void> _refreshExpenseItems(
    DatabaseExecutor db,
    int expenseId,
  ) async {
    final expenses = await db.query(
      'expenses',
      where: 'id = ?',
      whereArgs: [expenseId],
      limit: 1,
    );

    await db.delete(
      'expense_items',
      where: 'expense_id = ?',
      whereArgs: [expenseId],
    );

    if (expenses.isEmpty) return;

    final expense = expenses.first;
    final items = _extractItems(
      expense['description'] as String?,
    );

    for (final item in items) {
      await db.insert('expense_items', {
        'expense_id': expenseId,
        'category': expense['category'],
        'item_title': item['item_title'],
        'amount': item['amount'],
        'expense_date': expense['expense_date'],
      });
    }
  }

  Future<void> _backfillExpenseItems(Database db) async {
    final expenses = await db.query('expenses');

    for (final expense in expenses) {
      await _refreshExpenseItems(
        db,
        expense['id'] as int,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getExtractedItems({
    String? category,
    int limit = 50,
  }) async {
    final db = await database;

    return db.query(
      'expense_items',
      where: category == null ? null : 'category = ?',
      whereArgs: category == null ? null : [category],
      orderBy: 'amount DESC',
      limit: limit,
    );
  }

  // --------------------------------------------------
  // EXPENSE CRUD
  // --------------------------------------------------

  Future<int> addExpense(Map<String, dynamic> data) async {
    final db = await database;

    return db.transaction((txn) async {
      final id = await txn.insert('expenses', data);
      await _refreshExpenseItems(txn, id);
      return id;
    });
  }

  Future<int> updateExpense(
    int id,
    Map<String, dynamic> data,
  ) async {
    final db = await database;

    return db.transaction((txn) async {
      final result = await txn.update(
        'expenses',
        data,
        where: 'id = ?',
        whereArgs: [id],
      );

      if (result > 0) {
        await _refreshExpenseItems(txn, id);
      }

      return result;
    });
  }

  Future<int> clearExpenses() async {
    final db = await database;

    return db.transaction((txn) async {
      await txn.delete('expense_items');
      await txn.delete('weekly_reports');
      await txn.delete('monthly_insights');
      await txn.delete('insight_messages');
      return txn.delete('expenses');
    });
  }

  Future<List<Map<String, dynamic>>> getAllExpenses() async {
    final db = await database;

    return db.query(
      'expenses',
      orderBy: 'expense_date DESC, expense_time DESC',
    );
  }

  Future<List<Map<String, dynamic>>> searchExpenses(
    String query,
  ) async {
    final db = await database;
    final pattern = '%${query.trim()}%';

    return db.query(
      'expenses',
      where: 'title LIKE ? OR description LIKE ? OR category LIKE ?',
      whereArgs: [pattern, pattern, pattern],
      orderBy: 'expense_date DESC, expense_time DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getRecentExpenses({
    int limit = 5,
  }) async {
    final db = await database;

    return db.query(
      'expenses',
      orderBy: 'expense_date DESC, expense_time DESC',
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> getRecentTransactions() {
    return getRecentExpenses(limit: 5);
  }

  // --------------------------------------------------
  // SPENDING TOTALS
  // --------------------------------------------------

  Future<double> getTodaySpending() async {
    final db = await database;
    final today = _formatDate(DateTime.now());

    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM expenses
      WHERE expense_date = ?
    ''', [today]);

    return (result.first['total'] as num).toDouble();
  }

  Future<double> getWeekSpending() async {
    final db = await database;

    final start = _formatDate(_weekStart(DateTime.now()));
    final end = _formatDate(_weekEnd(DateTime.now()));

    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM expenses
      WHERE expense_date BETWEEN ? AND ?
    ''', [start, end]);

    return (result.first['total'] as num).toDouble();
  }

  Future<double> getMonthSpending() async {
    final db = await database;

    final now = DateTime.now();
    final start = _formatDate(_monthStart(now));
    final end = _formatDate(
      DateTime(now.year, now.month + 1, 0),
    );

    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM expenses
      WHERE expense_date BETWEEN ? AND ?
    ''', [start, end]);

    return (result.first['total'] as num).toDouble();
  }

  // --------------------------------------------------
  // DATE RANGE
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> getExpensesByDateRange(
    String from,
    String to,
  ) async {
    final db = await database;

    return db.rawQuery('''
      SELECT * FROM expenses
      WHERE expense_date BETWEEN ? AND ?
      ORDER BY expense_date DESC, expense_time DESC
    ''', [from, to]);
  }

  // --------------------------------------------------
  // CATEGORY SUMMARIES
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> getTopCategoriesThisMonth({
    String? monthKey,
  }) async {
    final db = await database;

    final key = monthKey ??
        '${DateTime.now().year.toString().padLeft(4, '0')}-'
        '${DateTime.now().month.toString().padLeft(2, '0')}';

    return db.rawQuery('''
      SELECT category, SUM(amount) AS total
      FROM expenses
      WHERE strftime('%Y-%m', expense_date) = ?
      GROUP BY category
      ORDER BY total DESC
    ''', [key]);
  }

  Future<List<Map<String, dynamic>>> getTopCategoriesAllTime() async {
    final db = await database;

    return db.rawQuery('''
      SELECT category, SUM(amount) AS total
      FROM expenses
      GROUP BY category
      ORDER BY total DESC
    ''');
  }

  // --------------------------------------------------
  // AVAILABLE MONTHS
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> getAvailableMonths() async {
    final db = await database;

    return db.rawQuery('''
      SELECT
        strftime('%Y-%m', expense_date) AS month_key,
        SUM(amount) AS total,
        COUNT(*) AS transactions
      FROM expenses
      GROUP BY month_key
      ORDER BY month_key DESC
    ''');
  }

  // --------------------------------------------------
  // WEEKLY CALENDAR DATA
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> _getWeeklyCalendarData({
    required DateTime start,
    required DateTime end,
  }) async {
    final db = await database;

    final startString = _formatDate(start);
    final endString = _formatDate(end);

    final results = await db.rawQuery('''
      SELECT
        date(
          expense_date,
          '-' || strftime('%w', expense_date) || ' days'
        ) AS week_start,
        SUM(amount) AS total,
        COUNT(*) AS transactions
      FROM expenses
      WHERE expense_date BETWEEN ? AND ?
      GROUP BY week_start
    ''', [startString, endString]);

    final recordedWeeks = {
      for (final row in results)
        row['week_start'] as String: row,
    };

    final weeks = <Map<String, dynamic>>[];
    var current = _weekStart(start);

    while (!current.isAfter(end)) {
      final key = _formatDate(current);
      final recorded = recordedWeeks[key];

      weeks.add({
        'week_start': key,
        'total': (recorded?['total'] as num?)?.toDouble() ?? 0.0,
        'transactions':
            (recorded?['transactions'] as num?)?.toInt() ?? 0,
      });

      current = current.add(const Duration(days: 7));
    }

    return weeks;
  }

  Future<List<Map<String, dynamic>>> getWeeklySpending() async {
    final db = await database;

    final firstExpense = await db.rawQuery('''
      SELECT MIN(expense_date) AS first_date
      FROM expenses
    ''');

    final firstDate = firstExpense.first['first_date'];

    if (firstDate == null) return [];

    final start = _weekStart(
      DateTime.parse(firstDate as String),
    );

    final end = _weekStart(DateTime.now());

    final weeks = await _getWeeklyCalendarData(
      start: start,
      end: end,
    );

    return weeks.reversed.toList();
  }

  Future<List<Map<String, dynamic>>> getWeeklySpendingPast12Weeks() async {
    final currentWeek = _weekStart(DateTime.now());
    final start = currentWeek.subtract(
      const Duration(days: 77),
    );

    return _getWeeklyCalendarData(
      start: start,
      end: currentWeek.add(const Duration(days: 6)),
    );
  }

  // --------------------------------------------------
  // WEEKLY REPORT GENERATION
  // --------------------------------------------------

  Future<void> _saveWeeklyReport(
    Database db,
    DateTime weekStart, {
    bool forceRefresh = false,
  }) async {
    final start = _formatDate(weekStart);
    final end = _formatDate(
      weekStart.add(const Duration(days: 6)),
    );

    final existing = await db.query(
      'weekly_reports',
      where: 'week_start = ?',
      whereArgs: [start],
      limit: 1,
    );

    if (existing.isNotEmpty && !forceRefresh) return;

    final totals = await db.rawQuery('''
      SELECT
        COALESCE(SUM(amount), 0) AS total,
        COUNT(*) AS transaction_count
      FROM expenses
      WHERE expense_date BETWEEN ? AND ?
    ''', [start, end]);

    final largest = await db.query(
      'expenses',
      where: 'expense_date BETWEEN ? AND ?',
      whereArgs: [start, end],
      orderBy: 'amount DESC',
      limit: 1,
    );

    final largestExpense =
        largest.isEmpty ? null : largest.first;

    await db.insert(
      'weekly_reports',
      {
        'week_start': start,
        'week_end': end,
        'total': (totals.first['total'] as num).toDouble(),
        'transaction_count':
            (totals.first['transaction_count'] as num).toInt(),
        'largest_expense_id': largestExpense?['id'],
        'largest_title': largestExpense?['title'],
        'largest_category': largestExpense?['category'],
        'largest_amount': largestExpense?['amount'],
        'largest_expense_date': largestExpense?['expense_date'],
        'calculated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await _saveMonthlyInsights(db, weekStart);
    await _saveInsightMessages(db, weekStart);
  }

  Future<void> _saveMonthlyInsights(
    Database db,
    DateTime weekStart,
  ) async {
    final weekEnd = weekStart.add(const Duration(days: 6));

    final months = <String>{};

    var date = _monthStart(weekStart);
    final finalMonth = _monthStart(weekEnd);

    while (!date.isAfter(finalMonth)) {
      months.add(
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}',
      );

      date = DateTime(date.year, date.month + 1, 1);
    }

    final weekKey = _formatDate(weekStart);
    final calculatedAt = DateTime.now().toIso8601String();

    for (final monthKey in months) {
      final monthItems = await db.query(
        'expense_items',
        where: "strftime('%Y-%m', expense_date) = ?",
        whereArgs: [monthKey],
        orderBy: 'amount DESC',
        limit: 3,
      );

      await db.delete(
        'monthly_insights',
        where: 'month_key = ? AND report_week_start = ?',
        whereArgs: [monthKey, weekKey],
      );

      for (var i = 0; i < monthItems.length; i++) {
        final item = monthItems[i];

        await db.insert('monthly_insights', {
          'month_key': monthKey,
          'report_week_start': weekKey,
          'rank': i + 1,
          'expense_id': item['expense_id'],
          'title': item['item_title'],
          'category': item['category'],
          'amount': item['amount'],
          'expense_date': item['expense_date'],
          'calculated_at': calculatedAt,
        });
      }
    }
  }

  Future<void> _saveInsightMessages(
    Database db,
    DateTime weekStart,
  ) async {
    final weekKey = _formatDate(weekStart);
    final weekEnd = _formatDate(
      weekStart.add(const Duration(days: 6)),
    );

    final createdAt = '${weekEnd}T23:59:59';

    final weeklyLargest = await db.query(
      'expenses',
      where: 'expense_date BETWEEN ? AND ?',
      whereArgs: [weekKey, weekEnd],
      orderBy: 'amount DESC',
      limit: 1,
    );

    final allTimeLargest = await db.query(
      'expenses',
      orderBy: 'amount DESC',
      limit: 1,
    );

    final predictedItems = await db.rawQuery('''
      SELECT
        item_title,
        category,
        AVG(amount) AS average_amount,
        COUNT(DISTINCT expense_id) AS purchase_count,
        MAX(expense_date) AS last_purchased
      FROM expense_items
      GROUP BY LOWER(item_title), category
      ORDER BY purchase_count DESC, last_purchased DESC
      LIMIT 1
    ''');

    final messages = <Map<String, dynamic>>[];

    if (weeklyLargest.isNotEmpty) {
      final item = weeklyLargest.first;

      messages.add({
        'message_type': 'weekly_largest',
        'message_text':
            'Largest expense this week: ${item['title']} '
            '(${item['category']}) — KES ${item['amount']}.',
        'item_title': item['title'],
        'category': item['category'],
        'amount': item['amount'],
      });
    }

    if (allTimeLargest.isNotEmpty) {
      final item = allTimeLargest.first;

      messages.add({
        'message_type': 'all_time_largest',
        'message_text':
            'Largest expense recorded: ${item['title']} '
            '(${item['category']}) — KES ${item['amount']}.',
        'item_title': item['title'],
        'category': item['category'],
        'amount': item['amount'],
      });
    }

    if (predictedItems.isNotEmpty) {
      final item = predictedItems.first;
      final average = (item['average_amount'] as num).toDouble();

      messages.add({
        'message_type': 'probable_next_expense',
        'message_text':
            'Possible next purchase: ${item['item_title']} '
            '(${item['category']}), usually around '
            'KES ${average.toStringAsFixed(0)}. '
            'Based on ${item['purchase_count']} recorded purchases.',
        'item_title': item['item_title'],
        'category': item['category'],
        'amount': average,
      });
    }

    for (final message in messages) {
      await db.insert(
        'insight_messages',
        {
          'report_week_start': weekKey,
          'message_type': message['message_type'],
          'message_text': message['message_text'],
          'item_title': message['item_title'],
          'category': message['category'],
          'amount': message['amount'],
          'created_at': createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  // Processes all completed weeks that have not yet been saved.
  // The five most recent transactions remain editable, so their
  // completed weeks are recalculated when necessary.
  Future<void> processCompletedWeeks() async {
    final db = await database;

    final firstExpense = await db.rawQuery('''
      SELECT MIN(expense_date) AS first_date
      FROM expenses
    ''');

    final firstDate = firstExpense.first['first_date'];

    if (firstDate == null) return;

    final firstWeek = _weekStart(
      DateTime.parse(firstDate as String),
    );

    final currentWeek = _weekStart(DateTime.now());
    final lastCompletedWeek = currentWeek.subtract(
      const Duration(days: 7),
    );

    if (lastCompletedWeek.isBefore(firstWeek)) return;

    final recentExpenses = await db.query(
      'expenses',
      columns: ['expense_date'],
      orderBy: 'expense_date DESC, expense_time DESC',
      limit: 5,
    );

    final editableWeeks = recentExpenses
        .map(
          (row) => _formatDate(
            _weekStart(DateTime.parse(row['expense_date'] as String)),
          ),
        )
        .toSet();

    var week = firstWeek;

    while (!week.isAfter(lastCompletedWeek)) {
      final key = _formatDate(week);

      await _saveWeeklyReport(
        db,
        week,
        forceRefresh: editableWeeks.contains(key),
      );

      week = week.add(const Duration(days: 7));
    }
  }

  Future<List<Map<String, dynamic>>> getWeeklyReports() async {
    await processCompletedWeeks();

    final db = await database;

    return db.query(
      'weekly_reports',
      orderBy: 'week_start DESC',
    );
  }

  // --------------------------------------------------
  // AVERAGE WEEKLY SPENDING
  // --------------------------------------------------

  Future<double> getAverageWeeklySpending() async {
    await processCompletedWeeks();

    final db = await database;

    final firstExpense = await db.rawQuery('''
      SELECT MIN(expense_date) AS first_date
      FROM expenses
    ''');

    final firstDate = firstExpense.first['first_date'];

    if (firstDate == null) return 0.0;

    final firstWeek = _weekStart(
      DateTime.parse(firstDate as String),
    );

    final currentWeek = _weekStart(DateTime.now());
    final lastCompletedWeek = currentWeek.subtract(
      const Duration(days: 7),
    );

    if (lastCompletedWeek.isBefore(firstWeek)) return 0.0;

    final reports = await db.query(
      'weekly_reports',
      columns: ['total'],
      where: 'week_start BETWEEN ? AND ?',
      whereArgs: [
        _formatDate(firstWeek),
        _formatDate(lastCompletedWeek),
      ],
    );

    // Include zero-spend weeks in the denominator.
    final numberOfWeeks =
        lastCompletedWeek.difference(firstWeek).inDays ~/ 7 + 1;

    if (numberOfWeeks <= 0) return 0.0;

    final total = reports.fold<double>(
      0.0,
      (sum, row) =>
          sum + ((row['total'] as num?)?.toDouble() ?? 0.0),
    );

    return total / numberOfWeeks;
  }

  // --------------------------------------------------
  // DASHBOARD MESSAGES
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> getLatestMessages() async {
    await processCompletedWeeks();

    final db = await database;

    return db.query(
      'insight_messages',
      orderBy: 'created_at DESC, id DESC',
    );
  }

  // --------------------------------------------------
  // MONTHLY TOP THREE ITEMS
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> getMonthlyTopItems(
    String monthKey,
  ) async {
    await processCompletedWeeks();

    final db = await database;

    final snapshots = await db.rawQuery('''
      SELECT *
      FROM monthly_insights
      WHERE month_key = ?
        AND report_week_start = (
          SELECT MAX(report_week_start)
          FROM monthly_insights
          WHERE month_key = ?
        )
      ORDER BY rank ASC
    ''', [monthKey, monthKey]);

    return snapshots;
  }
}
