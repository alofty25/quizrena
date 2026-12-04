enum Difficulty {
  any('Any', null),
  easy('Easy', 'easy'),
  medium('Medium', 'medium'),
  hard('Hard', 'hard');

  const Difficulty(this.label, this.apiValue);

  final String label;
  final String? apiValue;
}
