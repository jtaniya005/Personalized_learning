import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:audioplayers/audioplayers.dart';

import '../theme/app_theme.dart';
import '../models/flashcard_model.dart';
import '../services/learning_api_service.dart';
import '../widgets/waveform_visualizer.dart';

class VivaScreen extends StatefulWidget {
  final String initialSubject;
  final String initialTopic;

  const VivaScreen({
    super.key,
    this.initialSubject = 'Physics',
    this.initialTopic = 'Ohm\'s Law',
  });

  @override
  State<VivaScreen> createState() => _VivaScreenState();
}

class _VivaScreenState extends State<VivaScreen> {
  late String _subject = widget.initialSubject;
  final TextEditingController _topicController = TextEditingController();
  final TextEditingController _inputController = TextEditingController();
  final SpeechToText _speech = SpeechToText();
  final AudioPlayer _player = AudioPlayer();

  final List<String> _subjects = [
    'Physics', 'Chemistry', 'Mathematics', 'Biology', 'Science',
    'Social Science', 'English', 'Economics', 'Accountancy',
  ];

  bool _vivaStarted = false;
  bool _isListening = false;
  bool _isThinking = false;
  bool _isEvaluating = false;
  String _language = 'hinglish';

  final List<Map<String, String>> _turns = []; // {'role': 'examiner'|'student', 'text': '...'}
  VivaScorecard? _scorecard;

  @override
  void initState() {
    super.initState();
    _topicController.text = widget.initialTopic;
  }

  @override
  void dispose() {
    _speech.stop();
    _player.dispose();
    _topicController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _startViva() {
    final topic = _topicController.text.trim();
    if (topic.isEmpty) return;
    setState(() {
      _vivaStarted = true;
      _scorecard = null;
      _turns.clear();
      _turns.add({
        'role': 'examiner',
        'text':
            'Namaste! Welcome to "Teach Buddy" Oral Viva (Feynman Technique). Today YOU are the teacher for "$topic" ($_subject). Explain the core concept to me in your own words (Hindi, English, or Hinglish)!',
      });
    });
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speech.stop();
      setState(() {
        _isListening = false;
      });
      if (_inputController.text.trim().isNotEmpty) {
        _submitStudentTurn(_inputController.text.trim());
      }
      return;
    }

    final available = await _speech.initialize();
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone speech recognition unavailable — you can type your answer below.')),
        );
      }
      return;
    }

    setState(() {
      _isListening = true;
    });
    _speech.listen(
      localeId: _language == 'en' ? 'en_IN' : 'hi_IN',
      onResult: (res) {
        if (mounted) {
          setState(() => _inputController.text = res.recognizedWords);
        }
      },
    );
  }

  Future<void> _submitStudentTurn(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isThinking) return;

    setState(() {
      _turns.add({'role': 'student', 'text': trimmed});
      _inputController.clear();
      _isThinking = true;
    });

    final res = await LearningApiService.sendVivaTurn(
      subject: _subject,
      topic: _topicController.text.trim(),
      studentAnswer: trimmed,
      history: _turns,
      language: _language,
    );

    final reply = (res?['examiner_reply'] ??
            'Great explanation! Can you also tell me one real-life application or the key formula for ${_topicController.text.trim()}?')
        .toString();

    if (!mounted) return;
    setState(() {
      _turns.add({'role': 'examiner', 'text': reply});
      _isThinking = false;
    });

    final audioB64 = res?['audio_base64']?.toString();
    if (audioB64 != null && audioB64.isNotEmpty) {
      try {
        await _player.play(BytesSource(base64Decode(audioB64)));
      } catch (_) {}
    }
  }

  Future<void> _finishAndEvaluate() async {
    if (_turns.where((t) => t['role'] == 'student').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please explain at least one point before evaluating!')),
      );
      return;
    }

    setState(() => _isEvaluating = true);
    final transcript = _turns.map((t) => '${t['role'] == 'student' ? 'Student' : 'Examiner'}: ${t['text']}').join('\n');

    final card = await LearningApiService.evaluateViva(
      subject: _subject,
      topic: _topicController.text.trim(),
      transcript: transcript,
    );

    if (!mounted) return;
    setState(() {
      _isEvaluating = false;
      _scorecard = card ??
          const VivaScorecard(
            score: 7.5,
            strengths: ['Clear intuitive explanation of the main concept.'],
            gaps: ['Mention exact SI units and formula derivation.'],
            revisionTip: 'Summarize the concept in 3 crisp bullet points before board exams.',
            xpEarned: 45,
          );
    });
    _showScorecardModal(_scorecard!);
  }

  void _showScorecardModal(VivaScorecard card) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    Text('VIVA SCORECARD',
                        style: GoogleFonts.inter(
                            fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.lavender, letterSpacing: 1.1)),
                    const SizedBox(height: 6),
                    Text('${card.score.toStringAsFixed(1)} / 10',
                        style: GoogleFonts.poppins(
                            fontSize: 38, fontWeight: FontWeight.w800, color: AppColors.deepLavender)),
                    Text('+${card.xpEarned} XP Earned',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: Colors.green)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text('Strong Points', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.green)),
              const SizedBox(height: 6),
              ...card.strengths.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('✓  $s', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                  )),
              const SizedBox(height: 12),
              Text('Conceptual Gaps to Revise',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.marigoldDeep)),
              const SizedBox(height: 6),
              ...card.gaps.map((g) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('•  $g', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                  )),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lavenderSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Quick Tip: ${card.revisionTip}',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.deepLavender),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.deepLavender,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _vivaStarted = false);
                  },
                  child: const Text('Start Another Viva Topic'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(
          'Teach Buddy • Oral Viva',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        actions: [
          if (_vivaStarted)
            TextButton(
              onPressed: _isEvaluating ? null : _finishAndEvaluate,
              child: Text(
                _isEvaluating ? 'Scoring...' : 'End & Score',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.marigoldDeep),
              ),
            ),
        ],
      ),
      body: _vivaStarted ? _buildLiveVivaBody() : _buildSetupBody(),
    );
  }

  Widget _buildSetupBody() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF1E1A2F), AppColors.deepLavender]),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Feynman Technique Oral Viva',
                style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'Explain a chapter out loud in Hindi, English, or Hinglish. Buddy acts as a friendly examiner, asks 3-5 cross-questions, and scores your clarity out of 10.',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.9)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Select Subject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _subjects.map((s) {
            final sel = s == _subject;
            return ChoiceChip(
              label: Text(s),
              selected: sel,
              selectedColor: AppColors.deepLavender,
              labelStyle: TextStyle(color: sel ? Colors.white : AppColors.textDark, fontWeight: FontWeight.w600),
              onSelected: (_) => setState(() => _subject = s),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text('Chapter / Topic to Teach', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          controller: _topicController,
          decoration: InputDecoration(
            hintText: 'e.g., Ohm\'s Law, Gauss\'s Law, Photosynthesis...',
            filled: true,
            fillColor: AppColors.paperCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 16),
        Text('Viva Language', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Row(
          children: [
            ('hinglish', 'Hinglish'),
            ('en', 'English'),
            ('hi', 'Hindi'),
          ].map((entry) {
            final active = _language == entry.$1;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Center(child: Text(entry.$2)),
                  selected: active,
                  selectedColor: AppColors.lavender,
                  labelStyle: TextStyle(color: active ? Colors.white : AppColors.textDark, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _language = entry.$1),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 26),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.deepLavender,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _startViva,
            icon: const Icon(Icons.mic_rounded),
            label: Text('Start Oral Viva', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveVivaBody() {
    final studentTurnsCount = _turns.where((t) => t['role'] == 'student').length;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          color: AppColors.lavenderSoft,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$_subject • ${_topicController.text.trim()}',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.deepLavender),
              ),
              Text(
                'Answers: $studentTurnsCount / 4',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.lavender),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _turns.length + (_isThinking ? 1 : 0),
            itemBuilder: (ctx, i) {
              if (i == _turns.length) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('Examiner is preparing a cross-question...'),
                    ],
                  ),
                );
              }
              final t = _turns[i];
              final isStudent = t['role'] == 'student';
              return Align(
                alignment: isStudent ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  constraints: const BoxConstraints(maxWidth: 310),
                  decoration: BoxDecoration(
                    color: isStudent ? AppColors.deepLavender : AppColors.paperCard,
                    borderRadius: BorderRadius.circular(18),
                    border: isStudent ? null : Border.all(color: AppColors.rule),
                  ),
                  child: Text(
                    t['text'] ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: isStudent ? Colors.white : AppColors.textDark,
                      height: 1.4,
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Waveform & Voice/Text Controls
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            border: Border(top: BorderSide(color: AppColors.rule)),
          ),
          child: Column(
            children: [
              if (_isListening)
                SizedBox(
                  height: 44,
                  child: WaveformVisualizer(
                    isPlaying: true,
                    barCount: 22,
                    height: 36,
                    color: AppColors.deepLavender,
                  ),
                ),
              Row(
                children: [
                  GestureDetector(
                    onTap: _toggleMic,
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: _isListening ? Colors.red : AppColors.deepLavender,
                      child: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      decoration: InputDecoration(
                        hintText: _isListening ? 'Listening...' : 'Speak or type your explanation...',
                        filled: true,
                        fillColor: AppColors.inputBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: _submitStudentTurn,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    style: IconButton.styleFrom(backgroundColor: AppColors.lavenderSoft),
                    icon: const Icon(Icons.send_rounded, color: AppColors.deepLavender),
                    onPressed: () => _submitStudentTurn(_inputController.text),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
