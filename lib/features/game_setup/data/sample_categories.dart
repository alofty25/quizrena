import 'package:flutter/material.dart';
import 'package:quizrena/features/game_setup/models/trivia_category.dart';

const List<TriviaCategory> sampleCategories = [
  TriviaCategory(id: null, name: 'Any Category', icon: Icons.shuffle),
  TriviaCategory(
    id: 9,
    name: 'General Knowledge',
    icon: Icons.lightbulb_outline,
  ),
  TriviaCategory(
    id: 17,
    name: 'Science & Nature',
    icon: Icons.science_outlined,
  ),
  TriviaCategory(id: 18, name: 'Computers', icon: Icons.computer),
  TriviaCategory(id: 21, name: 'Sports', icon: Icons.sports_soccer),
  TriviaCategory(id: 22, name: 'Geography', icon: Icons.public),
  TriviaCategory(id: 23, name: 'History', icon: Icons.history_edu),
  TriviaCategory(id: 11, name: 'Film', icon: Icons.movie_outlined),
  TriviaCategory(id: 12, name: 'Music', icon: Icons.music_note),
  TriviaCategory(
    id: 15,
    name: 'Video Games',
    icon: Icons.sports_esports_outlined,
  ),
  TriviaCategory(id: 25, name: 'Art', icon: Icons.palette_outlined),
];
