import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum ChapterStatus { done, inProgress, locked }

class Chapter {
  final String id;
  final String title;
  final String subject;
  final String tag;
  final Color tagColor;
  final String duration;
  final double progress;
  final bool isWeak;
  final List<String> topics;
  final ChapterStatus status;

  const Chapter({
    this.id = '',
    required this.title,
    this.subject = 'General',
    this.tag = 'High Yield',
    this.tagColor = AppColors.deepLavender,
    this.duration = '1.5h',
    this.progress = 0.0,
    this.isWeak = false,
    this.topics = const [],
    this.status = ChapterStatus.inProgress,
  });

  factory Chapter.fromJson(Map<String, dynamic> json) {
    final pct = (json['progress_percent'] as num?)?.toDouble() ??
        (((json['progress'] as num?)?.toDouble() ?? 0.0) * 100.0);
    final isWeak = json['is_weak'] == true;
    return Chapter(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subject: (json['subject'] ?? 'General').toString(),
      tag: (json['weightage'] ?? (isWeak ? 'Priority Weak' : 'Board Topic')).toString(),
      tagColor: isWeak ? AppColors.marigoldDeep : AppColors.deepLavender,
      duration: (json['hours'] ?? '1.5h').toString(),
      progress: (pct / 100.0).clamp(0.0, 1.0),
      isWeak: isWeak,
      topics: ((json['topics'] as List?) ?? []).map((e) => e.toString()).toList(),
      status: pct >= 100
          ? ChapterStatus.done
          : (pct > 0 ? ChapterStatus.inProgress : ChapterStatus.locked),
    );
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final String? audioBase64;
  final String? ttsProvider;
  final bool isVoice;
  final bool careerGrounded;
  final bool hasImage;
  final DateTime timestamp;

  ChatMessage(
    this.text,
    this.isUser, {
    this.audioBase64,
    this.ttsProvider,
    this.isVoice = false,
    this.careerGrounded = false,
    this.hasImage = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class DayActivity {
  final String label;
  final int minutes;
  final bool isToday;
  final String date;

  const DayActivity(
    this.label,
    this.minutes, {
    this.isToday = false,
    this.date = '',
  });

  factory DayActivity.fromJson(Map<String, dynamic> json) {
    return DayActivity(
      (json['label'] ?? 'M').toString(),
      (json['minutes'] as num?)?.toInt() ?? 0,
      isToday: json['is_today'] == true,
      date: (json['date'] ?? '').toString(),
    );
  }
}

class ProgressSummary {
  final int totalMinutes;
  final int thisWeekMinutes;
  final double thisWeekHours;
  final int todayMinutes;
  final int dailyGoalMinutes;
  final int dailyGoalPercent;
  final int growthPercent;
  final int streakDays;
  final int xpPoints;
  final int quizzesTaken;
  final double averageQuizScore;
  final int vivasTaken;
  final double averageVivaScore;
  final int? classRank;
  final int quizAttemptersCount;
  final int totalClassStudents;
  final String? examTargetDate;
  final int? daysToExam;
  final List<Map<String, dynamic>> recentTests;

  const ProgressSummary({
    this.totalMinutes = 0,
    this.thisWeekMinutes = 0,
    this.thisWeekHours = 0.0,
    this.todayMinutes = 0,
    this.dailyGoalMinutes = 30,
    this.dailyGoalPercent = 0,
    this.growthPercent = 0,
    this.streakDays = 0,
    this.xpPoints = 0,
    this.quizzesTaken = 0,
    this.averageQuizScore = 0.0,
    this.vivasTaken = 0,
    this.averageVivaScore = 0.0,
    this.classRank,
    this.quizAttemptersCount = 0,
    this.totalClassStudents = 0,
    this.examTargetDate,
    this.daysToExam,
    this.recentTests = const [],
  });

  factory ProgressSummary.fromJson(Map<String, dynamic> json) {
    return ProgressSummary(
      totalMinutes: (json['total_minutes'] as num?)?.toInt() ?? 0,
      thisWeekMinutes: (json['this_week_minutes'] as num?)?.toInt() ?? 0,
      thisWeekHours: (json['this_week_hours'] as num?)?.toDouble() ?? 0.0,
      todayMinutes: (json['today_minutes'] as num?)?.toInt() ?? 0,
      dailyGoalMinutes: (json['daily_goal_minutes'] as num?)?.toInt() ?? 30,
      dailyGoalPercent: (json['daily_goal_percent'] as num?)?.toInt() ?? 0,
      growthPercent: (json['growth_percent'] as num?)?.toInt() ?? 0,
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 0,
      xpPoints: (json['xp_points'] as num?)?.toInt() ?? 0,
      quizzesTaken: (json['quizzes_taken'] as num?)?.toInt() ?? 0,
      averageQuizScore: (json['average_quiz_score'] as num?)?.toDouble() ?? 0.0,
      vivasTaken: (json['vivas_taken'] as num?)?.toInt() ?? 0,
      averageVivaScore: (json['average_viva_score'] as num?)?.toDouble() ?? 0.0,
      classRank: (json['class_rank'] as num?)?.toInt(),
      quizAttemptersCount: (json['quiz_attempters_count'] as num?)?.toInt() ?? 0,
      totalClassStudents: (json['total_class_students'] as num?)?.toInt() ?? 0,
      examTargetDate: json['exam_target_date']?.toString(),
      daysToExam: (json['days_to_exam'] as num?)?.toInt(),
      recentTests: ((json['recent_tests'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .toList(),
    );
  }
}

class SubjectProgressItem {
  final String subject;
  final int studyMinutes;
  final double masteryPercent;
  final int quizCount;
  final String tier;
  final bool isWeak;

  const SubjectProgressItem({
    required this.subject,
    required this.studyMinutes,
    required this.masteryPercent,
    required this.quizCount,
    required this.tier,
    required this.isWeak,
  });

  factory SubjectProgressItem.fromJson(Map<String, dynamic> json) {
    return SubjectProgressItem(
      subject: (json['subject'] ?? '').toString(),
      studyMinutes: (json['study_minutes'] as num?)?.toInt() ?? 0,
      masteryPercent: (json['mastery_percent'] as num?)?.toDouble() ?? 0.0,
      quizCount: (json['quiz_count'] as num?)?.toInt() ?? 0,
      tier: (json['tier'] ?? 'On Track').toString(),
      isWeak: json['is_weak'] == true,
    );
  }
}

class QuizQuestion {
  final int id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String difficulty;

  const QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.difficulty = 'medium',
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    return QuizQuestion(
      id: (json['id'] as num?)?.toInt() ?? 0,
      question: (json['question'] ?? '').toString(),
      options: ((json['options'] as List?) ?? []).map((e) => e.toString()).toList(),
      correctIndex: (json['correct_index'] as num?)?.toInt() ?? 0,
      explanation: (json['explanation'] ?? '').toString(),
      difficulty: (json['difficulty'] ?? 'medium').toString(),
    );
  }
}

class AvatarOption {
  final IconData icon;
  final List<Color> gradient;
  final String imagePath;
  const AvatarOption(this.icon, this.gradient, this.imagePath);
}

const List<AvatarOption> avatarOptions = [
  AvatarOption(Icons.rocket_launch_rounded, [AppColors.deepLavender, AppColors.lavender], 'assets/avatars/avatar_0.jpg'),
  AvatarOption(Icons.emoji_events_rounded, [AppColors.lavender, AppColors.lavenderLight], 'assets/avatars/avatar_1.jpg'),
  AvatarOption(Icons.auto_awesome_rounded, [AppColors.deepLavender, AppColors.teal], 'assets/avatars/avatar_2.jpg'),
  AvatarOption(Icons.psychology_rounded, [AppColors.teal, AppColors.lavender], 'assets/avatars/avatar_3.jpg'),
  AvatarOption(Icons.bolt_rounded, [AppColors.lavender, AppColors.deepLavender], 'assets/avatars/avatar_4.jpg'),
  AvatarOption(Icons.explore_rounded, [AppColors.grape, AppColors.lavenderLight], 'assets/avatars/avatar_5.jpg'),
  AvatarOption(Icons.favorite_rounded, [AppColors.deepLavender, AppColors.lavender], 'assets/avatars/avatar_6.jpg'),
  AvatarOption(Icons.school_rounded, [AppColors.teal, AppColors.lavenderLight], 'assets/avatars/avatar_7.jpg'),
];

/// Empty baseline 7-day activity fallback when offline before API sync completes.
final List<DayActivity> defaultEmptyWeekActivity = const [
  DayActivity('M', 0),
  DayActivity('T', 0),
  DayActivity('W', 0),
  DayActivity('T', 0),
  DayActivity('F', 0),
  DayActivity('S', 0),
  DayActivity('S', 0, isToday: true),
];
