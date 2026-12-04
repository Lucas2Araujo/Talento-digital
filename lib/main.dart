import 'package:flutter/material.dart';
import 'database/app_database.dart';
import 'database/talentos_repository.dart';
import 'screens/alunos_screen.dart';
import 'theme/app_themes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AppDatabase.setupPlatformDriver();
  await ThemeController.instance.load();

  final appDatabase = AppDatabase();
  try {
    await appDatabase.database;
  } catch (e, stack) {
    debugPrint('Erro ao inicializar banco de dados: $e\n$stack');
  }

  final repository = TalentosRepository(appDatabase);

  runApp(TalentoApp(repository: repository));
}

class TalentoApp extends StatelessWidget {
  final TalentosRepository repository;

  const TalentoApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeId>(
      valueListenable: ThemeController.instance,
      builder: (context, themeId, _) {
        return MaterialApp(
          title: 'Talento Digital - Exploradores',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.getTheme(themeId),
          home: AlunosScreen(repository: repository),
        );
      },
    );
  }
}
