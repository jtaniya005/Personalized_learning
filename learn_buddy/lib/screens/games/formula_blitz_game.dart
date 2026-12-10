import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../state/app_settings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_results_overlay.dart';
import '../../widgets/bouncing_button.dart';

class _BlitzItem {
  final String category;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String tip;

  const _BlitzItem({
    required this.category,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.tip,
  });
}

class FormulaBlitzGame extends StatefulWidget {
  final VoidCallback onBackToGames;

  const FormulaBlitzGame({super.key, required this.onBackToGames});

  @override
  State<FormulaBlitzGame> createState() => _FormulaBlitzGameState();
}

class _FormulaBlitzGameState extends State<FormulaBlitzGame> {
  static const _kBestBlitzKey = 'bb_best_blitz';

  static const List<_BlitzItem> _questionBank = [
    _BlitzItem(
      category: 'Physics',
      question: 'Ohm\'s Law relates Voltage (V), Current (I), and Resistance (R) as:',
      options: ['V = I × R', 'V = I / R', 'V = R / I', 'V = I² + R'],
      correctIndex: 0,
      tip: 'At constant temperature, V = IR (SI unit of R is Ohm Ω).',
    ),
    _BlitzItem(
      category: 'Maths',
      question: 'What is the value of tan 45°?',
      options: ['0', '1/2', '1', '√3'],
      correctIndex: 2,
      tip: 'Since sin 45° = cos 45° = 1/√2, tan 45° = 1.',
    ),
    _BlitzItem(
      category: 'Chemistry',
      question: 'Chemical formula of Baking Soda is:',
      options: ['Na₂CO₃', 'NaHCO₃', 'NaOH', 'CaCO₃'],
      correctIndex: 1,
      tip: 'Baking soda is Sodium Hydrogen Carbonate (NaHCO₃).',
    ),
    _BlitzItem(
      category: 'Physics',
      question: 'SI unit of Electric Power is:',
      options: ['Joule', 'Volt', 'Watt', 'Coulomb'],
      correctIndex: 2,
      tip: 'Power P = VI = I²R = V²/R, measured in Watts (J/s).',
    ),
    _BlitzItem(
      category: 'Maths',
      question: 'Sum of interior angles of a triangle is:',
      options: ['90°', '180°', '270°', '360°'],
      correctIndex: 1,
      tip: 'Angle sum property of every Euclidean triangle is 180°.',
    ),
    _BlitzItem(
      category: 'Biology',
      question: 'Which organelle is known as the powerhouse of the cell?',
      options: ['Ribosome', 'Mitochondria', 'Golgi body', 'Lysosome'],
      correctIndex: 1,
      tip: 'Mitochondria synthesize ATP during cellular respiration.',
    ),
    _BlitzItem(
      category: 'Chemistry',
      question: 'Avogadro\'s Number (Nₐ) is approximately:',
      options: ['6.022 × 10²³', '3.0 × 10⁸', '9.8 × 10²', '1.6 × 10⁻¹⁹'],
      correctIndex: 0,
      tip: '1 mole of any substance contains 6.022 × 10²³ particles.',
    ),
    _BlitzItem(
      category: 'Physics',
      question: 'Speed of light in vacuum (c) is:',
      options: ['3 × 10⁶ m/s', '3 × 10⁸ m/s', '3 × 10¹⁰ m/s', '1.5 × 10⁸ m/s'],
      correctIndex: 1,
      tip: 'Electromagnetic waves travel at 3 × 10⁸ m/s in vacuum.',
    ),
    _BlitzItem(
      category: 'Maths',
      question: 'Derivative of eˣ with respect to x is:',
      options: ['x · eˣ⁻¹', 'eˣ', '1/x', 'ln(x)'],
      correctIndex: 1,
      tip: 'eˣ is the unique function equal to its own derivative.',
    ),
    _BlitzItem(
      category: 'Chemistry',
      question: 'Which metal is liquid at room temperature?',
      options: ['Sodium', 'Mercury', 'Aluminium', 'Copper'],
      correctIndex: 1,
      tip: 'Mercury (Hg) is the only metal that is liquid at standard room temperature.',
    ),
    _BlitzItem(
      category: 'GK / India',
      question: 'Which constitutional body supervises banks in India?',
      options: ['RBI', 'ISRO', 'NCERT', 'DRDO'],
      correctIndex: 0,
      tip: 'Reserve Bank of India (RBI) is India\'s central banking authority.',
    ),
    _BlitzItem(
      category: 'Maths',
      question: 'Area of a circle with radius r is:',
      options: ['2πr', 'πr²', 'πd²', '4πr²'],
      correctIndex: 1,
      tip: 'Circumference is 2πr, while area is πr².',
    ),
    _BlitzItem(
      category: 'Physics',
      question: 'Mirror formula connecting f, v, and u is:',
      options: ['1/f = 1/v + 1/u', '1/f = 1/v - 1/u', 'f = u + v', '1/f = u × v'],
      correctIndex: 0,
      tip: 'Mirror formula uses +, whereas thin lens formula uses 1/f = 1/v - 1/u.',
    ),
    _BlitzItem(
      category: 'Biology',
      question: 'Which blood cells help fight infections and provide immunity?',
      options: ['RBCs', 'WBCs', 'Platelets', 'Plasma only'],
      correctIndex: 1,
      tip: 'White Blood Cells (Leucocytes) defend the body against pathogens.',
    ),
    _BlitzItem(
      category: 'Chemistry',
      question: 'The pH of an acidic solution is always:',
      options: ['Equal to 7', 'Less than 7', 'Greater than 7', 'Always 14'],
      correctIndex: 1,
      tip: 'pH < 7 is acidic, pH = 7 is neutral, and pH > 7 is basic.',
    ),
    _BlitzItem(
      category: 'Maths',
      question: 'The quadratic formula for ax² + bx + c = 0 is x = :',
      options: [
        '(-b ± √(b² - 4ac)) / 2a',
        '(b ± √(b² + 4ac)) / 2a',
        '(-b ± √(b² - 2ac)) / a',
        '(-a ± √(b² - 4ac)) / 2b',
      ],
      correctIndex: 0,
      tip: 'Known as Sridharacharya\'s formula for solving quadratic equations.',
    ),
  ];

  final Random _random = Random();
  late List<_BlitzItem> _deck;
  int _index = 0;
  int _score = 0;
  int _bestScore = 0;
  int _streak = 0;
  int _bestStreak = 0;
  int _attempted = 0;
  int _correctCount = 0;
  int _secondsLeft = 45;
  int? _selectedIdx;
  bool _isGameOver = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadBestScore();
    _startRound();
  }

  Future<void> _loadBestScore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() => _bestScore = prefs.getInt(_kBestBlitzKey) ?? 0);
      }
    } catch (_) {}
  }

  Future<void> _saveBestIfHigher() async {
    if (_score <= _bestScore) return;
    _bestScore = _score;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kBestBlitzKey, _bestScore);
    } catch (_) {}
  }

  void _startRound() {
    _timer?.cancel();
    _deck = List<_BlitzItem>.from(_questionBank)..shuffle(_random);
    setState(() {
      _index = 0;
      _score = 0;
      _streak = 0;
      _bestStreak = 0;
      _attempted = 0;
      _correctCount = 0;
      _secondsLeft = 45;
      _selectedIdx = null;
      _isGameOver = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        _saveBestIfHigher();
        setState(() {
          _secondsLeft = 0;
          _isGameOver = true;
        });
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pickOption(int idx) async {
    if (_selectedIdx != null || _isGameOver) return;
    final item = _deck[_index % _deck.length];
    final isCorrect = idx == item.correctIndex;

    setState(() {
      _selectedIdx = idx;
      _attempted++;
      if (isCorrect) {
        _correctCount++;
        _streak++;
        if (_streak > _bestStreak) _bestStreak = _streak;
        final multiplier = _streak >= 5 ? 3 : (_streak >= 3 ? 2 : 1);
        _score += 10 * multiplier;
        HapticFeedback.lightImpact();
      } else {
        _streak = 0;
        HapticFeedback.vibrate();
      }
    });

    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted || _isGameOver) return;
    setState(() {
      _selectedIdx = null;
      _index++;
      if (_index >= _deck.length) {
        _deck.shuffle(_random);
        _index = 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    final item = _deck[_index % _deck.length];
    final multiplier = _streak >= 5 ? 3 : (_streak >= 3 ? 2 : 1);
    final accuracy = _attempted > 0 ? ((_correctCount / _attempted) * 100).round() : 100;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: widget.onBackToGames,
        ),
        title: Text(
          'Formula & GK Blitz',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  children: [
                    // HUD Row: Score, Streak, Timer
                    Row(
                      children: [
                        _hudPill(
                          icon: Icons.bolt_rounded,
                          label: '$_score pts',
                          color: AppColors.primaryText,
                          bg: AppColors.lavenderTint,
                        ),
                        const SizedBox(width: 8),
                        _hudPill(
                          icon: Icons.local_fire_department_rounded,
                          label: 'x$multiplier (${_streak}🔥)',
                          color: AppColors.marigoldDeep,
                          bg: AppColors.creamPeach.withOpacity(0.55),
                        ),
                        const Spacer(),
                        _hudPill(
                          icon: Icons.timer_rounded,
                          label: '${_secondsLeft}s',
                          color: _secondsLeft <= 10 ? AppColors.errorText : AppColors.primaryText,
                          bg: _secondsLeft <= 10 ? AppColors.errorBg : AppColors.paperCard,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _secondsLeft / 45.0,
                        minHeight: 7,
                        color: _secondsLeft <= 10 ? AppColors.errorAction : AppColors.primaryAction,
                        backgroundColor: AppColors.lavenderTint,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Category badge + Question card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.cardBorder),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.lavenderTint,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  item.category.toUpperCase(),
                                  style: GoogleFonts.poppins(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Accuracy $accuracy%',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            item.question,
                            style: GoogleFonts.poppins(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Options
                    for (int i = 0; i < item.options.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: BouncingButton(
                          onTap: () => _pickOption(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: _optionBg(i, item.correctIndex),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _optionBorder(i, item.correctIndex),
                                width: _selectedIdx != null && (i == item.correctIndex || i == _selectedIdx)
                                    ? 1.8
                                    : 1.2,
                              ),
                              boxShadow: AppColors.cardShadow,
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 13,
                                  backgroundColor: AppColors.lavenderTint,
                                  child: Text(
                                    String.fromCharCode(65 + i),
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item.options[i],
                                    style: GoogleFonts.inter(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],

                    if (_selectedIdx != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderTint,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'Quick Fact: ${item.tip}',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_isGameOver)
              GameResultsOverlay(
                title: 'Blitz Complete!',
                score: _score,
                message:
                    '$_correctCount/$_attempted right ($accuracy% accuracy) · Best Streak: $_bestStreak · High Score: $_bestScore',
                onPlayAgain: _startRound,
                onBackToGames: widget.onBackToGames,
              ),
          ],
        ),
      ),
    );
  }

  Color _optionBg(int idx, int correctIdx) {
    if (_selectedIdx == null) return AppColors.paperCard;
    if (idx == correctIdx) return AppColors.successBg;
    if (idx == _selectedIdx) return AppColors.errorBg;
    return AppColors.paperCard;
  }

  Color _optionBorder(int idx, int correctIdx) {
    if (_selectedIdx == null) return AppColors.cardBorder;
    if (idx == correctIdx) return AppColors.successText;
    if (idx == _selectedIdx) return AppColors.errorText;
    return AppColors.cardBorder;
  }

  Widget _hudPill({
    required IconData icon,
    required String label,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.rule),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
