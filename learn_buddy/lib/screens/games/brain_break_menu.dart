import 'package:flutter/material.dart';
import '../../state/app_settings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/lavender_widgets.dart';
import '../../widgets/fade_slide_in.dart';
import 'math_sprint_game.dart';
import 'memory_match_game.dart';
import 'tic_tac_toe_game.dart';

class BrainBreakMenu extends StatefulWidget {
  const BrainBreakMenu({super.key});

  static Route route() {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => const BrainBreakMenu(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curve = CurvedAnimation(parent: animation, curve: Curves.easeOut);
        return FadeTransition(
          opacity: curve,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curve),
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 300),
    );
  }

  @override
  State<BrainBreakMenu> createState() => _BrainBreakMenuState();
}

class _BrainBreakMenuState extends State<BrainBreakMenu> {
  int? _activeGameIndex;

  void _onBackToGames() {
    setState(() {
      _activeGameIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);
    if (_activeGameIndex != null) {
      final Widget gameWidget = _activeGameIndex == 0
          ? MathSprintGame(onBackToGames: _onBackToGames)
          : _activeGameIndex == 1
              ? MemoryMatchGame(onBackToGames: _onBackToGames)
              : TicTacToeGame(onBackToGames: _onBackToGames);
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _onBackToGames();
        },
        child: gameWidget,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(tr(context, 'brain_break')),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(24),
          children: [
            FadeSlideIn(
              index: 0,
              child: Text(
                tr(context, 'brain_break_heading'),
                style: Theme.of(context).textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            FadeSlideIn(
              index: 1,
              child: Text(
                tr(context, 'brain_break_sub'),
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 32),
            
            FadeSlideIn(
              index: 2,
              child: LavenderCard(
                onTap: () => setState(() => _activeGameIndex = 0),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.calculate_rounded, color: AppColors.primaryAction),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr(context, 'game_math_title'), style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(tr(context, 'game_math_sub'), style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    Icon(Icons.play_arrow_rounded, color: AppColors.primaryAction),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            FadeSlideIn(
              index: 3,
              child: LavenderCard(
                onTap: () => setState(() => _activeGameIndex = 1),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.view_module_rounded, color: AppColors.lavender),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr(context, 'game_memory_title'), style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(tr(context, 'game_memory_sub'), style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    Icon(Icons.play_arrow_rounded, color: AppColors.primaryAction),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            FadeSlideIn(
              index: 4,
              child: LavenderCard(
                onTap: () => setState(() => _activeGameIndex = 2),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.grid_3x3_rounded, color: AppColors.primaryAction),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr(context, 'game_ttt_title'), style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(tr(context, 'game_ttt_sub'), style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    Icon(Icons.play_arrow_rounded, color: AppColors.primaryAction),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
}
}
