import 'package:flutter/material.dart';

import 'app/app_services.dart';
import 'l10n/app_localizations.dart';
import 'ui/scan_screen.dart';
import 'ui/setup/setup_flow.dart';

const oydPurple = Color(0xFF4C2447);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.create();
  runApp(OydCheckinApp(services: services));
}

class OydCheckinApp extends StatefulWidget {
  const OydCheckinApp({super.key, required this.services});
  final AppServices services;

  @override
  State<OydCheckinApp> createState() => _OydCheckinAppState();
}

class _OydCheckinAppState extends State<OydCheckinApp> {
  late bool _setupDone = widget.services.settings.printerId != null;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: oydPurple), useMaterial3: true),
      home: _setupDone
          ? ScanScreen(services: widget.services)
          : SetupFlow(
              services: widget.services,
              onDone: () => setState(() => _setupDone = true),
            ),
    );
  }
}
