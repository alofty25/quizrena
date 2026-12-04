import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/features/game_setup/view_models/game_setup_view_model.dart';

class PlayerNamesSection extends StatefulWidget {
  const PlayerNamesSection({super.key});

  @override
  State<PlayerNamesSection> createState() => _PlayerNamesSectionState();
}

class _PlayerNamesSectionState extends State<PlayerNamesSection> {
  final Map<int, TextEditingController> _controllers = {};

  TextEditingController _controllerFor(PlayerEntry player) {
    return _controllers.putIfAbsent(
      player.id,
      () => TextEditingController(text: player.name),
    );
  }

  void _removePlayer(GameSetupViewModel vm, int id) {
    if (!vm.canRemovePlayer) return;
    vm.removePlayer(id);
    final controller = _controllers.remove(id);
    WidgetsBinding.instance.addPostFrameCallback((_) => controller?.dispose());
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<GameSetupViewModel>();
    final players = vm.players;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < players.length; i++)
          Padding(
            key: ValueKey(players[i].id),
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: TextField(
              controller: _controllerFor(players[i]),
              textCapitalization: TextCapitalization.words,
              textInputAction: i == players.length - 1
                  ? TextInputAction.done
                  : TextInputAction.next,
              inputFormatters: [LengthLimitingTextInputFormatter(15)],
              onChanged: (value) => vm.updatePlayerName(players[i].id, value),
              decoration: InputDecoration(
                labelText: 'Player ${i + 1}',
                prefixIcon: const Icon(Icons.person_outline),
                errorText: vm.playerError(players[i].id),
                suffixIcon: vm.canRemovePlayer
                    ? IconButton(
                        tooltip: 'Remove player',
                        icon: const Icon(Icons.close),
                        onPressed: () => _removePlayer(vm, players[i].id),
                      )
                    : null,
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: vm.canAddPlayer ? vm.addPlayer : null,
            icon: const Icon(Icons.person_add_alt_1),
            label: Text(
              'Add player (${players.length}/${GameSetupViewModel.maxPlayers})',
            ),
          ),
        ),
      ],
    );
  }
}
