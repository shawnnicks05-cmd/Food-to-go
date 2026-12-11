import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_screen.dart';
import 'services/app_data.dart';
import 'services/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://csofjnidriuxxhrwzszn.supabase.co',
  );

  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_mgKw3tvEdOds8sLxxFat5Q_n8qIXvbD',
  );

  final configured =
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  if (configured) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }

  runApp(FoodToGoApp(supabaseConfigured: configured));
}

class FoodToGoApp extends StatefulWidget {
  const FoodToGoApp({super.key, required this.supabaseConfigured});

  final bool supabaseConfigured;

  @override
  State<FoodToGoApp> createState() => _FoodToGoAppState();
}

class _FoodToGoAppState extends State<FoodToGoApp> {
  late final AppData appData = AppData(
    client: widget.supabaseConfigured ? Supabase.instance.client : null,
  );

  ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF315A49),
          brightness: brightness,
        ).copyWith(
          surface: dark ? const Color(0xFF151D19) : const Color(0xFFFAF8F3),
          surfaceContainerLow: dark
              ? const Color(0xFF1B2520)
              : const Color(0xFFFFFFFF),
          primary: dark ? const Color(0xFFA6D2BA) : const Color(0xFF315A49),
          onPrimary: dark ? const Color(0xFF163628) : Colors.white,
          primaryContainer: dark
              ? const Color(0xFF294737)
              : const Color(0xFFDCEBDF),
          onPrimaryContainer: dark
              ? const Color(0xFFDFF5E6)
              : const Color(0xFF18392A),
          tertiaryContainer: dark
              ? const Color(0xFF573E17)
              : const Color(0xFFFFE7BA),
          onTertiaryContainer: dark
              ? const Color(0xFFFFE7BA)
              : const Color(0xFF51360D),
        );
    final radius = BorderRadius.circular(16);
    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    final base = ThemeData(colorScheme: colors, useMaterial3: true);

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      scaffoldBackgroundColor: colors.surface,
      dividerTheme: DividerThemeData(color: colors.outlineVariant),
      drawerTheme: DrawerThemeData(
        backgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
    );
  }

  @override
  void dispose() {
    appData.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Food to Go',
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          themeMode: mode,
          home: AuthScreen(
            supabaseConfigured: widget.supabaseConfigured,
            appData: appData,
          ),
        );
      },
    );
  }
}
