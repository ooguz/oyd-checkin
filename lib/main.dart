import 'package:flutter/material.dart';

import 'app/app_services.dart';
import 'l10n/app_localizations.dart';
import 'label/label_renderer.dart';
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
          ? HomeShell(services: widget.services)
          : SetupFlow(
              services: widget.services,
              onDone: () => setState(() => _setupDone = true),
            ),
    );
  }
}

/// Scan screen plus navigation to the other screens.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.services});
  final AppServices services;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  AppServices get s => widget.services;

  Future<void> _push(Widget Function(BuildContext) page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: page));
    if (mounted) setState(() {}); // event name / Pretix may have changed
  }

  Future<void> _setupStep(SetupStep step) =>
      _push((c) => SetupFlow(services: s, startAt: step, single: true, onDone: () => Navigator.pop(c)));

  Future<void> _reinstall() async {
    await s.forgetDevice();
    await _setupStep(SetupStep.pretix);
    if (s.hasPretix) await _setupStep(SetupStep.event);
  }

  @override
  Widget build(BuildContext context) => ScanScreen(
        controller: s.checkin,
        printer: s.printer,
        eventName: s.settings.eventName,
        previewer: (text) async => labelPreviewImage((await renderLabel(text, s.settings.labelSpec)).bitmap),
        onSearch: () {},
        onManual: () {},
        onSettings: () {},
        onChangePrinter: () => _setupStep(SetupStep.printer),
        onReinstall: _reinstall,
      );
}
