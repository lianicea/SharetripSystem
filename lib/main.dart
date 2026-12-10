
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_colors.dart';
import 'screens/login_screen.dart';
import 'screens/reset_password_screen.dart';
import 'services/notification_helper.dart';
import 'services/theme_service.dart';

final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://jcnnvxhqfhkpitikoymp.supabase.co', // PALITAN MO ITO
    anonKey: 'sb_publishable_W4wZHBLYjoiVYKi9Nklp0w_Hwy2SKqJ', // PALITAN MO ITO
  );

  await NotificationHelper.initialize();

  runApp(const ShareTripApp());
}

class ShareTripApp extends StatefulWidget {
  const ShareTripApp({super.key});

  @override
  State<ShareTripApp> createState() => _ShareTripAppState();
}

class _ShareTripAppState extends State<ShareTripApp> {
  StreamSubscription<AuthState>? _authSubscription;
  bool _isOpeningResetScreen = false;

  @override
  void initState() {
    super.initState();

    _listenToPasswordRecovery();
  }

  void _listenToPasswordRecovery() {
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange
        .listen((authState) {
      if (authState.event == AuthChangeEvent.passwordRecovery) {
        _openResetPasswordScreen();
      }
    });
  }

  void _openResetPasswordScreen() {
    if (_isOpeningResetScreen) return;

    _isOpeningResetScreen = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = navigatorKey.currentState;

      if (navigator == null) {
        _isOpeningResetScreen = false;
        return;
      }

      navigator.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const ResetPasswordScreen(),
        ),
        (route) => false,
      );
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.themeMode,
      builder: (context, currentMode, child) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          title: 'ShareTrip',
          themeMode: currentMode,
          theme: ThemeData(
            brightness: Brightness.light,
            fontFamily: 'Inter',
            scaffoldBackgroundColor: AppColors.bgLight,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primaryPurple,
            ),
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: 'Inter',
            scaffoldBackgroundColor: const Color(0xFF0F0C29),
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primaryPurple,
              brightness: Brightness.dark,
            ),
          ),
          home: const LoginScreen(),
        );
      },
    );
  }
}
