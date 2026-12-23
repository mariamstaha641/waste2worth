import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Appearance settings saved on the device: text size and light / dark / system theme.
final appTextScale = ValueNotifier<double>(1.0);
final appThemeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

Future<void> loadSettings() async {
  final p = await SharedPreferences.getInstance();
  appTextScale.value = p.getDouble('textScale') ?? 1.0;
  appThemeMode.value = ThemeMode.values.byName(p.getString('themeMode') ?? 'system');
}

Future<void> setTextScale(double v) async {
  appTextScale.value = v;
  final p = await SharedPreferences.getInstance();
  await p.setDouble('textScale', v);
}

Future<void> setThemeMode(ThemeMode m) async {
  appThemeMode.value = m;
  rebuildAll();
  final p = await SharedPreferences.getInstance();
  await p.setString('themeMode', m.name);
}

/// Is the dark palette in use right now (the user's choice, or the phone's setting for "system").
bool get effectiveDark => switch (appThemeMode.value) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
    };

/// Colors are read from W2W during build, so after switching theme every widget is rebuilt once.
void rebuildAll() {
  void rebuild(Element e) {
    e.markNeedsBuild();
    e.visitChildren(rebuild);
  }
  WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.rootElement?.visitChildren(rebuild));
}
