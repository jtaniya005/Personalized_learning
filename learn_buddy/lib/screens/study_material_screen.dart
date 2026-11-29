import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../services/auth_service.dart';

class StudyMaterialScreen extends StatefulWidget {
  const StudyMaterialScreen({super.key});

  @override
  State<StudyMaterialScreen> createState() => _StudyMaterialScreenState();
}

class _StudyMaterialScreenState extends State<StudyMaterialScreen> {
  int selectedPeriod = 0; // 0: This Week, 1: This Month, 2: Overall
  List<dynamic> _careerRecs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await AuthService.getProfile();
    if (profile != null && mounted) {
      setState(() {
        _careerRecs = (profile['career_recommendations'] as List?) ?? [];
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showCareerDetails() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1020),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: CyberpunkColors.neonPurple.withOpacity(0.35)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Career Pathways',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Grounded via Pinecone vector index on career streams & curriculum data:',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: CyberpunkColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            if (_careerRecs.isNotEmpty)
              ..._careerRecs.map((car) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141933),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          car['title'] ?? '',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          car['description'] ?? '',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: CyberpunkColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ))
            else ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF141933),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• Engineering & Computer Science (B.Tech / AI)',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Top stream for Physics & Maths strengths. Recommended: IIT-JEE preparation, Python programming.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, color: CyberpunkColors.textMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF141933),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: CyberpunkColors.neonPurple.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• Data Science & Applied Statistics',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Leverage high mathematical aptitude. Pathways: Statistics, Data Engineering, Actuarial Science.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, color: CyberpunkColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Subject tasks
    final List<Map<String, dynamic>> tasks = [
      {
        'subject': 'Mathematics',
        'subtitle': 'Practice 20 questions\n(Topic: Trigonometry)',
        'hours': '2h',
        'icon': Icons.menu_book_rounded,
        'iconColor': CyberpunkColors.neonOrange,
        'iconBg': CyberpunkColors.neonOrange.withOpacity(0.18),
      },
      {
        'subject': 'Physics',
        'subtitle': 'Revise Electric Charges & Fields',
        'hours': '1.5h',
        'icon': Icons.science_outlined,
        'iconColor': CyberpunkColors.neonCyan,
        'iconBg': CyberpunkColors.neonCyan.withOpacity(0.18),
      },
      {
        'subject': 'Chemistry',
        'subtitle': 'Complete Notes\n(Organic Chemistry)',
        'hours': '2h',
        'icon': Icons.biotech_outlined,
        'iconColor': CyberpunkColors.neonPurple,
        'iconBg': CyberpunkColors.neonPurple.withOpacity(0.18),
      },
      {
        'subject': 'English',
        'subtitle': 'Comprehension & Essay Practice',
        'hours': '1h',
        'icon': Icons.auto_stories_outlined,
        'iconColor': CyberpunkColors.neonGold,
        'iconBg': CyberpunkColors.neonGold.withOpacity(0.18),
      },
    ];

    return Scaffold(
      backgroundColor: CyberpunkColors.bgDark,
      body: CyberpunkBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top Bar ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FrostedGlassButton(
                      size: 42,
                      borderRadius: 21,
                      onTap: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const Text('✨', style: TextStyle(fontSize: 22)),
                  ],
                ),
              ),

              // ── Title Header ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your Study Plan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'A personalized plan for your success',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFFA5B4FC).withOpacity(0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ── Segmented Control / Pill Tabs ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  children: [
                    _buildPillTab('This Week', 0),
                    const SizedBox(width: 10),
                    _buildPillTab('This Month', 1),
                    const SizedBox(width: 10),
                    _buildPillTab('Overall', 2),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Subject Task Cards List ──
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  children: [
                    ...tasks.map((t) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F1426).withOpacity(0.75),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.25),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // Icon with background
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: t['iconBg'] as Color,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(t['icon'] as IconData, color: t['iconColor'] as Color, size: 24),
                            ),
                            const SizedBox(width: 14),

                            // Title & Subtitle
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t['subject'] as String,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    t['subtitle'] as String,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: CyberpunkColors.textMuted,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Hours & Play arrow
                            Row(
                              children: [
                                Text(
                                  t['hours'] as String,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: CyberpunkColors.neonCyan,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.white70),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 16),

                    // ── Career Suggestion Lightbulb Card ──
                    GestureDetector(
                      onTap: _showCareerDetails,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF141933).withOpacity(0.85),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: CyberpunkColors.neonCyan.withOpacity(0.4),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: CyberpunkColors.neonCyan.withOpacity(0.12),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: CyberpunkColors.neonGold.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.lightbulb_outline_rounded,
                                color: CyberpunkColors.neonGold,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Career Suggestions',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Explore Engineering, Data Science, AI & more!',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: CyberpunkColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white70),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPillTab(String title, int index) {
    final isSelected = selectedPeriod == index;
    return GestureDetector(
      onTap: () => setState(() => selectedPeriod = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected ? CyberpunkColors.cyanPurpleGradient : null,
          color: isSelected ? null : const Color(0xFF0F1426).withOpacity(0.7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.transparent : Colors.white.withOpacity(0.14),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: CyberpunkColors.neonPurple.withOpacity(0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : CyberpunkColors.textMuted,
          ),
        ),
      ),
    );
  }
}
