import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/providers/app_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/cobalt_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: ChurchManagerApp()));
}

class ChurchManagerApp extends ConsumerWidget {
  const ChurchManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final prefs = ref.watch(appPreferencesProvider);

    return MaterialApp.router(
      title: 'GhalyWorld Church Manager',
      debugShowCheckedModeBanner: false,
      theme: prefs.darkMode
          ? buildCobaltClarityTheme(highContrast: prefs.highContrast)
          : buildCobaltLightTheme(highContrast: prefs.highContrast),
      themeAnimationDuration: Duration.zero,
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final effectiveScale = (mq.textScaler.scale(1.0) * prefs.textScalePref).clamp(0.85, 2.5);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(effectiveScale),
            disableAnimations: mq.disableAnimations || prefs.reduceMotion,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
