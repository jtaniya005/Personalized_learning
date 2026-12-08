import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../state/app_settings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/lavender_widgets.dart';
import '../../widgets/fade_slide_in.dart';
import '../../services/learning_api_service.dart';
import 'math_sprint_game.dart';
import 'memory_match_game.dart';
import 'tic_tac_toe_game.dart';

class BrainBreakMenu extends StatefulWidget {
  final bool unlockedFromFocus;
  final int breakMinutes;

  const BrainBreakMenu({
    super.key,
    this.unlockedFromFocus = false,
    this.breakMinutes = 5,
  });

  static Route route({bool unlockedFromFocus = false, int breakMinutes = 5}) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => BrainBreakMenu(
        unlockedFromFocus: unlockedFromFocus,
        breakMinutes: breakMinutes,
      ),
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
  Timer? _breakTimer;
  late int _breakSecondsLeft = widget.breakMinutes * 60;
  bool _bonusClaimed = false;

  @override
  void initState() {
    super.initState();
    if (widget.unlockedFromFocus) {
      _breakTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_breakSecondsLeft <= 1) {
          t.cancel();
          setState(() => _breakSecondsLeft = 0);
        } else {
          setState(() => _breakSecondsLeft--);
        }
      });
    }
  }

  @override
  void dispose() {
    _breakTimer?.cancel();
    super.dispose();
  }

  void _onBackToGames() {
    setState(() {
      _activeGameIndex = null;
    });
    if (!_bonusClaimed) {
      _bonusClaimed = true;
      LearningApiService.logStudySession(
        subject: 'Brain Break',
        topic: 'Cognitive Mini-Game',
        durationMinutes: 5,
        sessionType: 'game',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Great Brain Break! +10 Focus Recharge XP awarded.')),
        );
      }
    }
  }

  String _formatClock(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
                if (widget.unlockedFromFocus) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.deepLavender, AppColors.lavender],
                      ),
<<<<<<< HEAD
                      borderRadius: BorderRadius.circular(18),
=======
                      child: Icon(Icons.calculate_rounded, color: AppColors.primaryText),
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.emoji_events_rounded, color: AppColors.creamPeach, size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Focus Reward Unlocked!',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                _breakSecondsLeft > 0
                                    ? '5-Min Recharge Timer: ${_formatClock(_breakSecondsLeft)} left'
                                    : 'Break finished — ready for your next Focus Session!',
                                style: GoogleFonts.inter(
                                  color: Colors.white.withOpacity(0.92),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
<<<<<<< HEAD
                  ),
                ],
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
                const SizedBox(height: 28),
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
=======
                    Icon(Icons.play_arrow_rounded, color: AppColors.primaryText),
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
                      child: Icon(Icons.view_module_rounded, color: AppColors.primaryText),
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
                    Icon(Icons.play_arrow_rounded, color: AppColors.primaryText),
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
                      child: Icon(Icons.grid_3x3_rounded, color: AppColors.primaryText),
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
                    Icon(Icons.play_arrow_rounded, color: AppColors.primaryText),
                  ],
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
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
