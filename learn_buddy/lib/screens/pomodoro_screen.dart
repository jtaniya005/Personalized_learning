import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../services/learning_api_service.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/three_d_icons.dart';
import 'games/brain_break_menu.dart';

class PomodoroScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialTopic;

  const PomodoroScreen({
    super.key,
    this.initialSubject,
    this.initialTopic,
  });

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen> {
  List<String> _subjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  final List<int> _presetMinutes = [15, 25, 45];

  late String _selectedSubject = widget.initialSubject ?? 'Mathematics';
  int _selectedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _isRunning = false;
  bool _showConfetti = false;
  bool _isLogging = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadStudentSubjects();
  }

  Future<void> _loadStudentSubjects() async {
    final data = await LearningApiService.loadStudentSubjectsAndChapters();
    if (!mounted) return;
    final subs = List<String>.from(data.subjects);
    if (widget.initialSubject != null &&
        widget.initialSubject!.trim().isNotEmpty &&
        !subs.contains(widget.initialSubject!.trim())) {
      subs.insert(0, widget.initialSubject!.trim());
    }
    setState(() {
      _subjects = subs;
      _selectedSubject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
          ? widget.initialSubject!.trim()
          : _subjects.first;
    });
  }

  static const List<String> _focusQuotes = [
    'Deep focus builds board-topper mastery.',
    'One chapter at a time — you are doing great!',
    'Stay distraction-free to unlock your Brain Break reward.',
    'Every focused minute adds XP and grows your streak!',
  ];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _selectPreset(int mins) {
    if (_isRunning) return;
    setState(() {
      _selectedMinutes = mins;
      _remainingSeconds = mins * 60;
    });
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() {
        _isRunning = true;
        _showConfetti = false;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_remainingSeconds <= 1) {
          t.cancel();
          setState(() {
            _remainingSeconds = 0;
            _isRunning = false;
          });
          _onSessionComplete();
        } else {
          setState(() => _remainingSeconds--);
        }
      });
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _remainingSeconds = _selectedMinutes * 60;
      _showConfetti = false;
    });
  }

  Future<void> _completeEarlyAndLog() async {
    _timer?.cancel();
    final elapsedMins = ((_selectedMinutes * 60 - _remainingSeconds) / 60).ceil();
    final minsToLog = elapsedMins > 0 ? elapsedMins : _selectedMinutes;
    setState(() => _isRunning = false);
    await _onSessionComplete(overrideMinutes: minsToLog);
  }

  Future<void> _onSessionComplete({int? overrideMinutes}) async {
    final mins = overrideMinutes ?? _selectedMinutes;
    setState(() {
      _isLogging = true;
      _showConfetti = true;
    });

    final res = await LearningApiService.logStudySession(
      subject: _selectedSubject,
      topic: widget.initialTopic,
      durationMinutes: mins,
      sessionType: 'pomodoro',
    );

    if (!mounted) return;
    setState(() => _isLogging = false);

    final xp = (res?['xp_earned'] as num?)?.toInt() ?? (mins * 2);
    final streak = (res?['streak_days'] as num?)?.toInt() ?? 1;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paperCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppColors.cardBorder),
        ),
        title: Row(
          children: [
            ThreeDIconBadge.trophy(size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Focus Session Complete!',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Logged $mins minutes of $_selectedSubject.',
              style: GoogleFonts.inter(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text('+$xp XP',
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w800, color: AppColors.primaryText)),
                      Text('Earned', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                  Column(
                    children: [
                      Text('$streak Days',
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w800, color: AppColors.marigoldDeep)),
                      Text('Study Streak', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'You unlocked a 5-minute Brain Break reward! Take a quick mini-game recharge.',
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.textMuted),
            onPressed: () {
              Navigator.pop(ctx);
              _resetTimer();
            },
            child: const Text('Stay Here'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _resetTimer();
              Navigator.of(context).push(
                BrainBreakMenu.route(unlockedFromFocus: true, breakMinutes: 5),
              );
            },
            icon: const Icon(Icons.sports_esports_rounded, size: 18),
            label: const Text('Play 5-Min Brain Break'),
          ),
        ],
      ),
    );
  }

  String _formatClock(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    final totalSecs = _selectedMinutes * 60;
    final progress = totalSecs > 0 ? (1.0 - (_remainingSeconds / totalSecs)).clamp(0.0, 1.0) : 0.0;
    final quote = _focusQuotes[(_remainingSeconds ~/ 10) % _focusQuotes.length];

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(
          'Pomodoro Focus Timer',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(22),
            children: [
              // Subject Dropdown
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.paperCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.cardBorder),
                  boxShadow: AppColors.cardShadow,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _subjects.contains(_selectedSubject) ? _selectedSubject : _subjects.first,
                    isExpanded: true,
                    dropdownColor: AppColors.paperCard,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                    items: _subjects
                        .map((s) => DropdownMenuItem(value: s, child: Text('Studying: $s')))
                        .toList(),
                    onChanged: _isRunning
                        ? null
                        : (v) {
                            if (v != null) setState(() => _selectedSubject = v);
                          },
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Duration Presets
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _presetMinutes.map((mins) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: LavenderChoiceChip(
                      label: '$mins min',
                      selected: _selectedMinutes == mins,
                      onTap: () => _selectPreset(mins),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              // Circular Animated Countdown Stage
              LavenderCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                child: Column(
                  children: [
                    Center(
                      child: Container(
                        width: 248,
                        height: 248,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.lavenderSurface,
                          boxShadow: [
                            BoxShadow(
                              color: (_isRunning ? AppColors.primaryAction : AppColors.marigoldDeep)
                                  .withOpacity(0.16),
                              blurRadius: 28,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 14,
                              backgroundColor: AppColors.lavenderTint,
                              color: _isRunning ? AppColors.primaryAction : AppColors.marigoldDeep,
                              strokeCap: StrokeCap.round,
                            ),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatClock(_remainingSeconds),
                                    style: GoogleFonts.poppins(
                                      fontSize: 44,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textDark,
                                      letterSpacing: -0.8,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.lavenderTint,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      _isRunning ? 'FOCUS MODE ON' : 'READY TO FOCUS',
                                      style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                        color: AppColors.primaryText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      quote,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textMuted, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScalePress(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textDark,
                        side: BorderSide(color: AppColors.cardBorder),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _resetTimer,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 14),
                  AnimatedScalePress(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryAction,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _isLogging ? null : _toggleTimer,
                      icon: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      label: Text(
                        _isRunning ? 'Pause' : 'Start Focus',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Complete & Log Session Now
              Center(
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.primaryText),
                  onPressed: _isLogging ? null : _completeEarlyAndLog,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: Text(
                    _isLogging ? 'Saving Session...' : 'Finish Session & Claim XP + Brain Break',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          if (_showConfetti)
            Positioned.fill(
              child: IgnorePointer(child: ConfettiOverlay(isPlaying: _showConfetti)),
            ),
        ],
      ),
    );
  }
}
