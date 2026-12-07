import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme/app_theme.dart';
import 'state/app_settings.dart';
import 'screens/splash_screen.dart';
import 'config/api_config.dart';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    BrowserContextMenu.disableContextMenu();
  } catch (_) {}
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await AppSettings.init();
  await ApiConfig.init();
  runApp(const LearnBuddyApp());
}

class LearnBuddyApp extends StatelessWidget {
  const LearnBuddyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuilding MaterialApp with a fresh theme on dark-mode toggle is
    // the standard Flutter pattern — it does NOT reset the Navigator,
    // and it correctly cascades to every screen already on the stack.
    return AnimatedBuilder(
      animation: isDarkNotifier,
      builder: (context, _) {
        return MaterialApp(
          title: 'Learn Buddy',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          home: const SplashScreen(),
          // AppLocale sits above the Navigator so it survives every push/pop.
          // On wide desktop/web browsers (> 540px), frame the app cleanly at
          // mobile proportions so buttons and cards never stretch edge-to-edge.
          builder: (context, child) {
            final app = AppThemeScope(
              notifier: isDarkNotifier,
              child: AppLocale(
                notifier: languageNotifier,
                child: child!,
              ),
            );
            return LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth <= 540) return app;
                final isDark = isDarkNotifier.value;
                final availableHeight = constraints.maxHeight - 32;
                final frameHeight = availableHeight <= 0
                    ? constraints.maxHeight
                    : availableHeight.clamp(0.0, 880.0);
                final baseMedia = MediaQuery.of(context);
                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0xFF0C0915), Color(0xFF1A142D)]
                          : const [Color(0xFFF3ECF9), Color(0xFFFAECE1)],
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 430,
                      height: frameHeight,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: AppColors.borderHighlight.withOpacity(0.65),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.deepLavender.withOpacity(
                              isDark ? 0.45 : 0.16,
                            ),
                            blurRadius: 38,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: MediaQuery(
                          data: baseMedia.copyWith(
                            size: Size(430, frameHeight),
                          ),
                          child: app,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
