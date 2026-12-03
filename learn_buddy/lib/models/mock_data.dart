import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// Note: The Subject class and mockSubjects list have been removed.
// Subjects are now derived from the student's profile (class + stream)
// via subject_utils.dart — see buildSubjectList().

enum ChapterStatus { done, inProgress, locked }

class Chapter {
  final String title;
  final String tag;
  final Color tagColor;
  final String duration;
  final ChapterStatus status;

  const Chapter({
    required this.title,
    required this.tag,
    required this.tagColor,
    required this.duration,
    this.status = ChapterStatus.locked,
  });
}

class ChatMessage {
  final String text;
  final bool isUser;
  final String? audioBase64;
  final String? ttsProvider;
  final bool isVoice;
  final bool careerGrounded;
  final DateTime timestamp;

  ChatMessage(
    this.text,
    this.isUser, {
    this.audioBase64,
    this.ttsProvider,
    this.isVoice = false,
    this.careerGrounded = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class DayActivity {
  final String label;
  final int minutes;
  final bool isToday;
  const DayActivity(this.label, this.minutes, {this.isToday = false});
}

class AvatarOption {
  final IconData icon;
  final List<Color> gradient;
  const AvatarOption(this.icon, this.gradient);
}

/// Picked at registration, shown across Home and Settings — icon-based,
/// not emoji, so they render identically across every device/OS.
const List<AvatarOption> avatarOptions = [
  AvatarOption(Icons.rocket_launch_rounded, [AppColors.deepLavender, AppColors.lavender]),
  AvatarOption(Icons.emoji_events_rounded, [AppColors.lavender, AppColors.lavenderLight]),
  AvatarOption(Icons.auto_awesome_rounded, [AppColors.deepLavender, AppColors.teal]),
  AvatarOption(Icons.psychology_rounded, [AppColors.teal, AppColors.lavender]),
  AvatarOption(Icons.bolt_rounded, [AppColors.lavender, AppColors.deepLavender]),
  AvatarOption(Icons.explore_rounded, [AppColors.grape, AppColors.lavenderLight]),
  AvatarOption(Icons.favorite_rounded, [AppColors.deepLavender, AppColors.lavender]),
  AvatarOption(Icons.school_rounded, [AppColors.teal, AppColors.lavenderLight]),
];

/// Mock weekly study activity — swap for real per-student data.
/// TODO: wire to /progress/weekly-activity when built
final List<DayActivity> mockWeekActivity = const [
  DayActivity('M', 25),
  DayActivity('T', 40),
  DayActivity('W', 15),
  DayActivity('T', 50),
  DayActivity('F', 30),
  DayActivity('S', 60),
  DayActivity('S', 20, isToday: true),
];
