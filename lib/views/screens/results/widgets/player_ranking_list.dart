import 'dart:async';

import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/widgets/blazing_border.dart';

// Cards slide up in play order, then swap places one pair at a time
// until they match the final ranking.
class PlayerRankingList extends StatefulWidget {
  const PlayerRankingList({
    super.key,
    required this.players,
    this.onWinnerRevealed,
  });

  final List<PlayerScore> players;
  final VoidCallback? onWinnerRevealed;

  static const double rowHeight = 64;

  @override
  State<PlayerRankingList> createState() => _PlayerRankingListState();
}

class _PlayerRankingListState extends State<PlayerRankingList>
    with SingleTickerProviderStateMixin {
  static const double _rowGap = AppSpacing.sm;
  static const Duration _swapDuration = Duration(milliseconds: 450);
  static const Duration _swapPause = Duration(milliseconds: 650);

  late final AnimationController _entrance;
  late List<int> _order;
  Timer? _swapTimer;
  bool _sorted = false;

  List<PlayerScore> get _players => widget.players;

  @override
  void initState() {
    super.initState();
    _order = List.generate(_players.length, (i) => i);
    _entrance = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 400 + 150 * _players.length),
    );
    _entrance.forward().whenComplete(_startSwapping);
  }

  @override
  void dispose() {
    _swapTimer?.cancel();
    _entrance.dispose();
    super.dispose();
  }

  void _startSwapping() {
    if (!mounted) return;
    _swapTimer = Timer.periodic(_swapPause, (_) => _swapNext());
  }

  void _swapNext() {
    for (var slot = 0; slot < _order.length - 1; slot++) {
      final upper = _players[_order[slot]];
      final lower = _players[_order[slot + 1]];
      if (lower.score > upper.score) {
        setState(() {
          final player = _order[slot];
          _order[slot] = _order[slot + 1];
          _order[slot + 1] = player;
        });
        return;
      }
    }
    _swapTimer?.cancel();
    setState(() => _sorted = true);
    widget.onWinnerRevealed?.call();
  }

  int _rankOf(PlayerScore player) =>
      1 + _players.where((other) => other.score > player.score).length;

  Animation<Offset> _slideFor(int index) {
    final start = index * 0.15;
    return Tween(begin: const Offset(0, 3), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _entrance,
        curve: Interval(start, (start + 0.55).clamp(0, 1)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const rowExtent = PlayerRankingList.rowHeight + _rowGap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ranking', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: rowExtent * _players.length - _rowGap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < _players.length; i++)
                AnimatedPositioned(
                  key: ValueKey(i),
                  duration: _swapDuration,
                  curve: Curves.easeInOutCubic,
                  top: _order.indexOf(i) * rowExtent,
                  left: 0,
                  right: 0,
                  height: PlayerRankingList.rowHeight,
                  child: SlideTransition(
                    position: _slideFor(i),
                    child: FadeTransition(
                      opacity: _entrance,
                      child: _PlayerCard(
                        player: _players[i],
                        rank: _sorted ? _rankOf(_players[i]) : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.player, required this.rank});

  final PlayerScore player;

  // Null while the cards are still being sorted
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final semantic = Theme.of(context).extension<QuizSemanticColors>()!;
    final isWinner = rank == 1;
    final foreground = isWinner
        ? colors.onSecondaryContainer
        : colors.onSurface;

    return AnimatedScale(
      scale: isWinner ? 1.03 : 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: BlazingBorder(
        active: isWinner,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          padding: AppSpacing.horizontal(AppSpacing.md),
          decoration: BoxDecoration(
            color: isWinner
                ? semantic.streakHighlight
                : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: colors.surface,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: rank == null
                      ? Icon(
                          Icons.person,
                          key: const ValueKey('person'),
                          color: colors.onSurfaceVariant,
                        )
                      : Text(
                          '$rank',
                          key: const ValueKey('rank'),
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  player.name,
                  style: textTheme.titleMedium?.copyWith(color: foreground),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isWinner) ...[
                Icon(Icons.emoji_events, color: foreground),
                const SizedBox(width: AppSpacing.sm),
              ],
              Text(
                '${player.score}',
                style: textTheme.titleMedium?.copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
