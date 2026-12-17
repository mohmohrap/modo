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

    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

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
  }

  Future<int> addExpense(Map<String, dynamic> data) async {
    final db = await database;
    return db.insert('expenses', data);
  }

  Future<int> updateExpense(int id, Map<String, dynamic> data) async {
    final db = await database;
    return db.update('expenses', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearExpenses() async {
    final db = await database;
    return db.delete('expenses');
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    return db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getAllExpenses() async {
    final db = await database;
    return db.query(
      'expenses',
      orderBy: 'expense_date DESC, expense_time DESC',
    );
  }

  Future<List<Map<String, dynamic>>> searchExpenses(String query) async {
    final db = await database;
    final pattern = '%${query.trim()}%';

    return db.query(
      'expenses',
      where: 'title LIKE ? OR description LIKE ? OR category LIKE ?',
      whereArgs: [pattern, pattern, pattern],
      orderBy: 'expense_date DESC, expense_time DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getRecentExpenses({int limit = 5}) async {
    final db = await database;
    return db.query(
      'expenses',
      orderBy: 'expense_date DESC, expense_time DESC',
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> getRecentTransactions() async {
    return getRecentExpenses(limit: 5);
  }

  Future<double> getTodaySpending() async {
    final db = await database;
    final res = await db.rawQuery(
      "SELECT SUM(amount) as total FROM expenses WHERE expense_date = date('now')",
    );
    return (res.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<double> getWeekSpending() async {
    final db = await database;
    final res = await db.rawQuery(
      "SELECT SUM(amount) as total FROM expenses WHERE expense_date >= date('now', 'weekday 0', '-7 days')",
    );
    return (res.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<double> getAverageDailySpending() async {
    final db = await database;
    final res = await db.rawQuery('''
    SELECT
      SUM(amount) AS total,
      MIN(expense_date) AS first_date
    FROM expenses
  ''');
    final total = (res.first['total'] as num?)?.toDouble() ?? 0.0;
    final firstDate = res.first['first_date'] as String?;
    if (total == 0 || firstDate == null) return 0.0;

    final span = await db.rawQuery(
      '''
    SELECT (julianday('now') - julianday(?)) + 1 AS days
  ''',
      [firstDate],
    );
    var days = (span.first['days'] as num?)?.toDouble() ?? 1.0;
    if (days < 1) days = 1;
    return total / days;
  }
  // Future<double> getAverageWeeklySpending() async {
  //   final db = await database;
  //   final res = await db.rawQuery('''
  //   SELECT AVG(week_total) AS avg_week FROM (
  //     SELECT SUM(amount) AS week_total
  //     FROM expenses
  //     GROUP BY date(
  //       expense_date,
  //       '-' || strftime('%w', expense_date) || ' days'
  //     )
  //   )
  // ''');
  //   return (res.first['avg_week'] as num?)?.toDouble() ?? 0.0;
  // }

  Future<double> getAverageWeeklySpending() async {
    final db = await database;
    final res = await db.rawQuery('''
    SELECT
      SUM(amount) AS total,
      MIN(expense_date) AS first_date
    FROM expenses
  ''');
    final total = (res.first['total'] as num?)?.toDouble() ?? 0.0;
    final firstDate = res.first['first_date'] as String?;
    if (total == 0 || firstDate == null) return 0.0;

    final span = await db.rawQuery(
      '''
    SELECT (julianday('now') - julianday(?)) / 7.0 AS weeks
  ''',
      [firstDate],
    );
    var weeks = (span.first['weeks'] as num?)?.toDouble() ?? 1.0;
    if (weeks < 1) weeks = 1;
    return total / weeks;
  }

  Future<double> getAverageMonthlySpending() async {
    final db = await database;
    final res = await db.rawQuery('''
    SELECT
      SUM(amount) AS total,
      MIN(expense_date) AS first_date
    FROM expenses
  ''');
    final total = (res.first['total'] as num?)?.toDouble() ?? 0.0;
    final firstDate = res.first['first_date'] as String?;
    if (total == 0 || firstDate == null) return 0.0;

    final span = await db.rawQuery(
      '''
    SELECT (
    (CAST(strftime('%Y', 'now') AS INTEGER) - CAST(strftime('%Y', ?) AS INTEGER)) * 12
    + (CAST(strftime('%m', 'now') AS INTEGER) - CAST(strftime('%m', ?) AS INTEGER))
    + 1
    ) AS months
  ''',
      [firstDate, firstDate],
    );
    var months = (span.first['months'] as num?)?.toDouble() ?? 1.0;
    if (months < 1) months = 1;
    return total / months;
  }

  Future<double> getMonthSpending() async {
    final db = await database;
    final res = await db.rawQuery(
      "SELECT SUM(amount) as total FROM expenses WHERE strftime('%Y-%m', expense_date) = strftime('%Y-%m', 'now')",
    );
    return (res.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<List<Map<String, dynamic>>> getExpensesByDateRange(
    String from,
    String to,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT * FROM expenses
      WHERE expense_date BETWEEN ? AND ?
      ORDER BY expense_date DESC, expense_time DESC
    ''',
      [from, to],
    );
  }

  // Future<List<Map<String, dynamic>>> getWeeklySpendingPast12Weeks() async {
  //   final db = await database;
  //   return db.rawQuery('''
  //     SELECT
  //     date(expense_date, 'weekday 0', '-6 days') AS week_start,
  //     SUM(amount) AS total
  //     FROM expenses
  //     WHERE expense_date >= date('now', '-84 days')
  //     GROUP BY week_start
  //     ORDER BY week_start DESC
  //   ''');
  // }

  Future<List<Map<String, dynamic>>> getTopCategoriesThisMonth() async {
    final db = await database;
    return db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM expenses
      WHERE strftime('%Y-%m', expense_date) = strftime('%Y-%m', 'now')
      GROUP BY category
      ORDER BY total DESC
    ''');
  }

  Future<List<Map<String, dynamic>>> getTopCategoriesAllTime() async {
    final db = await database;
    return db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM expenses
      GROUP BY category
      ORDER BY total DESC
    ''');
  }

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

  Future<List<Map<String, dynamic>>> getWeeklySpending() async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      date(
        expense_date,
        '-' || strftime('%w', expense_date) || ' days'
      ) AS week_start,
      SUM(amount) AS total,
      COUNT(*) AS transactions
    FROM expenses
    GROUP BY week_start
    ORDER BY week_start DESC
  ''');
  }

  Future<List<Map<String, dynamic>>> getWeeklySpendingPast12Weeks() async {
    final weeks = await getWeeklySpending();

    return weeks.take(12).toList().reversed.toList();
  }
  // ---- span helpers (mirror daily/weekly/monthly divisors) ----

  Future<double> _daysSpan() async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT MIN(expense_date) AS first_date FROM expenses',
    );
    final first = res.first['first_date'] as String?;
    if (first == null) return 1.0;
    final s = await db.rawQuery(
      "SELECT (julianday('now') - julianday(?)) + 1 AS days",
      [first],
    );
    final d = (s.first['days'] as num?)?.toDouble() ?? 1.0;
    return d < 1 ? 1.0 : d;
  }

  Future<double> _weeksSpan() async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT MIN(expense_date) AS first_date FROM expenses',
    );
    final first = res.first['first_date'] as String?;
    if (first == null) return 1.0;
    final s = await db.rawQuery(
      "SELECT (julianday('now') - julianday(?)) / 7.0 AS weeks",
      [first],
    );
    final w = (s.first['weeks'] as num?)?.toDouble() ?? 1.0;
    return w < 1 ? 1.0 : w;
  }

  Future<double> _monthsSpan() async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT MIN(expense_date) AS first_date FROM expenses',
    );
    final first = res.first['first_date'] as String?;
    if (first == null) return 1.0;
    final s = await db.rawQuery(
      '''
    SELECT (
      (CAST(strftime('%Y', 'now') AS INTEGER) - CAST(strftime('%Y', ?) AS INTEGER)) * 12
      + (CAST(strftime('%m', 'now') AS INTEGER) - CAST(strftime('%m', ?) AS INTEGER))
      + 1
    ) AS months
  ''',
      [first, first],
    );
    final m = (s.first['months'] as num?)?.toDouble() ?? 1.0;
    return m < 1 ? 1.0 : m;
  }

  // ---- per-category averages ----

  Future<List<Map<String, dynamic>>> _categorySums() async {
    final db = await database;
    return db.rawQuery('''
    SELECT category, SUM(amount) AS total
    FROM expenses
    GROUP BY category
    ORDER BY total DESC
  ''');
  }

  List<Map<String, dynamic>> _divide(
    List<Map<String, dynamic>> rows,
    double divisor,
  ) {
    final d = divisor < 1 ? 1.0 : divisor;
    return rows
        .map(
          (r) => {
            'category': r['category'],
            'total': ((r['total'] as num?)?.toDouble() ?? 0.0) / d,
          },
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> getCategoryDailyAverages() async {
    final rows = await _categorySums();
    if (rows.isEmpty) return [];
    return _divide(rows, await _daysSpan());
  }

  Future<List<Map<String, dynamic>>> getCategoryWeeklyAverages() async {
    final rows = await _categorySums();
    if (rows.isEmpty) return [];
    return _divide(rows, await _weeksSpan());
  }

  Future<List<Map<String, dynamic>>> getCategoryMonthlyAverages() async {
    final rows = await _categorySums();
    if (rows.isEmpty) return [];
    return _divide(rows, await _monthsSpan());
  }

  Future<List<Map<String, dynamic>>> getCategoryAverages() async {
    final daily = await getCategoryDailyAverages();
    final weekly = await getCategoryWeeklyAverages();
    final monthly = await getCategoryMonthlyAverages();

    final Map<String, Map<String, dynamic>> averagesMap = {};

    for (var row in daily) {
      averagesMap[row['category']] = {
        'category': row['category'],
        'daily': row['total'],
        'weekly': 0.0,
        'monthly': 0.0,
      };
    }

    for (var row in weekly) {
      if (averagesMap.containsKey(row['category'])) {
        averagesMap[row['category']]!['weekly'] = row['total'];
      } else {
        averagesMap[row['category']] = {
          'category': row['category'],
          'daily': 0.0,
          'weekly': row['total'],
          'monthly': 0.0,
        };
      }
    }

    for (var row in monthly) {
      if (averagesMap.containsKey(row['category'])) {
        averagesMap[row['category']]!['monthly'] = row['total'];
      } else {
        averagesMap[row['category']] = {
          'category': row['category'],
          'daily': 0.0,
          'weekly': 0.0,
          'monthly': row['total'],
        };
      }
    }

    return averagesMap.values.toList();
  }
}
