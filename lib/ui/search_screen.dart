import 'dart:async';

import 'package:flutter/material.dart';

import '../app/checkin_controller.dart';
import '../l10n/app_localizations.dart';
import '../pretix/models.dart';

/// Find an attendee without a QR code (spec §7.4).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.controller});
  final CheckinController controller;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _debounce = Duration(milliseconds: 400);
  static const _minChars = 3;

  Timer? _timer;
  String _query = '';
  List<Attendee>? _results;
  String? _error;
  bool _busy = false;
  int _gen = 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onChanged(String q) {
    _timer?.cancel();
    setState(() {
      _query = q.trim();
      _error = null;
      if (_query.length < _minChars) _results = null;
    });
    if (_query.length < _minChars) return;
    _timer = Timer(_debounce, _run);
  }

  Future<void> _run() async {
    final l = AppLocalizations.of(context);
    final gen = ++_gen;
    setState(() => _busy = true);
    List<Attendee>? res;
    String? err;
    try {
      res = await widget.controller.search(_query);
    } on PretixSearchForbidden {
      err = l.searchForbidden;
    } on PretixNetworkException {
      err = l.errorNetwork;
    } on PretixAuthException {
      err = l.resultDeviceRevoked;
    } on Exception catch (e) {
      err = l.errorGeneric(e.toString());
    }
    if (!mounted || gen != _gen) return;
    setState(() {
      _busy = false;
      _results = res;
      _error = err;
    });
  }

  void _pick(Attendee a) {
    Navigator.of(context).pop();
    widget.controller.redeemFromSearch(a);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final results = _results;
    return Scaffold(
      appBar: AppBar(title: Text(l.searchTitle)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            autofocus: true,
            onChanged: _onChanged,
            decoration: InputDecoration(
                hintText: l.searchHint, prefixIcon: const Icon(Icons.search)),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          )
        else if (_query.isNotEmpty && _query.length < _minChars)
          Padding(padding: const EdgeInsets.all(12), child: Text(l.searchMinChars))
        else if (results != null && results.isEmpty)
          Padding(padding: const EdgeInsets.all(12), child: Text(l.searchNoResults)),
        Expanded(
          child: ListView(children: [
            for (final a in results ?? const <Attendee>[])
              ListTile(
                title: Text(a.name.isEmpty ? '—' : a.name),
                subtitle: Text([a.item, a.orderCode ?? ''].where((s) => s.isNotEmpty).join(' · ')),
                trailing: Chip(
                  label: Text(a.lastCheckin != null ? l.checkedIn : l.notCheckedIn),
                ),
                onTap: () => _pick(a),
              ),
          ]),
        ),
      ]),
    );
  }
}
