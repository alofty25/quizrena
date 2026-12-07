import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_pack.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_card.dart';

// Cards slide in one after another. Later cards get a longer animation,
// which gives the staggered look without any timers.
class PackList extends StatelessWidget {
  const PackList({
    super.key,
    required this.packs,
    required this.onOpen,
    this.selectedId,
    this.emptyMessage = 'No packs yet',
  });

  final List<QuestionPack> packs;
  final ValueChanged<QuestionPack> onOpen;
  final String? selectedId;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (packs.isEmpty) return _EmptyPacks(message: emptyMessage);

    return ListView.builder(
      key: PageStorageKey(emptyMessage),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xxl * 2,
      ),
      itemCount: packs.length,
      itemBuilder: (context, index) {
        final pack = packs[index];
        return TweenAnimationBuilder<double>(
          key: ValueKey(pack.id),
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 350 + 90 * index.clamp(0, 8)),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 40 * (1 - value)),
              child: child,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: PackCard(
              pack: pack,
              selected: pack.id == selectedId,
              onTap: () => onOpen(pack),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyPacks extends StatelessWidget {
  const _EmptyPacks({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_2_outlined, size: 64, color: colors.outline),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
