import 'package:material_ui/material_ui.dart';

/// Central look & feel. Change the seed colour to re-brand the whole app.
class AppTheme {
  static const Color brand = Color(0xFF4F46E5);   // indigo
  static const Color accent = Color(0xFF06B6D4);  // cyan
  static const Color bg = Color(0xFFF5F6FB);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.light, surface: Colors.white);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Segoe UI',
      scaffoldBackgroundColor: bg,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF3F4F9),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: brand, width: 1.6)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.white,
        indicatorColor: brand.withAlpha(30),
        selectedIconTheme: const IconThemeData(color: brand),
        selectedLabelTextStyle: const TextStyle(color: brand, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Colour + icon per resource type so lists are easy to scan.
class TypeStyle {
  final IconData icon;
  final Color color;
  final String label;
  const TypeStyle(this.icon, this.color, this.label);

  static TypeStyle of(String type) => switch (type) {
        'pdf' => const TypeStyle(Icons.picture_as_pdf_rounded, Color(0xFFE5484D), 'PDF'),
        'image' => const TypeStyle(Icons.image_rounded, Color(0xFF12A594), 'Image'),
        'video' => const TypeStyle(Icons.play_circle_rounded, Color(0xFF8E4EC6), 'Video'),
        _ => const TypeStyle(Icons.sticky_note_2_rounded, Color(0xFFF5A524), 'Note'),
      };
}

/// Rounded white card with a hairline border. Used everywhere instead of the raw Card
/// so the look is identical on every Flutter version.
class AppCard extends StatelessWidget {
  final Widget child;
  const AppCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Card(
        elevation: 0,
        color: Colors.white,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.black.withAlpha(15)),
        ),
        child: child,
      );
}
