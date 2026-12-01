import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../services/web_audio_helper.dart';
import 'study_material_screen.dart';
import 'ai_chat_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'student_details_screen.dart';
import 'games/brain_break_menu.dart';

class HomeScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final int avatarIndex;

  const HomeScreen({
    super.key,
    required this.studentClass,
    this.studentName = 'Amit',
    this.avatarIndex = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int navIndex = 0;
  late int studentClass = widget.studentClass;
  late String studentName = widget.studentName;
  late int avatarIndex = widget.avatarIndex;

  @override
  void initState() {
    super.initState();
    _prewarmBackend();
  }

  void _prewarmBackend() {
    if (kIsWeb) {
      initWebAudioContext();
    }
    http.get(Uri.parse('http://localhost:8000/api/warmup')).catchError((_) => http.Response('', 500));
  }

  void _openSettings() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      FadeSlidePageRoute(
        page: SettingsScreen(
          studentClass: studentClass,
          studentName: studentName,
          avatarIndex: avatarIndex,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        studentName = (result['name'] ?? studentName).toString();
        avatarIndex = (result['avatarIndex'] as num?)?.toInt() ?? avatarIndex;
        studentClass = (result['studentClass'] as num?)?.toInt() ?? studentClass;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomeDashboardBody(
        studentClass: studentClass,
        studentName: studentName,
        onSelectTab: (idx) => setState(() => navIndex = idx),
        onOpenSettings: _openSettings,
      ),
      const ProgressScreen(), // Analytics / My Learning (Screen 9)
      const StudyMaterialScreen(), // Learn
      SettingsScreen(
        studentClass: studentClass,
        studentName: studentName,
        avatarIndex: avatarIndex,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: SafeArea(
        child: pages[navIndex],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
      floatingActionButton: navIndex == 0
          ? FloatingActionButton(
              backgroundColor: const Color(0xFF483F72),
              elevation: 4,
              onPressed: () {
                Navigator.of(context).push(
                  FadeSlidePageRoute(
                    page: AiChatScreen(
                      studentClass: studentClass,
                      studentName: studentName,
                    ),
                  ),
                );
              },
              child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
            )
          : null,
    );
  }

  Widget _buildBottomNavigationBar() {
    final items = [
      (icon: Icons.home_rounded, label: 'Home'),
      (icon: Icons.bar_chart_rounded, label: 'Progress'),
      (icon: Icons.menu_book_rounded, label: 'Learn'),
      (icon: Icons.person_outline_rounded, label: 'Profile'),
    ];

    return Container(
      color: const Color(0xFFFFF9F5),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Container(
        height: 66,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(33),
          border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF483F72).withOpacity(0.08),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(items.length, (i) {
            final item = items[i];
            final isActive = navIndex == i;
            return GestureDetector(
              onTap: () => setState(() => navIndex = i),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isActive ? const Color(0xFFEDE7F6) : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  item.icon,
                  size: 26,
                  color: isActive ? const Color(0xFF483F72) : const Color(0xFFA59CB6),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// Home Dashboard Body (Screen 4 in Design Spec)
// ══════════════════════════════════════════════════════════════
class _HomeDashboardBody extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenSettings;

  const _HomeDashboardBody({
    required this.studentClass,
    required this.studentName,
    required this.onSelectTab,
    required this.onOpenSettings,
  });

  @override
  State<_HomeDashboardBody> createState() => _HomeDashboardBodyState();
}

class _HomeDashboardBodyState extends State<_HomeDashboardBody> {
  @override
  Widget build(BuildContext context) {
    final displayName = widget.studentName.isNotEmpty ? widget.studentName : 'Amit';

    return LavenderWaveBackground(
      showBottomWave: true,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          // ── 1. Top Header: Menu, Greeting, Notification Bell, User Avatar ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.menu_rounded, color: Color(0xFF2D2342), size: 26),
                onPressed: widget.onOpenSettings,
              ),
              Row(
                children: [
                  // Notification Bell with unread dot
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFECE4D9)),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: Color(0xFF483F72),
                          size: 22,
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE07A5F),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),

                  // Boy Avatar with purple shirt
                  GestureDetector(
                    onTap: widget.onOpenSettings,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFEDE7F6),
                        border: Border.all(color: const Color(0xFF7B62B1), width: 1.5),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.person_rounded,
                          color: Color(0xFF483F72),
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ── 2. Greeting Title: Hi Amit! 👋 ──
          Text(
            'Hi $displayName! 👋',
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2D2342),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Ready for today\'s learning?',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF7C728E),
            ),
          ),
          const SizedBox(height: 18),

          // ── 3. "Your Progress" Card (72% with horizontal bar & mini chart icon) ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color: const Color(0xFFF9E9DE).withOpacity(0.85),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFF0C38E).withOpacity(0.5), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF0C38E).withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your Progress',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF483F72),
                      ),
                    ),
                    const Icon(
                      Icons.bar_chart_rounded,
                      color: Color(0xFFE07A5F),
                      size: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '72%',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2D2342),
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    height: 8,
                    color: Colors.white.withOpacity(0.8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 72,
                          child: Container(
                            color: const Color(0xFF7B62B1),
                          ),
                        ),
                        const Expanded(
                          flex: 28,
                          child: SizedBox(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 4. Three Stat Tiles: 12 Day Streak, 2450 XP, Level 4 Learner ──
          Row(
            children: [
              _buildStatTile(
                icon: Icons.local_fire_department_rounded,
                iconColor: const Color(0xFFE07A5F),
                value: '12',
                label: 'Day Streak',
              ),
              const SizedBox(width: 10),
              _buildStatTile(
                icon: Icons.star_rounded,
                iconColor: const Color(0xFFF0C38E),
                value: '2450',
                label: 'XP Points',
              ),
              const SizedBox(width: 10),
              _buildStatTile(
                icon: Icons.shield_rounded,
                iconColor: const Color(0xFF7B62B1),
                value: 'Level 4',
                label: 'Learner',
              ),
            ],
          ),
          const SizedBox(height: 22),

          // ── 5. "Continue Learning" Section ──
          Text(
            'Continue Learning',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2D2342),
            ),
          ),
          const SizedBox(height: 12),

          // Course Card: Vector & 3D Geometry
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF483F72).withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                // Purple square with open book icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7B62B1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Title & Subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vector & 3D Geometry',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF2D2342),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Class ${widget.studentClass} • Maths • Ch 10',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF7C728E),
                        ),
                      ),
                    ],
                  ),
                ),

                // Purple circular play button
                GestureDetector(
                  onTap: () => widget.onSelectTab(2), // go to Learn tab
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFF483F72),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Quick Action Cards: Marksheet Scanner & Brain Break Games ──
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      FadeSlidePageRoute(page: const StudentDetailsScreen()),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE7F6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFD6CBE8)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.document_scanner_rounded, color: Color(0xFF483F72), size: 22),
                        const SizedBox(width: 8),
                        Text(
                          'Upload Marksheet',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF483F72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(BrainBreakMenu.route());
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFFCC80)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.sports_esports_rounded, color: Color(0xFFE65100), size: 22),
                        const SizedBox(width: 8),
                        Text(
                          'Brain Break',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFE65100),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildStatTile({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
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
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(height: 6),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF2D2342),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF7C728E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
