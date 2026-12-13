import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/game_mode.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart' as setup;
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';

const Map<String, setup.GameMode> _setupModes = {
  'solo': setup.GameMode.solo,
  'pass_play': setup.GameMode.passAndPlay,
  'challenge': setup.GameMode.challengeFriend,
  'pack': setup.GameMode.customPack,
};

class GameModeCard extends StatelessWidget {
  const GameModeCard({super.key, required this.mode, this.onReturn});

  final GameMode mode;

  /// Called when the player comes back to Home, so it can refresh.
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final setup.GameMode setupMode =
        _setupModes[mode.id] ?? setup.GameMode.solo;

    return Card(
      child: InkWell(
        onTap: () async {
          await RouteGuards.navigateGuarded(
            context,
            AppRoutes.gameSetup,
            arguments: GameSetupRouteArgs(mode: setupMode),
            featureName: mode.title,
            fallbackBuilder: (_) => GameSetupScreen(mode: setupMode),
          );
          onReturn?.call();
        },
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(mode.icon, size: 40, color: colors.primary),
              const SizedBox(height: AppSpacing.sm),
              Text(
                mode.title,
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              Text(
                mode.subtitle,
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
