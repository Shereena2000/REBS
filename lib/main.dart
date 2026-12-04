import 'package:flutter/material.dart';
import 'features/splash_screen/splash_page.dart';
import 'core/storage/local_store.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStore.init();
  runApp(const RebsApp());
}

class RebsApp extends StatelessWidget {
  const RebsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'REBS HRMS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const SplashPage(),
    );
  }
}
