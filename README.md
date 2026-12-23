modo
A clean, glanceable expense tracker for Flutter.

modo turns your spending into a single scrollable dashboard — what you spent today, this week, and this month, how your averages are trending, where your money goes by category, and the biggest expenses you've had lately. Neither clutter nor account setup.

✨ Features
The home screen is one scrollable feed of several cards:

#	Card	What it shows
1	Today · This week · This month	Headline totals for each range. Tap any tile to open a scrollable bottom sheet with the previous 14 days, 12 weeks, or 12 months.
2	Averages	Rolling daily (30d), weekly (12w), and monthly (6mo) averages.
3	Cumulative expenses	All-time total plus your top 4 categories with proportional bars. Tap to see every category with share-of-total percentages.
4	This month	Month-to-date total and the top 4 categories as name — amount.
5	Last 12 weeks	A custom-painted line chart of weekly totals — no chart package required.
6	Highlights	The single biggest expense of the current week and current month. Rolls over automatically each Monday and on the 1st.
Also included

📱 Material 3 theming with a light, card-based layout

🔄 Pull-to-refresh to reload data

🧮 DST-safe date math and a small money() formatter (no intl dependency)

🧩 Zero third-party packages — only the Flutter SDK

🚀 Getting Started
Prerequisites
Flutter SDK 3.10+ (Dart 3, uses super.key)

🗄️ Roadmap — Wiring Up the Database
The UI is already structured for persistence.
