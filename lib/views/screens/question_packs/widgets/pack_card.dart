import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_pack.dart';

// Rounded square with a theme gradient, used as the pack's "cover"
class PackCover extends StatelessWidget {
  const PackCover({super.key, required this.pack, this.size = 56});

  final QuestionPack pack;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = pack.isShared
        ? colors.onTertiaryContainer
        : colors.onPrimaryContainer;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pack.isShared
              ? [colors.tertiaryContainer, colors.primaryContainer]
              : [colors.primaryContainer, colors.tertiaryContainer],
        ),
      ),
      alignment: Alignment.center,
      child: pack.name.trim().isEmpty
          ? Icon(Icons.add, size: size * 0.5, color: foreground)
          : Text(
              pack.name.trim()[0].toUpperCase(),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: foreground,
                fontSize: size * 0.45,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}

class PackCard extends StatelessWidget {
  const PackCard({
    super.key,
    required this.pack,
    required this.onTap,
    this.selected = false,
  });

  final QuestionPack pack;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final count = pack.questions.length;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 2 : 1,
        ),
        color: selected
            ? colors.primaryContainer.withValues(alpha: 0.35)
            : colors.surfaceContainerLow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Row(
              children: [
                PackCover(pack: pack),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pack.name,
                        style: textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Icon(
                            Icons.quiz_outlined,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            count == 1 ? '1 question' : '$count questions',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (pack.isShared) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Icon(
                              Icons.person_outline,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                pack.author!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
