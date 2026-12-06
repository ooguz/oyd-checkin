import 'package:flutter/material.dart';

import 'app/app_services.dart';
import 'build_flags.dart';
import 'l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

import 'label/label_renderer.dart';
import 'printer/printer_ref.dart';
import 'printer/zebra/zebra_driver.dart';
import 'ui/debug_printer_screen.dart';
import 'ui/dialogs.dart';
import 'ui/manual_print_screen.dart';
import 'ui/scan_screen.dart';
import 'ui/search_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/setup/setup_flow.dart';
import 'ui/zebra_debug_screen.dart';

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
  late final SetupStep? _start = setupStart(widget.services.settings,
      hasPretix: widget.services.hasPretix, zebraEnabled: zebraEnabled);
  late bool _setupDone = _start == null;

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
              startAt: _start ?? SetupStep.pretix,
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

  Future<void> _connectPretix() async {
    await _setupStep(SetupStep.pretix);
    if (s.hasPretix) await _setupStep(SetupStep.event);
  }

  Future<void> _reinstall() async {
    await s.forgetDevice();
    await _connectPretix();
  }

  LabelPreviewer get _previewer =>
      (text) async => labelPreviewImage((await renderLabel(text, s.settings.labelSpec)).bitmap);

  void _settings() => _push((c) => SettingsScreen(
        store: s.settingsStore,
        hasPretix: s.hasPretix,
        deviceName: s.creds?.deviceName,
        logExists: () => s.log.file.existsSync(),
        onChangeEvent: () => _setupStep(SetupStep.event),
        onChangePrinter: () => _setupStep(SetupStep.printer),
        onConnectPretix: () async {
          Navigator.pop(c);
          await _connectPretix();
        },
        onDiagnostics: () async {
          // A printer accepts one link: release it while diagnostics runs.
          final ref = s.settings.printerRef(zebraEnabled: zebraEnabled);
          await s.printer.forget();
          if (ref?.kind == PrinterKind.zebra) {
            ZebraDriver? diag;
            await _push((_) => ZebraDebugScreen(
                  store: s.settingsStore,
                  connect: () async =>
                      diag = ZebraDriver(await s.classicBt.connect(ref!.id), checkLanguage: false),
                ));
            // Close the diagnostics link before the manager reconnects: the
            // screen's own dispose-time close is not awaited.
            await diag?.close();
          } else {
            await _push((_) => const DebugPrinterScreen());
          }
          if (ref != null) await s.printer.use(ref);
        },
        onShareLog: () => SharePlus.instance.share(ShareParams(files: [XFile(s.log.file.path)])),
        onClearLog: s.log.clear,
        onRemoveDevice: s.removeDevice,
      ));

  @override
  Widget build(BuildContext context) => ScanScreen(
        controller: s.checkin,
        printer: s.printer,
        eventName: s.settings.eventName,
        scanSource: s.settings.scanSource,
        previewer: _previewer,
        onSearch: () => _push((_) => SearchScreen(controller: s.checkin)),
        onManual: () => _push((_) => ManualPrintScreen(controller: s.checkin, previewer: _previewer)),
        onSettings: _settings,
        onChangePrinter: () => _setupStep(SetupStep.printer),
        onReinstall: _reinstall,
      );
}
