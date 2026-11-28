import 'package:flutter/foundation.dart';

/// A trivia category from the Open Trivia Database.
///
/// Categories come from `https://opentdb.com/api_category.php` as plain
/// UTF-8 strings (no Base64, unlike questions). Mirrors the SQLite
/// `categories` table: `id INTEGER PRIMARY KEY, name TEXT`.
@immutable
class Category {
  const Category({required this.id, required this.name});

  /// OpenTDB category id (also the SQLite primary key).
  final int id;

  /// Display name, e.g. `General Knowledge` or `Entertainment: Television`.
  final String name;

  /// Parses one item of the `trivia_categories` list from OpenTDB:
  /// `{"id": 9, "name": "General Knowledge"}`.
  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
    );
  }

  /// Row for the SQLite `categories` table.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{'id': id, 'name': name};
  }

  /// Rebuilds a [Category] from a SQLite `categories` row.
  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: (map['id'] as num).toInt(),
      name: map['name'] as String,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Category && other.id == id && other.name == name;
  }

  @override
  int get hashCode => Object.hash(id, name);
}
