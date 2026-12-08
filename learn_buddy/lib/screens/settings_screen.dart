import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../state/app_settings.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/custom_theme_switch.dart';
import '../widgets/page_transitions.dart';
import '../models/mock_data.dart';
import 'auth_choice_screen.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';

class SettingsScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final int avatarIndex;
  final bool isEmbedded;
  final void Function(String name, int avatarIndex, int studentClass)?
      onProfileUpdated;

  const SettingsScreen({
    super.key,
    required this.studentClass,
    required this.studentName,
    required this.avatarIndex,
    this.isEmbedded = false,
    this.onProfileUpdated,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late int studentClass = widget.studentClass;
  late String studentName = widget.studentName;
  late int avatarIndex = widget.avatarIndex;

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentClass != widget.studentClass) {
      studentClass = widget.studentClass;
    }
    if (oldWidget.studentName != widget.studentName) {
      studentName = widget.studentName;
    }
    if (oldWidget.avatarIndex != widget.avatarIndex) {
      avatarIndex = widget.avatarIndex;
    }
  }

  void _returnProfile() {
    Navigator.of(context).pop({
      'name': studentName,
      'avatarIndex': avatarIndex,
      'studentClass': studentClass,
    });
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter(color: Colors.white)),
        backgroundColor: AppColors.primaryAction,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Future<void> _editProfile() async {
    final user = AuthService.currentUser;
    final nameController = TextEditingController(text: studentName);
    final schoolController = TextEditingController(text: (user?['school'] ?? '').toString());
    int tempAvatar = avatarIndex;
    int tempClass = studentClass;
    const boards = ['CBSE', 'ICSE', 'State Board'];
    const streams = ['Science (PCM)', 'Science (PCB)', 'Commerce', 'Humanities'];
    String tempBoard = boards.contains(user?['board']) ? user!['board'].toString() : 'CBSE';
    String tempStream = streams.contains(user?['stream']) ? user!['stream'].toString() : 'Science (PCM)';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: StatefulBuilder(
          builder: (sheetContext, setSheetState) => Container(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 30),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: AppColors.rule)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: AppColors.dotInactive,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  tr(sheetContext, 'edit_profile_title'),
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  tr(sheetContext, 'pick_avatar'),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 58,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: avatarOptions.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final a = avatarOptions[i];
                      final selected = tempAvatar == i;
                      return GestureDetector(
                        onTap: () => setSheetState(() => tempAvatar = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: a.gradient),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected
                                  ? AppColors.primaryAction
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(a.icon, color: Colors.white, size: 22),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    color: AppColors.textDark,
                  ),
                  decoration: InputDecoration(
                    hintText: tr(sheetContext, 'full_name_hint'),
                    prefixIcon:
                        const Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [10, 12].map((c) {
                    final selected = tempClass == c;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setSheetState(() => tempClass = c),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: EdgeInsets.only(right: c == 10 ? 12 : 0),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primaryAction
                                : AppColors.paper,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? AppColors.primaryAction
                                  : AppColors.rule,
                            ),
                          ),
                          child: Text(
                            'Class $c',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  'Board',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: boards.map((b) {
                    final sel = tempBoard == b;
                    return ChoiceChip(
                      label: Text(b),
                      selected: sel,
                      selectedColor: AppColors.primaryAction,
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : AppColors.textDark,
                      ),
                      onSelected: (_) => setSheetState(() => tempBoard = b),
                    );
                  }).toList(),
                ),
                if (tempClass == 12) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Stream',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: streams.map((st) {
                      final sel = tempStream == st;
                      return ChoiceChip(
                        label: Text(st),
                        selected: sel,
                        selectedColor: AppColors.primaryAction,
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : AppColors.textDark,
                        ),
                        onSelected: (_) => setSheetState(() => tempStream = st),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: schoolController,
                  style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
                  decoration: const InputDecoration(
                    hintText: 'School name (optional)',
                    prefixIcon: Icon(Icons.school_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 22),
                LavenderButton(
                  label: tr(sheetContext, 'save'),
                  showArrow: false,
                  height: 50,
                  onTap: () async {
                    final updatedName = nameController.text.trim().isEmpty
                        ? studentName
                        : nameController.text.trim();
                    setState(() {
                      studentName = updatedName;
                      avatarIndex = tempAvatar;
                      studentClass = tempClass;
                    });
                    widget.onProfileUpdated
                        ?.call(updatedName, tempAvatar, tempClass);
                    await AuthService.updateDetails(
                      name: updatedName,
                      avatarIndex: tempAvatar,
                      studentClass: tempClass,
                      board: tempBoard,
                      stream: tempClass == 12 ? tempStream : 'General',
                      school: schoolController.text.trim().isNotEmpty
                          ? schoolController.text.trim()
                          : null,
                    );
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    nameController.dispose();
    schoolController.dispose();
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.paperCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: AppColors.rule),
        ),
        title: Text(
          tr(dialogContext, 'logout_confirm_title'),
          style: GoogleFonts.poppins(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        content: Text(
          tr(dialogContext, 'logout_confirm_body'),
          style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              tr(dialogContext, 'cancel'),
              style: GoogleFonts.poppins(color: AppColors.textMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorAction,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await AuthService.logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  FadeSlidePageRoute(page: const AuthChoiceScreen()),
                  (route) => false,
                );
              }
            },
            child: Text(tr(dialogContext, 'logout')),
          ),
        ],
      ),
    );
  }

  TimeOfDay _parseReminderTime(String timeStr) {
    final match =
        RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
            .firstMatch(timeStr.trim());
    if (match == null) return const TimeOfDay(hour: 19, minute: 0);
    var hour = int.tryParse(match.group(1)!) ?? 19;
    final minute = (int.tryParse(match.group(2)!) ?? 0).clamp(0, 59);
    final period = match.group(3)?.toUpperCase();
    if (period == 'PM' && hour < 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute);
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final avatar = avatarOptions[avatarIndex % avatarOptions.length];
    final canPop = !widget.isEmbedded && Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        top: !widget.isEmbedded,
        bottom: !widget.isEmbedded,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          children: [
            // ── Top Header ──
            FadeSlideIn(
              index: 0,
              child: Row(
                children: [
                  if (canPop) ...[
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.textDark,
                      ),
                      onPressed: _returnProfile,
                    ),
                    const SizedBox(width: 2),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, 'settings_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          tr(context, 'settings_sub'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ── Clean Editorial Profile Card ──
            FadeSlideIn(
              index: 1,
              child: AnimatedScalePress(
                child: GestureDetector(
                  onTap: _editProfile,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.paperCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.rule, width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.deepLavender.withOpacity(0.05),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: AppColors.lavenderTint,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.borderHighlight,
                              width: 1.4,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            avatar.icon,
                            color: AppColors.primaryText,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                studentName,
                                style: GoogleFonts.poppins(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${tr(context, 'class_label')} $studentClass • Level 4 Learner',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lavenderTint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            tr(context, 'edit_profile'),
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── Appearance ──
            _sectionLabel(tr(context, 'appearance')),
            const SizedBox(height: 10),
            FadeSlideIn(
              index: 2,
              child: LavenderCard(
                child: Column(
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: isDarkNotifier,
                      builder: (context, isDark, _) => Row(
                        children: [
                          _SettingIcon(
                            icon: isDark
                                ? Icons.dark_mode_rounded
                                : Icons.light_mode_rounded,
                            color: AppColors.primaryText,
                            bg: AppColors.lavenderTint,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(context, 'dark_mode'),
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                Text(
                                  tr(context, 'dark_mode_sub'),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CustomThemeSwitch(
                            value: isDark,
                            onChanged: (v) => isDarkNotifier.value = v,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: AppColors.divider),
                    ),
                    Row(
                      children: [
                        _SettingIcon(
                          icon: Icons.translate_rounded,
                          color: AppColors.primaryText,
                          bg: AppColors.lavenderTint,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(context, 'app_language'),
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textDark,
                                ),
                              ),
                              Text(
                                tr(context, 'app_language_sub'),
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<String>(
                      valueListenable: languageNotifier,
                      builder: (context, lang, _) => _SegmentToggle(
                        options: const [('en', 'English'), ('hi', 'हिंदी')],
                        value: lang,
                        onChanged: (v) => languageNotifier.value = v,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // ── Notifications ──
            _sectionLabel(tr(context, 'notifications')),
            const SizedBox(height: 10),
            FadeSlideIn(
              index: 3,
              child: LavenderCard(
                child: Column(
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: dailyReminderOn,
                      builder: (context, on, _) => Column(
                        children: [
                          Row(
                            children: [
                              _SettingIcon(
                                icon: Icons.notifications_active_rounded,
                                color: AppColors.primaryText,
                                bg: AppColors.lavenderTint,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr(context, 'daily_reminder'),
                                      style: GoogleFonts.poppins(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    Text(
                                      tr(context, 'daily_reminder_sub'),
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CustomThemeSwitch(
                                value: on,
                                onChanged: (v) {
                                  dailyReminderOn.value = v;
                                  LearningApiService.syncUserSettings({'daily_reminder_on': v});
                                },
                              ),
                            ],
                          ),
                          if (on) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1, color: AppColors.divider),
                            ),
                            ValueListenableBuilder<String>(
                              valueListenable: reminderTime,
                              builder: (context, time, _) => InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: _parseReminderTime(time),
                                  );
                                  if (picked != null && context.mounted) {
                                    final formatted = picked.format(context);
                                    reminderTime.value = formatted;
                                    LearningApiService.syncUserSettings({'reminder_time': formatted});
                                    _showToast('Study reminder saved for $formatted');
                                  }
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 18,
                                        color: AppColors.textMuted,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          tr(context, 'reminder_time'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.lavenderTint,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          time,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12.5,
                                            color: AppColors.primaryText,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: AppColors.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: AppColors.divider),
                    ),
                    ValueListenableBuilder<bool>(
                      valueListenable: streakAlertOn,
                      builder: (context, on, _) => Row(
                        children: [
                          _SettingIcon(
                            icon: Icons.local_fire_department_rounded,
                            color: AppColors.primaryText,
                            bg: AppColors.lavenderTint,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(context, 'streak_alert'),
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                Text(
                                  tr(context, 'streak_alert_sub'),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CustomThemeSwitch(
                            value: on,
                            onChanged: (v) {
                              streakAlertOn.value = v;
                              LearningApiService.syncUserSettings({'streak_alert_on': v});
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // ── Study Preferences ──
            _sectionLabel(tr(context, 'study_prefs')),
            const SizedBox(height: 10),
            FadeSlideIn(
              index: 4,
              child: LavenderCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: dailyGoalMinutes,
                      builder: (context, minutes, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context, 'daily_goal'),
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _StepButton(
                                icon: Icons.remove_rounded,
                                onTap: minutes > 10
                                    ? () {
                                        final next = minutes - 10;
                                        dailyGoalMinutes.value = next;
                                        LearningApiService.syncUserSettings({'daily_goal_minutes': next});
                                      }
                                    : null,
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '$minutes',
                                      style: GoogleFonts.poppins(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryText,
                                      ),
                                    ),
                                    Text(
                                      tr(context, 'min_per_day'),
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _StepButton(
                                icon: Icons.add_rounded,
                                onTap: minutes < 180
                                    ? () {
                                        final next = minutes + 10;
                                        dailyGoalMinutes.value = next;
                                        LearningApiService.syncUserSettings({'daily_goal_minutes': next});
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1, color: AppColors.divider),
                    ),
                    Text(
                      tr(context, 'buddy_tone'),
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<String>(
                      valueListenable: buddyTone,
                      builder: (context, tone, _) => _SegmentToggle(
                        options: [
                          ('friendly', tr(context, 'tone_friendly')),
                          ('strict', tr(context, 'tone_strict')),
                          ('motivational', tr(context, 'tone_motivational')),
                        ],
                        value: tone,
                        onChanged: (v) {
                          buddyTone.value = v;
                          LearningApiService.syncUserSettings({'buddy_tone': v});
                          _showToast('Buddy tone synced: $v');
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1, color: AppColors.divider),
                    ),
                    ValueListenableBuilder<String>(
                      valueListenable: examTargetDateNotifier,
                      builder: (context, dateStr, _) => InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          final now = DateTime.now();
                          final initial = DateTime.tryParse(dateStr) ?? now.add(const Duration(days: 90));
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial.isAfter(now) ? initial : now.add(const Duration(days: 30)),
                            firstDate: now,
                            lastDate: now.add(const Duration(days: 730)),
                          );
                          if (picked != null) {
                            final iso = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                            examTargetDateNotifier.value = iso;
                            LearningApiService.syncUserSettings({'exam_target_date': iso});
                            _showToast('Board exam date set to $iso');
                          }
                        },
                        child: Row(
                          children: [
                            Icon(Icons.event_rounded, size: 18, color: AppColors.primaryAction),
                            const SizedBox(width: 10),
                            Text(
                              'Board Exam Target Date',
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.lavenderTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                dateStr,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // ── About & Help ──
            _sectionLabel(tr(context, 'about_help')),
            const SizedBox(height: 10),
            FadeSlideIn(
              index: 5,
              child: LavenderCard(
                padding:
                    const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                child: Column(
                  children: [
                    _ListRow(
                      icon: Icons.star_outline_rounded,
                      label: tr(context, 'rate_app'),
                      onTap: () => _showToast('Thanks for loving Learn Buddy!'),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _ListRow(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: tr(context, 'send_feedback'),
                      onTap: () => _showToast('Feedback portal coming soon!'),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _ListRow(
                      icon: Icons.support_agent_rounded,
                      label: tr(context, 'contact_support'),
                      onTap: () =>
                          _showToast('Reach us at support@learnbuddy.ai'),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _ListRow(
                      icon: Icons.description_outlined,
                      label: tr(context, 'terms_privacy'),
                      onTap: () => _showToast('Your study data stays private.'),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _ListRow(
                      icon: Icons.info_outline_rounded,
                      label: tr(context, 'version'),
                      trailing: '1.0.0',
                      showChevron: false,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // ── Logout Button ──
            FadeSlideIn(
              index: 6,
              child: AnimatedScalePress(
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _confirmLogout,
                    icon: Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: AppColors.errorText,
                    ),
                    label: Text(
                      tr(context, 'logout'),
                      style: GoogleFonts.poppins(
                        color: AppColors.errorText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.paperCard,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(
                        color: AppColors.errorText.withOpacity(0.32),
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _SettingIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  const _SettingIcon({
    required this.icon,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: 20),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedScalePress(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: onTap == null
                ? AppColors.rule.withOpacity(0.4)
                : AppColors.lavenderTint,
            shape: BoxShape.circle,
            border: Border.all(
              color: onTap == null ? AppColors.rule : AppColors.borderHighlight,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: onTap == null ? AppColors.textSubtle : AppColors.primaryText,
          ),
        ),
      ),
    );
  }
}

class _SegmentToggle extends StatelessWidget {
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;

  const _SegmentToggle({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.lavenderSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.rule),
      ),
      child: Row(
        children: options.map((opt) {
          final selected = value == opt.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(opt.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primaryAction : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: AppColors.lavender.withOpacity(0.28),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  opt.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: selected ? Colors.white : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailing;
  final bool showChevron;
  final VoidCallback? onTap;

  const _ListRow({
    required this.icon,
    required this.label,
    this.trailing,
    this.showChevron = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.primaryText),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textDark,
                ),
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            if (showChevron) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
