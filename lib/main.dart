import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'data/database/app_database.dart';
import 'data/repositories/sqlite_inventory_repository.dart';
import 'state/shop_controller.dart';
import 'ui/screens/app_shell.dart';
import 'ui/theme/app_theme.dart';

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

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
      title: 'Rahim Electronics',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _AppScrollBehavior(),
      theme: AppTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: const TextScaler.linear(0.92),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: AppShell(controller: controller),
    );
  }
}
