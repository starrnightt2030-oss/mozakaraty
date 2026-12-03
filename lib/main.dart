import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/theme.dart';
import 'state/app_state.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/lock_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  await initializeDateFormatting('ar');
  final state = AppState();
  await state.init();
  runApp(ChangeNotifierProvider.value(value: state, child: const MozakaratyApp()));
}

class MozakaratyApp extends StatefulWidget {
  const MozakaratyApp({super.key});
  @override
  State<MozakaratyApp> createState() => _MozakaratyAppState();
}

class _MozakaratyAppState extends State<MozakaratyApp> with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final st = context.read<AppState>();
    if (s == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
      st.setBalancesVisible(false);
    } else if (s == AppLifecycleState.resumed) {
      // قفل تلقائي لو التطبيق فضل في الخلفية أكتر من دقيقة
      if (_pausedAt != null && DateTime.now().difference(_pausedAt!).inSeconds > 60) st.lock();
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return MaterialApp(
      title: 'مذكراتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.build(Brightness.light),
      darkTheme: AppTheme.build(Brightness.dark),
      themeMode: st.themeMode,
      home: !st.hasPin
          ? const SetupScreen()
          : st.locked
              ? const LockScreen()
              : const HomeShell(),
    );
  }
}
