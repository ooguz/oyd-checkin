import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../pretix/models.dart';
import 'setup_flow.dart';

class EventListStep extends StatefulWidget {
  const EventListStep({super.key, required this.services, required this.onNext});
  final SetupServices services;
  final VoidCallback onNext;

  @override
  State<EventListStep> createState() => _EventListStepState();
}

class _EventListStepState extends State<EventListStep> {
  List<PretixEvent>? _events;
  PretixEvent? _event;
  List<CheckinList>? _lists;
  final _chosen = <int>{};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load(() async => _events = await widget.services.events());
  }

  Future<void> _load(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
    } on PretixNetworkException {
      if (mounted) _error = AppLocalizations.of(context).errorNetwork;
    } on Exception catch (e) {
      if (mounted) _error = AppLocalizations.of(context).errorGeneric(e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  void _pick(PretixEvent e) {
    setState(() {
      _event = e;
      _lists = null;
      _chosen.clear();
    });
    _load(() async => _lists = await widget.services.checkinLists(e.slug));
  }

  Future<void> _continue() async {
    final ids = [for (final l in _lists!) if (_chosen.contains(l.id)) l.id];
    await widget.services.saveEvent(_event!, ids);
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final events = _events;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: ListView(children: [
          if (_error != null)
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          Text(l.setupChooseEvent, style: Theme.of(context).textTheme.titleMedium),
          if (events != null && events.isEmpty) Text(l.setupNoEvents),
          RadioGroup<String>(
            groupValue: _event?.slug,
            onChanged: (slug) => _pick(events!.firstWhere((e) => e.slug == slug)),
            child: Column(children: [
              for (final e in events ?? const <PretixEvent>[])
                RadioListTile<String>(value: e.slug, title: Text(e.name), subtitle: Text(e.slug)),
            ]),
          ),
          if (_lists != null) ...[
            const Divider(),
            Text(l.setupChooseLists, style: Theme.of(context).textTheme.titleMedium),
            for (final c in _lists!)
              CheckboxListTile(
                value: _chosen.contains(c.id),
                title: Text(c.name),
                subtitle: Text('#${c.id}'),
                onChanged: (v) => setState(() => v == true ? _chosen.add(c.id) : _chosen.remove(c.id)),
              ),
          ],
          if (_busy) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
        ]),
      ),
      FilledButton(
        onPressed: _busy || _event == null || _chosen.isEmpty ? null : _continue,
        child: Text(l.actionContinue),
      ),
    ]);
  }
}
