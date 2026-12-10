import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../state/app_settings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_results_overlay.dart';
import '../../widgets/bouncing_button.dart';
import '../../widgets/shake_widget.dart';

class MathSprintGame extends StatefulWidget {
  final VoidCallback onBackToGames;

  const MathSprintGame({super.key, required this.onBackToGames});

  @override
  State<MathSprintGame> createState() => _MathSprintGameState();
}

class _MathSprintGameState extends State<MathSprintGame> with SingleTickerProviderStateMixin {
  static const _kBestMathKey = 'bb_best_math';

  late final AnimationController _timerController;
  final Random _random = Random();

  int _score = 0;
  int _bestScore = 0;
  int _streak = 0;
  int _bestStreak = 0;
  int _attempted = 0;
  int _correctCount = 0;
  String _difficulty = 'medium'; // easy | medium | hard
  int _roundId = 0;
  bool _isGameOver = false;

  late String _question;
  late int _correctAnswer;
  late List<int> _options;
  int? _selectedAnswer;
  bool? _wasCorrect;

  @override
  void initState() {
    super.initState();
    _loadBestScore();
    _generateQuestion();

    _timerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..forward().whenComplete(() {
        if (mounted) {
          _saveBestIfHigher();
          setState(() {
            _isGameOver = true;
          });
        }
      });
  }

  Future<void> _loadBestScore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() => _bestScore = prefs.getInt(_kBestMathKey) ?? 0);
      }
    } catch (_) {}
  }

  Future<void> _saveBestIfHigher() async {
    if (_score <= _bestScore) return;
    _bestScore = _score;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kBestMathKey, _bestScore);
    } catch (_) {}
  }

  @override
  void dispose() {
    _timerController.dispose();
    super.dispose();
  }

  void _generateQuestion() {
    final opCount = _difficulty == 'easy' ? 2 : 3;
    final op = _random.nextInt(opCount); // 0: +, 1: -, 2: *
    int a, b;
    String symbol;
    if (op == 0) {
      final maxVal = _difficulty == 'hard' ? 85 : (_difficulty == 'medium' ? 45 : 20);
      a = _random.nextInt(maxVal) + 8;
      b = _random.nextInt(maxVal) + 7;
      symbol = '+';
      _correctAnswer = a + b;
    } else if (op == 1) {
      final maxA = _difficulty == 'hard' ? 95 : (_difficulty == 'medium' ? 55 : 25);
      a = _random.nextInt(maxA) + 20;
      b = _random.nextInt(min(a - 1, _difficulty == 'hard' ? 45 : 19)) + 1;
      symbol = '-';
      _correctAnswer = a - b;
    } else {
      final maxF = _difficulty == 'hard' ? 16 : 11;
      a = _random.nextInt(maxF) + 3;
      b = _random.nextInt(10) + 2;
      symbol = '×';
      _correctAnswer = a * b;
    }

    _question = '$a $symbol $b';
    _options = [_correctAnswer];

    // Generate 3 unique wrong answers
    while (_options.length < 4) {
      final variance = _random.nextInt(12) - 6;
      final wrongAnswer = _correctAnswer + (variance == 0 ? 2 : variance);
      if (!_options.contains(wrongAnswer) && wrongAnswer > 0) {
        _options.add(wrongAnswer);
      }
    }
    _options.shuffle(_random);
  }

  void _handleAnswer(int selected) async {
    if (_selectedAnswer != null || _isGameOver) return; // Prevent multiple taps

    final currentRound = _roundId;

    setState(() {
      _selectedAnswer = selected;
      _wasCorrect = selected == _correctAnswer;
      _attempted++;
      if (_wasCorrect!) {
        _correctCount++;
        _streak++;
        if (_streak > _bestStreak) _bestStreak = _streak;
        final multiplier = _streak >= 5 ? 3 : (_streak >= 3 ? 2 : 1);
        _score += multiplier;
        HapticFeedback.lightImpact();
      } else {
        _streak = 0;
        HapticFeedback.vibrate();
      }
    });

    await Future.delayed(const Duration(milliseconds: 480));

    if (mounted && !_isGameOver && _roundId == currentRound) {
      setState(() {
        _selectedAnswer = null;
        _wasCorrect = null;
        _generateQuestion();
      });
    }
  }

  void _restartGame({String? newDifficulty}) {
    setState(() {
      if (newDifficulty != null) _difficulty = newDifficulty;
      _roundId++;
      _score = 0;
      _streak = 0;
      _bestStreak = 0;
      _attempted = 0;
      _correctCount = 0;
      _isGameOver = false;
      _selectedAnswer = null;
      _wasCorrect = null;
      _generateQuestion();
    });
    final currentRound = _roundId;
    _timerController.reset();
    _timerController.forward().whenComplete(() {
      if (mounted && _roundId == currentRound) {
        _saveBestIfHigher();
        setState(() {
          _isGameOver = true;
        });
      }
    });
  }

  String _getResultMessage() {
    final acc = _attempted > 0 ? ((_correctCount / _attempted) * 100).round() : 100;
    final stats = 'Accuracy: $acc% · Best Streak: $_bestStreak · Best Score: $_bestScore';
    if (_score >= 25) return 'Human Calculator! $stats';
    if (_score >= 12) return 'Sharp reflexes! $stats';
    return 'Great brain warmup! $stats';
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: widget.onBackToGames,
        ),
        title: Text(tr(context, 'game_math_title')),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top bar: Score and Timer
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.rule),
                      ),
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_score),
                        tween: Tween(begin: 0.8, end: 1.0),
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.elasticOut,
                        builder: (context, val, child) {
                          return Transform.scale(
                            scale: val,
                            child: child,
                          );
                        },
                        child: Text(
                          '${tr(context, 'score_label')}: $_score',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                    ),
                    _AnimatedTimer(controller: _timerController),
                  ],
                ),
                const SizedBox(height: 12),

                // Difficulty selector + Streak Combo pill
                Row(
                  children: [
                    for (final level in ['easy', 'medium', 'hard']) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            level[0].toUpperCase() + level.substring(1),
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _difficulty == level ? Colors.white : AppColors.textDark,
                            ),
                          ),
                          selected: _difficulty == level,
                          selectedColor: AppColors.primaryAction,
                          backgroundColor: AppColors.paperCard,
                          side: BorderSide(color: AppColors.cardBorder),
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) {
                            if (_difficulty != level) {
                              _restartGame(newDifficulty: level);
                            }
                          },
                        ),
                      ),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _streak >= 3
                            ? AppColors.creamPeach.withOpacity(0.75)
                            : AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _streak >= 5
                            ? 'x3 Streak ($_streak)'
                            : (_streak >= 3 ? 'x2 Streak ($_streak)' : 'Streak: $_streak'),
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _streak >= 3 ? AppColors.marigoldDeep : AppColors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // Question
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.2, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Text(
                      _question,
                      key: ValueKey(_question),
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        fontSize: 64,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 64),

                // Options Grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.5,
                  ),
                  itemCount: 4,
                  itemBuilder: (context, index) {
                    final option = _options[index];
                    Color bgColor = AppColors.paperCard;
                    Color textColor = AppColors.ink;
                    bool shouldShake = false;
                    bool isRight = option == _correctAnswer;

                    if (_selectedAnswer != null) {
                      if (isRight) {
                        bgColor = AppColors.successBg;
                        textColor = AppColors.successText;
                      } else if (option == _selectedAnswer) {
                        bgColor = AppColors.errorBg;
                        textColor = AppColors.errorText;
                        shouldShake = true;
                      }
                    }

                    return ShakeWidget(
                      shouldShake: shouldShake,
                      child: BouncingButton(
                        onTap: _selectedAnswer == null ? () => _handleAnswer(option) : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: bgColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: bgColor == AppColors.paperCard ? AppColors.rule : textColor,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.ink.withOpacity(0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                option.toString(),
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  color: textColor,
                                ),
                              ),
                              if (_selectedAnswer != null && isRight)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0, end: 1),
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.elasticOut,
                                    builder: (context, val, child) => Transform.scale(
                                      scale: val,
                                      child: const Icon(Icons.check_circle_rounded, color: AppColors.sage),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
          
          if (_isGameOver)
            GameResultsOverlay(
              score: _score,
              isWin: _score > 0,
              title: _score > 20
                  ? tr(context, 'incredible_speed')
                  : tr(context, 'times_up'),
              message: "You solved $_score questions!\n${_getResultMessage()}",
              onPlayAgain: _restartGame,
              onBackToGames: widget.onBackToGames,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedTimer extends StatelessWidget {
  final AnimationController controller;

  const _AnimatedTimer({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final remaining = (1.0 - controller.value) * 30;
        final isLow = remaining <= 5.0;
        final pulseScale = isLow ? 1.0 + 0.05 * sin(remaining * pi * 2).abs() : 1.0;
        return Transform.scale(
          scale: pulseScale,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: CircularProgressIndicator(
                  value: 1.0 - controller.value,
                  strokeWidth: 4,
                  backgroundColor: AppColors.rule,
                  color: isLow ? AppColors.errorText : AppColors.primaryAction,
                ),
              ),
              Text(
                remaining.ceil().toString(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isLow ? AppColors.errorText : AppColors.ink,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
