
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
  const FoodToGoApp({
    super.key,
    required this.supabaseConfigured,
  });

  final bool supabaseConfigured;

  @override
  State<FoodToGoApp> createState() => _FoodToGoAppState();
}

class _FoodToGoAppState extends State<FoodToGoApp> {
  late final AppData appData = AppData(
    client: widget.supabaseConfigured
        ? Supabase.instance.client
        : null,
  );

  // ------------------------------------------------------------
  // COLOR PALETTE
  // ------------------------------------------------------------

  static const Color cream = Color(0xFFF5EECD);
  static const Color sage = Color(0xFFC5C598);
  static const Color olive = Color(0xFF8D9059);
  static const Color burgundy = Color(0xFF8E1523);

  ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;

    final colors = ColorScheme.fromSeed(
      seedColor: olive,
      brightness: brightness,
    ).copyWith(
      primary: dark ? olive : burgundy,
      onPrimary: Colors.white,

      secondary: dark ? sage : olive,
      onSecondary: dark
          ? const Color(0xFF292B20)
          : Colors.white,

      tertiary: sage,

      surface: dark
          ? const Color(0xFF171A13)
          : cream,

      onSurface: dark
          ? const Color(0xFFF4F0DE)
          : const Color(0xFF302D23),

      surfaceContainerLow: dark
          ? const Color(0xFF22271D)
          : const Color(0xFFFFFAE9),

      surfaceContainer: dark
          ? const Color(0xFF292F23)
          : const Color(0xFFECE5C8),

      primaryContainer: dark
          ? const Color(0xFF343A28)
          : sage,

      onPrimaryContainer: dark
          ? const Color(0xFFECEEDC)
          : const Color(0xFF292B20),

      secondaryContainer: dark
          ? const Color(0xFF353C2A)
          : const Color(0xFFE7E2BF),

      onSecondaryContainer: dark
          ? const Color(0xFFE7EBD6)
          : const Color(0xFF343524),

      outline: dark
          ? const Color(0xFF646B50)
          : const Color(0xFFAAA786),

      outlineVariant: dark
          ? const Color(0xFF3B4232)
          : const Color(0xFFD8D1B3),

      error: dark
          ? const Color(0xFFFFB4AB)
          : const Color(0xFFBA3030),
    );

    final radius = BorderRadius.circular(18);

    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(
        color: colors.outlineVariant,
      ),
    );

    final base = ThemeData(
      colorScheme: colors,
      useMaterial3: true,
    );

    return base.copyWith(
      scaffoldBackgroundColor: colors.surface,

      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w800,
        ),
      ),

      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: colors.outlineVariant,
          ),
        ),
      ),

      drawerTheme: DrawerThemeData(
        backgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
        ),
      ),

      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(
            color: colors.primary,
            width: 2,
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
        ),
      ),

      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
      ),

      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),

      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(16),
          ),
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
