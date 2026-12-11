import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../state/app_settings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/lavender_widgets.dart';
import '../../widgets/fade_slide_in.dart';
import '../../widgets/three_d_icons.dart';
import '../../services/learning_api_service.dart';
import 'math_sprint_game.dart';
import 'memory_match_game.dart';
import 'tic_tac_toe_game.dart';
import 'formula_blitz_game.dart';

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

  int _bestMathScore = 0;
  int _bestBlitzScore = 0;
  int _bestMemoryMoves = 0;
  int _tttWins = 0;

  @override
  void initState() {
    super.initState();
    _loadArcadeStats();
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

  Future<void> _loadArcadeStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _bestMathScore = prefs.getInt('bb_best_math') ?? 0;
        _bestBlitzScore = prefs.getInt('bb_best_blitz') ?? 0;
        _bestMemoryMoves = prefs.getInt('bb_best_memory') ?? 0;
        _tttWins = prefs.getInt('bb_best_ttt_wins') ?? 0;
      });
    } catch (_) {}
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
    _loadArcadeStats();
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

  Widget _buildGameCard({
    required int fadeIndex,
    required int gameIndex,
    required IconData icon,
    required Color baseColor,
    required String title,
    required String subtitle,
    required List<String> tags,
    required String bestLabel,
    required String xpBadge,
  }) {
    return FadeSlideIn(
      index: fadeIndex,
      child: LavenderCard(
        onTap: () => setState(() => _activeGameIndex = gameIndex),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ThreeDIconBadge(
                  icon: icon,
                  baseColor: baseColor,
                  size: 48,
                  iconSize: 24,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.lavenderTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              xpBadge,
                              style: GoogleFonts.poppins(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.play_arrow_rounded, color: AppColors.primaryAction),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...tags.map(
                  (t) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.rule),
                    ),
                    child: Text(
                      t,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: AppColors.creamPeach.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    bestLabel,
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.marigoldDeep,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);
    if (_activeGameIndex != null) {
      final Widget gameWidget = _activeGameIndex == 0
          ? MathSprintGame(onBackToGames: _onBackToGames)
          : _activeGameIndex == 1
              ? FormulaBlitzGame(onBackToGames: _onBackToGames)
              : _activeGameIndex == 2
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
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.unlockedFromFocus) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.deepLavender, AppColors.lavender],
                      ),
                      borderRadius: BorderRadius.circular(18),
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
                  ),
                ],
                FadeSlideIn(
                  index: 0,
                  child: Column(
                    children: [
                      ThreeDIconBadge.gamepad(size: 54),
                      const SizedBox(height: 12),
                      Text(
                        tr(context, 'brain_break_heading'),
                        style: Theme.of(context).textTheme.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                FadeSlideIn(
                  index: 1,
                  child: Text(
                    'Recharge your mind between chapters with timed speed sprints, formula blitz, memory recall & strategy.',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 22),

                _buildGameCard(
                  fadeIndex: 2,
                  gameIndex: 0,
                  icon: Icons.calculate_rounded,
                  baseColor: AppColors.primaryAction,
                  title: 'Quick Math Sprint',
                  subtitle: 'Beat the 30-second clock with Easy/Medium/Hard arithmetic & combo streak multipliers.',
                  tags: const ['30s Sprint', 'Easy · Med · Hard', 'Combo x3'],
                  bestLabel: 'Best: $_bestMathScore pts',
                  xpBadge: '+15 XP',
                ),
                const SizedBox(height: 14),

                _buildGameCard(
                  fadeIndex: 3,
                  gameIndex: 1,
                  icon: Icons.bolt_rounded,
                  baseColor: const Color(0xFFF59E0B),
                  title: 'Formula & GK Blitz',
                  subtitle: '45-second rapid-fire Class 10/12 Physics, Chemistry, Maths, Bio & GK quiz with instant tips.',
                  tags: const ['45s Blitz', 'Instant Tips', 'Streak Bonus'],
                  bestLabel: 'Best: $_bestBlitzScore pts',
                  xpBadge: '+20 XP',
                ),
                const SizedBox(height: 14),

                _buildGameCard(
                  fadeIndex: 4,
                  gameIndex: 2,
                  icon: Icons.view_module_rounded,
                  baseColor: AppColors.lavender,
                  title: 'Memory Match',
                  subtitle: 'Flip and pair 16 subject tiles in the fewest moves to sharpen visual recall.',
                  tags: const ['4×4 Grid', 'Move Counter', 'Focus Boost'],
                  bestLabel: _bestMemoryMoves > 0 ? 'Best: $_bestMemoryMoves moves' : 'Best: --',
                  xpBadge: '+15 XP',
                ),
                const SizedBox(height: 14),

                _buildGameCard(
                  fadeIndex: 5,
                  gameIndex: 3,
                  icon: Icons.grid_3x3_rounded,
                  baseColor: const Color(0xFF10B981),
                  title: 'Tic-Tac-Toe vs Learn Buddy Mentor',
                  subtitle: 'Outsmart Learn Buddy Mentor in a crisp tactical 3×3 board duel.',
                  tags: const ['Smart AI', 'Tactical', 'Quick Round'],
                  bestLabel: 'Wins: $_tttWins',
                  xpBadge: '+10 XP',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
