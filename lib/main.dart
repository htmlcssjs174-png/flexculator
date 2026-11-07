import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'app_settings.dart';
import 'home_shell.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Use the system Photo Picker on Android: the user picks individual items
  // and the app needs no gallery/storage read permission.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final picker = ImagePickerPlatform.instance;
    if (picker is ImagePickerAndroid) picker.useAndroidPhotoPicker = true;
  }

  final settings = await AppSettings.load();
  runApp(FlexculatorApp(settings: settings));
}

class FlexculatorApp extends StatelessWidget {
  const FlexculatorApp({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: settings,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Flexculator',
          themeMode: settings.themeMode,
          theme: buildTheme(Brightness.light, settings.accent),
          darkTheme: buildTheme(Brightness.dark, settings.accent),
          home: const HomeShell(),
        ),
      ),
    );
  }
}
