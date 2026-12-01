import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int _selectedTab = 0; // 0: Overview, 1: Subjects, 2: Tests

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: LavenderWaveBackground(
        showBottomWave: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            // ── Top Header: Menu & "My Learning" Title ──
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.menu_rounded, color: Color(0xFF2D2342), size: 26),
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
                const SizedBox(width: 6),
                Text(
                  'My Learning',
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2D2342),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Segmented Tabs: [ Overview ] | [ Subjects ] | [ Tests ] ──
            SegmentedPillTab(
              tabs: const ['Overview', 'Subjects', 'Tests'],
              selectedIndex: _selectedTab,
              onTabSelected: (idx) => setState(() => _selectedTab = idx),
            ),
            const SizedBox(height: 20),

            if (_selectedTab == 0) ...[
              // ── 1. "Study Time" Card with Weekly Bar Chart ──
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF483F72).withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Left Column: Study Time + 12.5 hrs + Growth Badge
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Study Time',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF7C728E),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '12.5 hrs',
                            style: GoogleFonts.poppins(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2D2342),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Green Badge: +18% from last week
                          Row(
                            children: [
                              const Icon(Icons.arrow_upward_rounded, size: 14, color: Color(0xFF2E7D32)),
                              const SizedBox(width: 3),
                              Text(
                                '+18% from last week',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF2E7D32),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Right Column: Mini Vertical Bar Chart
                    _buildWeeklyBarChart(),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── 2. Two Stat Cards: Tests Taken & Accuracy ──
              Row(
                children: [
                  // Tests Taken: 24
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF483F72).withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDE7F6),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.assignment_outlined,
                              color: Color(0xFF483F72),
                              size: 20,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Tests Taken',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF7C728E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '24',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2D2342),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Accuracy: 87%
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF483F72).withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.check_circle_outline_rounded,
                              color: Color(0xFF2E7D32),
                              size: 20,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Accuracy',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF7C728E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '87%',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2D2342),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── 3. "Weekly Goal" Card with Trophy 🏆 ──
              Text(
                'Weekly Goal',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2D2342),
                ),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF483F72).withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Target Icon
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDE7F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.track_changes_rounded,
                        color: Color(0xFF7B62B1),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Goal Title and Progress Bar
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Complete 5 practice tests',
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2D2342),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Container(
                              height: 7,
                              color: const Color(0xFFEDE7F6),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Container(color: const Color(0xFF7B62B1)),
                                  ),
                                  const Expanded(flex: 2, child: SizedBox()),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Golden Trophy Icon & 3/5 counter
                    Column(
                      children: [
                        const Text('🏆', style: TextStyle(fontSize: 26)),
                        const SizedBox(height: 2),
                        Text(
                          '3/5',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF7C728E),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else if (_selectedTab == 1) ...[
              // Subjects breakdown
              _buildSubjectTile('Mathematics', '95% Accuracy', 0.95, const Color(0xFF4CAF50)),
              _buildSubjectTile('Physics', '72% Accuracy', 0.72, const Color(0xFF7B62B1)),
              _buildSubjectTile('Chemistry', '68% Accuracy', 0.68, const Color(0xFFE07A5F)),
              _buildSubjectTile('English', '78% Accuracy', 0.78, const Color(0xFFF0C38E)),
            ] else ...[
              // Tests breakdown
              _buildTestTile('Mock Test #4: Complete Physics', 'Score: 42/50', 'Completed'),
              _buildTestTile('Trigonometry Speed Sprint', 'Score: 19/20', 'Completed'),
              _buildTestTile('Chemistry Board Revision Exam', 'Scheduled for tomorrow', 'Upcoming'),
            ],

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyBarChart() {
    final barHeights = [28.0, 42.0, 52.0, 36.0, 48.0];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: barHeights.map((h) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: 8,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xFF7B62B1).withOpacity(0.85),
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSubjectTile(String title, String subtitle, double percent, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1EAE2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)),
              Text(subtitle, style: GoogleFonts.inter(fontSize: 12, color: color, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent,
              backgroundColor: const Color(0xFFEDE7F6),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestTile(String title, String subtitle, String status) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1EAE2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5)),
                const SizedBox(height: 3),
                Text(subtitle, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF7C728E))),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: status == 'Completed' ? const Color(0xFFE8F5E9) : const Color(0xFFEDE7F6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              status,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: status == 'Completed' ? const Color(0xFF2E7D32) : const Color(0xFF483F72),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
