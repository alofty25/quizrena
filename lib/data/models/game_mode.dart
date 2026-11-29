import 'package:flutter/material.dart';

// One game mode shown on the Home screen
class GameMode {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;

  const GameMode({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

// Sample data (like the books list in Lab 2)
const List<GameMode> gameModes = [
  GameMode(
    id: 'solo',
    title: 'Solo',
    subtitle: 'Play alone',
    icon: Icons.person,
  ),
  GameMode(
    id: 'pass_play',
    title: 'Pass & Play',
    subtitle: '2-4 players, one phone',
    icon: Icons.groups,
  ),
  GameMode(
    id: 'challenge',
    title: 'Challenge a Friend',
    subtitle: 'Send the same questions',
    icon: Icons.sports_kabaddi,
  ),
  GameMode(
    id: 'pack',
    title: 'Custom Pack',
    subtitle: 'Play your own questions',
    icon: Icons.library_books,
  ),
];
