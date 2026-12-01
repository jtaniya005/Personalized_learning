import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../services/auth_service.dart';

class StudyMaterialScreen extends StatefulWidget {
  const StudyMaterialScreen({super.key});

  @override
  State<StudyMaterialScreen> createState() => _StudyMaterialScreenState();
}

class _StudyMaterialScreenState extends State<StudyMaterialScreen> {
  int _selectedFilter = 0; // 0: All, 1: Maths, 2: Physics, 3: Chemistry
  List<dynamic> _careerRecs = [];

  final List<Map<String, dynamic>> _tasks = [
    {
      'subject': 'Mathematics',
      'title': 'Vector & 3D Geometry',
      'subtitle': 'Practice 20 questions • Topic: Scalar & Vector Product',
      'hours': '2h',
      'icon': Icons.calculate_outlined,
      'color': const Color(0xFF483F72),
      'progress': 0.65,
    },
    {
      'subject': 'Physics',
      'title': 'Electric Charges & Fields',
      'subtitle': 'Revise Gauss\'s Law & Electric Dipole derivations',
      'hours': '1.5h',
      'icon': Icons.science_outlined,
      'color': const Color(0xFF7B62B1),
      'progress': 0.20,
    },
    {
      'subject': 'Chemistry',
      'title': 'Coordination Compounds',
      'subtitle': 'Complete notes & IUPAC nomenclature practice',
      'hours': '2h',
      'icon': Icons.biotech_outlined,
      'color': const Color(0xFFE07A5F),
      'progress': 0.0,
    },
    {
      'subject': 'English',
      'title': 'Reading Comprehension',
      'subtitle': 'Practice 2 unseen passages with answer reasoning',
      'hours': '1h',
      'icon': Icons.menu_book_rounded,
      'color': const Color(0xFFF0C38E),
      'progress': 0.40,
    },
  ];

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
      });
    }
  }

  void _showCareerModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recommended Career Pathways',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2D2342),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF7C728E)),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Personalized through Pinecone Vector RAG based on your marks & strengths:',
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF7C728E)),
            ),
            const SizedBox(height: 16),
            _buildCareerTile(
              'Engineering & Computer Science (B.Tech / AI)',
              'Top match for Mathematics strength (95%). Recommended: JEE Advanced preparation, Coding basics.',
            ),
            _buildCareerTile(
              'Data Science & Statistics (B.Sc / BS)',
              'High mathematical aptitude match. Pathways: Data Analytics, Actuarial Science, Machine Learning.',
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildCareerTile(String title, String desc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0C38E).withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 13.5, color: const Color(0xFF483F72))),
          const SizedBox(height: 4),
          Text(desc, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF7C728E))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: LavenderWaveBackground(
        showBottomWave: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            // ── Top Bar ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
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
                    const SizedBox(width: 4),
                    Text(
                      'Study Tasks',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2D2342),
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: _showCareerModal,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE7F6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.explore_outlined, color: Color(0xFF483F72), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          'Careers',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF483F72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Filter Chips ──
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All Tasks', 'Mathematics', 'Physics', 'Chemistry'].asMap().entries.map((entry) {
                  final isSelected = _selectedFilter == entry.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedFilter = entry.key),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFF483F72) : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected ? const Color(0xFF483F72) : const Color(0xFFECE4D9),
                          ),
                        ),
                        child: Text(
                          entry.value,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? Colors.white : const Color(0xFF7C728E),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            // ── Tasks List ──
            ..._tasks.map((t) {
              return Container(
                margin: const EdgeInsets.only(bottom: 14),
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
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: (t['color'] as Color).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(t['icon'] as IconData, color: t['color'] as Color, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t['title'] as String,
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF2D2342),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                t['subtitle'] as String,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: const Color(0xFF7C728E),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4EFF9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            t['hours'] as String,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF483F72),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((t['progress'] as double) > 0) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: t['progress'] as double,
                          backgroundColor: const Color(0xFFEDE7F6),
                          valueColor: AlwaysStoppedAnimation(t['color'] as Color),
                          minHeight: 5,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
