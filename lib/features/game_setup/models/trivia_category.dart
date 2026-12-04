import 'package:flutter/material.dart';

class TriviaCategory {
  const TriviaCategory({
    required this.id,
    required this.name,
    required this.icon,
  });

  final int? id;
  final String name;
  final IconData icon;
}
