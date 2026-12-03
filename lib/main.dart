import 'package:material_ui/material_ui.dart';

import 'data/database/app_database.dart';
import 'data/repositories/sqlite_inventory_repository.dart';
import 'state/shop_controller.dart';
import 'ui/screens/app_shell.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final database = AppDatabase();
  final repository = SqliteInventoryRepository(database);
  final controller = ShopController(repository);
  await controller.initialize();

  runApp(RaheemElectronicsApp(controller: controller));
}

class RaheemElectronicsApp extends StatelessWidget {
  const RaheemElectronicsApp({super.key, required this.controller});

  final ShopController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Raheem Electronics',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: AppShell(controller: controller),
    );
  }
}
