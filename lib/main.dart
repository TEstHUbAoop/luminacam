import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/camera/camera_screen.dart';
import 'features/camera/camera_settings_screen.dart';
import 'features/enhancer/studio_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

  await Env.load();

  if (Env.hasSupabase) {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
  }

  runApp(const ProviderScope(child: LuminaCamApp()));
}

final _router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const CameraScreen(),
    ),
    GoRoute(
      path: '/studio',
      builder: (context, state) {
        final extra = (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
        return StudioScreen(
          imagePath: extra['path'] as String? ?? '',
          initialPortraitMode: extra['portrait'] as bool? ?? false,
        );
      },
    ),
    GoRoute(
      path: '/account',
      builder: (context, state) => const AuthScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const CameraSettingsScreen(),
    ),
  ],
);

class LuminaCamApp extends StatelessWidget {
  const LuminaCamApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'LuminaCam',
      debugShowCheckedModeBanner: false,
      theme: buildLuminaTheme(),
      routerConfig: _router,
    );
  }
}
