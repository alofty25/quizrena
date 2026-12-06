// Sample data for the layout only (like the books list in Lab 2).
// Real data comes from Firestore and SQLite in later sprints.

const List<Map<String, String>> globalRanking = [
  {'nickname': 'Mona', 'score': '4820'},
  {'nickname': 'Ali', 'score': '4510'},
  {'nickname': 'Sara', 'score': '4390'},
  {'nickname': 'Omar', 'score': '4120'},
  {'nickname': 'Layla', 'score': '3980'},
  {'nickname': 'Youssef', 'score': '3760'},
  {'nickname': 'Nour', 'score': '3540'},
  {'nickname': 'Karim', 'score': '3300'},
];

const List<Map<String, String>> weeklyRanking = [
  {'nickname': 'Sara', 'score': '980'},
  {'nickname': 'Mona', 'score': '940'},
  {'nickname': 'Karim', 'score': '870'},
  {'nickname': 'Layla', 'score': '820'},
  {'nickname': 'Ali', 'score': '760'},
  {'nickname': 'Nour', 'score': '700'},
];

const List<Map<String, String>> sentChallenges = [
  {'name': 'Ali', 'category': 'Science', 'status': 'Waiting'},
  {'name': 'Sara', 'category': 'History', 'status': 'You won'},
  {'name': 'Omar', 'category': 'Sports', 'status': 'You lost'},
];

const List<Map<String, String>> receivedChallenges = [
  {'name': 'Mona', 'category': 'Geography', 'status': 'Play now'},
  {'name': 'Layla', 'category': 'Movies', 'status': 'You won'},
];

const List<Map<String, String>> categoryAccuracy = [
  {'category': 'General Knowledge', 'percent': '82'},
  {'category': 'Science', 'percent': '74'},
  {'category': 'History', 'percent': '61'},
  {'category': 'Sports', 'percent': '55'},
];

const List<Map<String, String>> recentAccuracy = [
  {'match': 'M1', 'percent': '60'},
  {'match': 'M2', 'percent': '70'},
  {'match': 'M3', 'percent': '65'},
  {'match': 'M4', 'percent': '80'},
  {'match': 'M5', 'percent': '90'},
];

const List<Map<String, String>> matchHistory = [
  {'title': 'Solo · Science', 'date': 'Today', 'score': '9/10'},
  {'title': 'Challenge · Ali', 'date': 'Yesterday', 'score': '7/10'},
  {'title': 'Pass & Play · History', 'date': '2 days ago', 'score': '8/10'},
  {'title': 'Solo · Sports', 'date': 'Last week', 'score': '6/10'},
];
