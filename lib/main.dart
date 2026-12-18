import 'package:flutter/material.dart';
import 'database/app_database.dart';
import 'database/talentos_repository.dart';
import 'screens/totem_screen.dart';
import 'services/firestore_sync_service.dart';
import 'services/performance_service.dart';
import 'services/sound_service.dart';
import 'theme/app_themes.dart';
import 'theme/totem_skins/totem_animation.dart';
import 'theme/totem_skins/totem_skin.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AppDatabase.setupPlatformDriver();
  await PerformanceService.instance.detectAndStart();
  await ThemeController.instance.load();
  await TotemSkinController.instance.load();
  await TotemAnimationController.instance.load();
  await SoundService.instance.load();

  final appDatabase = AppDatabase();
  try {
    await appDatabase.database;
  } catch (e, stack) {
    debugPrint('Erro ao inicializar banco de dados: $e\n$stack');
  }

  final repository = TalentosRepository(appDatabase);
  AutoSyncController.instance.start(repository);

  runApp(TalentoApp(repository: repository));
}

class TalentoApp extends StatelessWidget {
  final TalentosRepository repository;

  const TalentoApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeConfig>(
      valueListenable: ThemeController.instance,
      builder: (context, themeConfig, _) {
        return MaterialApp(
          title: 'Talento Digital',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.buildTheme(themeConfig),
          home: TotemScreen(repository: repository),
        );
      },
    );
  }
}
