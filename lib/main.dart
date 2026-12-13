import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'qibla/qibla_config.dart';
import 'qibla/qibla_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Uygulama alt gezinme çubuğunun arkasına da uzanır; çubuk koyu zeminle birleşir.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: QiblaPalette.bg,
    systemNavigationBarIconBrightness: Brightness.light, // tuşlar beyaz
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const KibleApp());
}

class KibleApp extends StatelessWidget {
  const KibleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kıble Pusulası',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: QiblaPalette.bg,
        useMaterial3: true,
      ),
      // Sensörsüz test için: QiblaPage(demoMode: true)
      home: const QiblaPage(),
    );
  }
}
