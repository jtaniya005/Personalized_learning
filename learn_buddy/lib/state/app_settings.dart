import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the app is in dark mode. Read directly by [AppColors] getters
/// and propagated via [AppThemeScope] so every screen rebuilds immediately.
final ValueNotifier<bool> isDarkNotifier = ValueNotifier(false);

/// Current app language: 'en' or 'hi'. Propagated via [AppLocale] so
/// toggling it updates every screen instantly without resetting navigation.
final ValueNotifier<String> languageNotifier = ValueNotifier('en');

// Study preferences and notification settings
final ValueNotifier<int> dailyGoalMinutes = ValueNotifier(30);
final ValueNotifier<String> buddyTone = ValueNotifier('friendly');
final ValueNotifier<bool> dailyReminderOn = ValueNotifier(true);
final ValueNotifier<String> reminderTime = ValueNotifier('7:00 PM');
final ValueNotifier<bool> streakAlertOn = ValueNotifier(true);
final ValueNotifier<List<String>> weakSubjectsNotifier =
    ValueNotifier<List<String>>([]);
final ValueNotifier<String> examTargetDateNotifier =
    ValueNotifier<String>('');

/// Persists user preferences across app restarts using SharedPreferences.
class AppSettings {
  AppSettings._();

  static const _kDark = 'pref_is_dark';
  static const _kLang = 'pref_language';
  static const _kDailyGoal = 'pref_daily_goal_minutes';
  static const _kBuddyTone = 'pref_buddy_tone';
  static const _kDailyReminder = 'pref_daily_reminder_on';
  static const _kReminderTime = 'pref_reminder_time';
  static const _kStreakAlert = 'pref_streak_alert_on';
  static const _kWeakSubjects = 'pref_weak_subjects';
  static const _kExamTargetDate = 'pref_exam_target_date';

  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      isDarkNotifier.value = prefs.getBool(_kDark) ?? isDarkNotifier.value;
      languageNotifier.value =
          prefs.getString(_kLang) ?? languageNotifier.value;
      dailyGoalMinutes.value =
          prefs.getInt(_kDailyGoal) ?? dailyGoalMinutes.value;
      buddyTone.value = prefs.getString(_kBuddyTone) ?? buddyTone.value;
      dailyReminderOn.value =
          prefs.getBool(_kDailyReminder) ?? dailyReminderOn.value;
      reminderTime.value =
          prefs.getString(_kReminderTime) ?? reminderTime.value;
      streakAlertOn.value =
          prefs.getBool(_kStreakAlert) ?? streakAlertOn.value;
      final savedWeak = prefs.getStringList(_kWeakSubjects);
      if (savedWeak != null) {
        weakSubjectsNotifier.value = savedWeak;
      }
      final savedExamDate = prefs.getString(_kExamTargetDate);
      if (savedExamDate != null) {
        examTargetDateNotifier.value = savedExamDate;
      }

      isDarkNotifier.addListener(() => prefs.setBool(_kDark, isDarkNotifier.value));
      examTargetDateNotifier.addListener(
        () => prefs.setString(_kExamTargetDate, examTargetDateNotifier.value),
      );
      languageNotifier
          .addListener(() => prefs.setString(_kLang, languageNotifier.value));
      dailyGoalMinutes
          .addListener(() => prefs.setInt(_kDailyGoal, dailyGoalMinutes.value));
      buddyTone.addListener(() => prefs.setString(_kBuddyTone, buddyTone.value));
      dailyReminderOn.addListener(
          () => prefs.setBool(_kDailyReminder, dailyReminderOn.value));
      reminderTime
          .addListener(() => prefs.setString(_kReminderTime, reminderTime.value));
      streakAlertOn
          .addListener(() => prefs.setBool(_kStreakAlert, streakAlertOn.value));
      weakSubjectsNotifier.addListener(
          () => prefs.setStringList(_kWeakSubjects, weakSubjectsNotifier.value));
    } catch (_) {
      // Ignore persistence errors in tests or restricted environments.
    }
  }
}

/// Inherited wrapper around [isDarkNotifier]. Call `AppThemeScope.of(context)`
/// in any screen's `build()` so dark-mode toggles rebuild it instantaneously.
class AppThemeScope extends InheritedNotifier<ValueNotifier<bool>> {
  const AppThemeScope({
    super.key,
    required ValueNotifier<bool> super.notifier,
    required super.child,
  });

  static bool of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
    return widget?.notifier?.value ?? isDarkNotifier.value;
  }
}

/// Inherited wrapper around [languageNotifier]. Placed once, high up,
/// via MaterialApp's `builder` — so it sits above the Navigator and
/// survives route pushes/pops untouched.
class AppLocale extends InheritedNotifier<ValueNotifier<String>> {
  const AppLocale({
    super.key,
    required ValueNotifier<String> super.notifier,
    required super.child,
  });

  static String of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<AppLocale>();
    return widget?.notifier?.value ?? 'en';
  }
}

/// Looks up [key] in the current language. Calling this inside a
/// widget's build method both fetches the string AND registers that
/// widget to rebuild whenever the language changes.
String tr(BuildContext context, String key) {
  final lang = AppLocale.of(context);
  return _strings[key]?[lang] ?? _strings[key]?['en'] ?? key;
}

final Map<String, Map<String, String>> _strings = {
  // Onboarding
  'onb_skip': {'en': 'Skip', 'hi': 'छोड़ें'},
  'onb_next': {'en': 'Next', 'hi': 'आगे'},
  'onb_continue': {'en': 'Continue', 'hi': 'जारी रखें'},
  'onb_start': {'en': "Let's get started", 'hi': 'शुरू करें'},
  'onb1_title': {'en': 'Learn with\nAI Buddy', 'hi': 'AI बडी के साथ\nपढ़ाई करें'},
  'onb1_body': {
    'en': 'Ask doubts anytime by voice or text and get clear, step-by-step explanations tailored to your class.',
    'hi': 'कभी भी आवाज़ या टेक्स्ट से सवाल पूछें और अपनी कक्षा के अनुसार आसान स्टेप-बाय-स्टेप जवाब पाएं।',
  },
  'onb2_title': {'en': 'Personalized\nLearning Path', 'hi': 'आपका पर्सनल\nलर्निंग प्लान'},
  'onb2_body': {
    'en': 'Smart daily study plans, focused revision checklists, and guidance built around your weak topics.',
    'hi': 'रोज़ाना स्टडी प्लान, फोकस्ड रिवीज़न चेकलिस्ट और कमज़ोर टॉपिक्स के लिए सही मार्गदर्शन।',
  },
  'onb3_title': {'en': 'Curated Study\nMaterial & Insights', 'hi': 'चुनिंदा स्टडी\nमटेरियल और प्रगति'},
  'onb3_body': {
    'en': 'Scan your marksheet, track chapter accuracy, and recharge with quick brain-break mini games.',
    'hi': 'मार्कशीट स्कैन करें, हर चैप्टर की सटीकता ट्रैक करें और माइंड-फ्रेश गेम्स खेलें।',
  },

  // Auth
  'auth_tagline': {'en': 'Your personal mentor for Class 10 & 12', 'hi': 'कक्षा 10 और 12 के लिए आपका पर्सनल मेंटर'},
  'auth_login': {'en': 'Login', 'hi': 'लॉग इन'},
  'auth_signup': {'en': 'Sign Up', 'hi': 'साइन अप'},
  'auth_new': {'en': 'Create account', 'hi': 'खाता बनाएं'},
  'login_welcome': {'en': 'Welcome back!', 'hi': 'वापसी पर स्वागत है!'},
  'login_sub': {'en': 'Log in to pick up right where you left off.', 'hi': 'जहाँ छोड़ा था वहीं से जारी रखने के लिए लॉग इन करें।'},
  'login_title': {'en': 'Login', 'hi': 'लॉग इन'},
  'email_hint': {'en': 'Enter your email', 'hi': 'अपना ईमेल दर्ज करें'},
  'password_hint': {'en': 'Enter your password', 'hi': 'अपना पासवर्ड दर्ज करें'},
  'forgot_password': {'en': 'Forgot Password?', 'hi': 'पासवर्ड भूल गए?'},
  'or_continue_with': {'en': 'or continue with', 'hi': 'या इसके साथ जारी रखें'},
  'or_signup_with': {'en': 'or sign up with', 'hi': 'या इसके साथ साइन अप करें'},
  'google': {'en': 'Google', 'hi': 'Google'},
  'phone_otp': {'en': 'Phone OTP', 'hi': 'फ़ोन OTP'},
  'new_here': {'en': 'New here? ', 'hi': 'नए हैं? '},
  'create_account_link': {'en': 'Create an account', 'hi': 'खाता बनाएं'},
  'already_have_account': {'en': 'Already have an account? ', 'hi': 'पहले से खाता है? '},
  'login_link': {'en': 'Log in', 'hi': 'लॉग इन करें'},

  // Register
  'register_title': {'en': 'Create your account', 'hi': 'अपना खाता बनाएं'},
  'register_sub': {
    'en': "Let's set you up with the right material and a Buddy that knows your class.",
    'hi': 'सही सामग्री और आपकी कक्षा जानने वाले बडी के साथ शुरुआत करते हैं।',
  },
  'pick_avatar': {'en': 'Pick your avatar', 'hi': 'अपना अवतार चुनें'},
  'which_class': {'en': 'Which class are you in?', 'hi': 'आप किस कक्षा में हैं?'},
  'weak_subjects': {'en': 'Which subjects need the most help?', 'hi': 'किन विषयों में सबसे ज़्यादा मदद चाहिए?'},
  'weak_subjects_sub': {
    'en': 'Buddy will prioritize these first — pick as many as apply',
    'hi': 'बडी इन्हें पहले प्राथमिकता देगा — जितने लागू हों उतने चुनें',
  },
  'your_details': {'en': 'Your details', 'hi': 'आपकी जानकारी'},
  'full_name_hint': {'en': 'Full name', 'hi': 'पूरा नाम'},
  'confirm_password_hint': {'en': 'Confirm password', 'hi': 'पासवर्ड की पुष्टि करें'},
  'create_account_btn': {'en': 'Create Student Profile', 'hi': 'छात्र प्रोफ़ाइल बनाएं'},

  // Phone OTP
  'verify_phone': {'en': 'Verify your phone', 'hi': 'अपना फ़ोन सत्यापित करें'},
  'enter_code': {'en': 'Enter the code', 'hi': 'कोड दर्ज करें'},
  'send_code': {'en': 'Send code', 'hi': 'कोड भेजें'},
  'verify_continue': {'en': 'Verify & continue', 'hi': 'सत्यापित करें और जारी रखें'},
  'resend': {'en': "Didn't get it? Resend", 'hi': 'कोड नहीं मिला? दोबारा भेजें'},

  // Home & Nav
  'greet_morning': {'en': 'Good morning', 'hi': 'सुप्रभात'},
  'greet_afternoon': {'en': 'Good afternoon', 'hi': 'नमस्कार'},
  'greet_evening': {'en': 'Good evening', 'hi': 'शुभ संध्या'},
  'greet_night': {'en': 'Good evening', 'hi': 'शुभ संध्या'},
  'greet_late': {'en': 'Good evening', 'hi': 'शुभ संध्या'},
  'board_exam_mode': {'en': 'Board exam mode on', 'hi': 'बोर्ड परीक्षा मोड चालू'},
  'class_label': {'en': 'Class', 'hi': 'कक्षा'},
  'nav_home': {'en': 'Home', 'hi': 'होम'},
  'nav_progress': {'en': 'Progress', 'hi': 'प्रगति'},
  'nav_learn': {'en': 'Learn', 'hi': 'पढ़ाई'},
  'nav_study': {'en': 'Study', 'hi': 'पढ़ाई'},
  'nav_profile': {'en': 'Profile', 'hi': 'प्रोफ़ाइल'},
  'nav_buddy': {'en': 'Buddy', 'hi': 'बडी'},
  'ask_buddy': {'en': 'Ask Buddy', 'hi': 'बडी से पूछें'},
  'todays_focus': {'en': "Today's focus", 'hi': 'आज का लक्ष्य'},
  'goals_done': {'en': '3 of 4 goals done', 'hi': '4 में से 3 लक्ष्य पूरे'},
  'xp_level': {'en': '2,450 XP · Level 4', 'hi': '2,450 XP · लेवल 4'},
  'subjects': {'en': 'Subjects', 'hi': 'विषय'},
  'view_all': {'en': 'View all', 'hi': 'सभी देखें'},
  'continue_learning': {'en': 'Continue learning', 'hi': 'पढ़ाई जारी रखें'},
  'quick_tools': {'en': 'Quick tools', 'hi': 'त्वरित टूल्स'},
  'marksheet_scan': {'en': 'Marksheet Scan', 'hi': 'मार्कशीट स्कैन'},
  'score_breakdown': {'en': 'Score breakdown', 'hi': 'अंकों का विश्लेषण'},
  'brain_break': {'en': 'Brain Break', 'hi': 'ब्रेन ब्रेक'},
  'focus_games': {'en': 'Quick focus games', 'hi': 'दिमागी गेम्स'},
  'study_reminders': {'en': 'Study Reminders', 'hi': 'पढ़ाई के रिमाइंडर'},
  'today': {'en': 'Today', 'hi': 'आज'},
  'todays_plan': {'en': "Today's plan", 'hi': 'आज की योजना'},
  'complete': {'en': 'complete', 'hi': 'पूर्ण'},
  'minutes_today': {'en': 'min today', 'hi': 'मिनट आज'},
  'chapters_left': {'en': 'chapters left', 'hi': 'चैप्टर बाकी'},
  'day_streak': {'en': 'day streak', 'hi': 'दिन की स्ट्रीक'},

  // Study Tasks / Learn
  'study_tasks_title': {'en': 'Study Tasks', 'hi': 'अध्ययन कार्य'},
  'study_tasks_sub': {'en': 'Tap any task to update progress', 'hi': 'प्रगति अपडेट करने के लिए टैप करें'},
  'careers': {'en': 'Careers', 'hi': 'करियर'},
  'career_pathways': {'en': 'Career Pathways', 'hi': 'करियर विकल्प'},
  'todays_schedule': {'en': "Today's schedule · 6.5 hrs", 'hi': 'आज का शेड्यूल · 6.5 घंटे'},
  'chapters_queued': {'en': 'chapters queued', 'hi': 'चैप्टर तय हैं'},
  'tap_to_log': {'en': 'Tap any chapter to log progress.', 'hi': 'प्रगति जोड़ने के लिए चैप्टर पर टैप करें।'},
  'all_tasks': {'en': 'All Tasks', 'hi': 'सभी कार्य'},
  'mark_progress': {'en': 'Mark +25% Progress', 'hi': '+25% प्रगति जोड़ें'},
  'reset_progress': {'en': 'Reset Progress', 'hi': 'प्रगति रीसेट करें'},
  'ask_about_topic': {'en': 'Ask Buddy about this topic', 'hi': 'इस टॉपिक पर बडी से पूछें'},
  'study_title': {'en': 'Study material', 'hi': 'अध्ययन सामग्री'},
  'study_sub': {'en': 'Sorted by what actually gets you marks.', 'hi': 'जो असल में नंबर दिलाए, वही ऊपर।'},

  // Progress / My Learning
  'my_learning': {'en': 'My Learning', 'hi': 'मेरी पढ़ाई'},
  'weekly_perf_sub': {'en': 'Weekly performance & accuracy', 'hi': 'साप्ताहिक प्रदर्शन और सटीकता'},
  'this_week': {'en': 'This Week', 'hi': 'इस सप्ताह'},
  'tab_overview': {'en': 'Overview', 'hi': 'सारांश'},
  'tab_subjects': {'en': 'Subjects', 'hi': 'विषय'},
  'tab_tests': {'en': 'Tests', 'hi': 'टेस्ट'},
  'study_time': {'en': 'Study time', 'hi': 'पढ़ाई का समय'},
  'vs_last_week': {'en': '+18% vs last week', 'hi': 'पिछले सप्ताह से +18%'},
  'tests_taken': {'en': 'Tests Taken', 'hi': 'दिए गए टेस्ट'},
  'four_this_week': {'en': '4 this week', 'hi': 'इस सप्ताह 4'},
  'accuracy': {'en': 'Accuracy', 'hi': 'सटीकता'},
  'five_improved': {'en': '+5% improved', 'hi': '+5% सुधार'},
  'weekly_goal': {'en': 'Weekly Goal', 'hi': 'साप्ताहिक लक्ष्य'},
  'complete_five_tests': {'en': 'Complete 5 practice tests', 'hi': '5 प्रैक्टिस टेस्ट पूरे करें'},
  'two_tests_left': {'en': '2 mock tests remaining this week.', 'hi': 'इस सप्ताह 2 मॉक टेस्ट बाकी हैं।'},
  'completed': {'en': 'Completed', 'hi': 'पूर्ण'},
  'upcoming': {'en': 'Upcoming', 'hi': 'आगामी'},
  'progress_title': {'en': 'Your progress', 'hi': 'आपकी प्रगति'},
  'progress_sub': {'en': 'The clearer things are before exams, the better.', 'hi': 'परीक्षा से पहले जितना स्पष्ट, उतना बेहतर।'},
  'stat_streak': {'en': 'Day streak', 'hi': 'दिन की स्ट्रीक'},
  'stat_score': {'en': 'Avg. score', 'hi': 'औसत स्कोर'},
  'stat_weak': {'en': 'Weak spots', 'hi': 'कमज़ोर विषय'},
  'subject_wise': {'en': 'Subject-wise', 'hi': 'विषय अनुसार'},
  'practice_first': {'en': 'Practice these first', 'hi': 'पहले इनका अभ्यास करें'},
  'practice_btn': {'en': 'Practice', 'hi': 'अभ्यास करें'},

  // Chat
  'ai_buddy': {'en': 'Learn Buddy Mentor', 'hi': 'Learn Buddy Mentor'},
  'tutor_online': {'en': 'Tutor · Online', 'hi': 'ट्यूटर · ऑनलाइन'},
  'voice': {'en': 'Voice', 'hi': 'आवाज़'},
  'listening': {'en': 'Listening', 'hi': 'सुन रहा है'},
  'try_asking': {'en': 'Try asking about', 'hi': 'ये पूछ कर देखें'},
  'chat_input_hint': {'en': 'Ask any doubt or concept...', 'hi': 'कोई भी सवाल या टॉपिक पूछें...'},
  'buddy_thinking': {'en': 'Learn Buddy Mentor is thinking...', 'hi': 'Learn Buddy Mentor सोच रहा है...'},
  'stop': {'en': 'Stop', 'hi': 'रोकें'},
  'buddy_mentor': {'en': 'Your mentor · online', 'hi': 'आपका मेंटर · ऑनलाइन'},
  'todays_plan_card': {'en': "Today's plan", 'hi': 'आज की योजना'},
  'lets_start': {'en': "Let's start", 'hi': 'शुरू करें'},
  'later': {'en': 'Later', 'hi': 'बाद में'},

  // Settings
  'settings_title': {'en': 'Settings', 'hi': 'सेटिंग्स'},
  'settings_sub': {'en': 'Profile, theme & study preferences', 'hi': 'प्रोफ़ाइल, थीम और अध्ययन प्राथमिकताएं'},
  'dark_mode': {'en': 'Dark mode', 'hi': 'डार्क मोड'},
  'dark_mode_sub': {'en': 'Easier on the eyes at night', 'hi': 'रात में आँखों के लिए आरामदायक'},
  'app_language': {'en': 'App language', 'hi': 'ऐप की भाषा'},
  'app_language_sub': {'en': 'Changes text across the whole app', 'hi': 'पूरे ऐप का टेक्स्ट बदलता है'},
  'appearance': {'en': 'Appearance', 'hi': 'रूप-रंग'},
  'profile': {'en': 'Profile', 'hi': 'प्रोफ़ाइल'},
  'edit_profile': {'en': 'Edit', 'hi': 'बदलें'},
  'edit_profile_title': {'en': 'Edit profile', 'hi': 'प्रोफ़ाइल संपादित करें'},
  'save': {'en': 'Save', 'hi': 'सेव करें'},
  'cancel': {'en': 'Cancel', 'hi': 'रद्द करें'},
  'logout': {'en': 'Log out', 'hi': 'लॉग आउट'},
  'logout_confirm_title': {'en': 'Log out?', 'hi': 'लॉग आउट करें?'},
  'logout_confirm_body': {
    'en': "You'll need to log in again to continue.",
    'hi': 'जारी रखने के लिए आपको फिर से लॉग इन करना होगा।',
  },
  'notifications': {'en': 'Notifications', 'hi': 'सूचनाएं'},
  'daily_reminder': {'en': 'Daily reminder', 'hi': 'रोज़ाना रिमाइंडर'},
  'daily_reminder_sub': {'en': 'Buddy nudges you to study', 'hi': 'बडी आपको पढ़ने के लिए याद दिलाता है'},
  'reminder_time': {'en': 'Reminder time', 'hi': 'रिमाइंडर का समय'},
  'streak_alert': {'en': 'Streak alerts', 'hi': 'स्ट्रीक अलर्ट'},
  'streak_alert_sub': {
    'en': 'Get notified before you lose your streak',
    'hi': 'स्ट्रीक टूटने से पहले सूचना पाएं',
  },
  'study_prefs': {'en': 'Study preferences', 'hi': 'अध्ययन प्राथमिकताएं'},
  'daily_goal': {'en': 'Daily study goal', 'hi': 'दैनिक अध्ययन लक्ष्य'},
  'min_per_day': {'en': 'min / day', 'hi': 'मिनट / दिन'},
  'buddy_tone': {'en': "Buddy's tone", 'hi': 'बडी का अंदाज़'},
  'tone_friendly': {'en': 'Friendly', 'hi': 'दोस्ताना'},
  'tone_strict': {'en': 'Strict', 'hi': 'सख्त'},
  'tone_motivational': {'en': 'Motivational', 'hi': 'प्रेरक'},
  'about_help': {'en': 'About & help', 'hi': 'ऐप और सहायता'},
  'version': {'en': 'Version', 'hi': 'वर्शन'},
  'rate_app': {'en': 'Rate the app', 'hi': 'ऐप को रेट करें'},
  'send_feedback': {'en': 'Send feedback', 'hi': 'फीडबैक भेजें'},
  'contact_support': {'en': 'Contact support', 'hi': 'सहायता से संपर्क करें'},
  'terms_privacy': {'en': 'Terms & Privacy Policy', 'hi': 'नियम और गोपनीयता नीति'},

  // Class Selection
  'choose_class_sub': {
    'en': 'Choose your current academic class',
    'hi': 'अपनी वर्तमान कक्षा चुनें',
  },
  'class_10_title': {'en': 'Class 10th', 'hi': 'कक्षा 10वीं'},
  'class_10_sub': {
    'en': 'Build a strong foundation for your future board exams',
    'hi': 'अपनी बोर्ड परीक्षाओं के लिए मज़बूत नींव बनाएं',
  },
  'class_12_title': {'en': 'Class 12th', 'hi': 'कक्षा 12वीं'},
  'class_12_sub': {
    'en': 'Excel in your board exams and explore career options',
    'hi': 'बोर्ड परीक्षा में उत्कृष्ट प्रदर्शन करें और करियर विकल्प जानें',
  },

  // Marksheet & Roadmap
  'upload_marksheet_title': {'en': 'Upload Your Marksheet', 'hi': 'अपनी मार्कशीट अपलोड करें'},
  'upload_marksheet_sub': {
    'en': 'Scan or upload your Class 10/12 marksheet to get a personalized learning plan.',
    'hi': 'पर्सनल स्टडी प्लान पाने के लिए कक्षा 10/12 की मार्कशीट स्कैन या अपलोड करें।',
  },
  'upload_marksheet_btn': {'en': 'Upload Marksheet', 'hi': 'मार्कशीट अपलोड करें'},
  'extracting_marksheet': {'en': 'Extracting marksheet...', 'hi': 'मार्कशीट स्कैन हो रही है...'},
  'take_photo': {'en': 'Take Photo', 'hi': 'फ़ोटो लें'},
  'choose_file': {'en': 'Choose File', 'hi': 'फ़ाइल चुनें'},
  'data_secure_note': {
    'en': 'Your data is secure and only used to\ncreate your learning plan.',
    'hi': 'आपका डेटा सुरक्षित है और केवल आपका\nस्टडी प्लान बनाने के लिए उपयोग होता है।',
  },
  'continue_sample': {'en': 'Continue with Sample Data →', 'hi': 'सैंपल डेटा के साथ आगे बढ़ें →'},
  'extracted_results': {'en': 'Extracted Results', 'hi': 'प्राप्त परिणाम'},
  'marksheet_processed': {'en': 'Marksheet processed successfully!', 'hi': 'मार्कशीट सफलतापूर्वक प्रोसेस हो गई!'},
  'subject_col': {'en': 'Subject', 'hi': 'विषय'},
  'marks_obtained_col': {'en': 'Marks Obtained', 'hi': 'प्राप्त अंक'},
  'academic_insight': {'en': 'Academic Insight (AI)', 'hi': 'शैक्षणिक विश्लेषण (AI)'},
  'generate_study_plan': {'en': 'Generate Study Plan', 'hi': 'स्टडी प्लान बनाएं'},
  'roadmap_title': {'en': 'Your Personalized\nStudy Roadmap', 'hi': 'आपका पर्सनल\nस्टडी रोडमैप'},
  'roadmap_sub': {
    'en': 'AI-created plan based on your performance, goals and available time.',
    'hi': 'आपके प्रदर्शन, लक्ष्य और उपलब्ध समय के अनुसार AI द्वारा बनाया गया प्लान।',
  },
  'start_learning': {'en': 'Start Learning', 'hi': 'पढ़ाई शुरू करें'},

  // Brain Break
  'brain_break_heading': {'en': 'Time for a quick break!', 'hi': 'थोड़े ब्रेक का समय!'},
  'brain_break_sub': {
    'en': 'Pick a mini-game to refresh your mind before jumping back into your studies.',
    'hi': 'पढ़ाई पर लौटने से पहले दिमाग तरोताज़ा करने के लिए एक मिनी-गेम चुनें।',
  },
  'game_math_title': {'en': 'Quick Math Sprint', 'hi': 'क्विक मैथ स्प्रिंट'},
  'game_math_sub': {
    'en': '30 seconds. How many can you solve?',
    'hi': '30 सेकंड में कितने सवाल हल कर सकते हैं?',
  },
  'game_memory_title': {'en': 'Memory Match', 'hi': 'मेमोरी मैच'},
  'game_memory_sub': {
    'en': 'Match the subjects to test your memory.',
    'hi': 'याददाश्त परखने के लिए विषयों के जोड़े मिलाएं।',
  },
  'game_ttt_title': {'en': 'Tic-Tac-Toe vs Buddy', 'hi': 'टिक-टैक-टो बनाम बडी'},
  'game_ttt_sub': {
    'en': 'A classic game against your study buddy.',
    'hi': 'अपने स्टडी बडी के साथ एक क्लासिक गेम।',
  },
  'play_again': {'en': 'Play Again', 'hi': 'फिर से खेलें'},
  'back_to_games': {'en': 'Back to games', 'hi': 'गेम्स पर वापस जाएं'},
  'splash_tagline': {
    'en': 'Your AI Study Companion',
    'hi': 'आपका AI स्टडी साथी',
  },
  'score_label': {'en': 'Score', 'hi': 'स्कोर'},
  'moves_label': {'en': 'Moves', 'hi': 'चालें'},
  'your_turn': {'en': 'Your turn (X)', 'hi': 'आपकी बारी (X)'},
  'buddy_turn': {'en': 'Buddy is thinking...', 'hi': 'बडी सोच रहा है...'},
  'you_won': {'en': 'You won!', 'hi': 'आप जीत गए!'},
  'ai_won': {'en': 'AI Mentor won!', 'hi': 'AI मेंटर जीत गया!'},
  'draw_title': {'en': "It's a draw!", 'hi': 'मैच ड्रॉ रहा!'},
  'you_won_msg': {
    'en': 'Great moves! You outsmarted me this time.',
    'hi': 'शानदार चालें! इस बार आपने मुझे हरा दिया।',
  },
  'ai_won_msg': {
    'en': "Good game! Don't worry, I practice a lot. Rematch?",
    'hi': 'अच्छा खेले! चिंता मत करो, मैं बहुत अभ्यास करता हूँ। फिर से खेलें?',
  },
  'draw_msg': {
    'en': "Wow, we're evenly matched! Another round?",
    'hi': 'वाह, बराबर की टक्कर रही! एक और राउंड?',
  },
  'memory_won_title': {'en': 'Memory Master!', 'hi': 'मेमोरी मास्टर!'},
  'times_up': {'en': "Time's Up!", 'hi': 'समय समाप्त!'},
  'incredible_speed': {'en': 'Incredible Speed!', 'hi': 'कमाल की रफ़्तार!'},
};
