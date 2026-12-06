import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'wedge_assembler.dart';

/// Listens for keyboard-wedge scanner input while [active] and reports whole
/// codes. While active it consumes the key events it handles.
class WedgeListener extends StatefulWidget {
  const WedgeListener({super.key, required this.active, required this.onCode, required this.child});

  final bool active;
  final ValueChanged<String> onCode;
  final Widget child;

  @override
  State<WedgeListener> createState() => _WedgeListenerState();
}

class _WedgeListenerState extends State<WedgeListener> {
  final _asm = WedgeAssembler();

  static final _terminators = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.tab,
  };

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    if (!widget.active || !mounted) return false;
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return _terminators.contains(e.logicalKey) || (e.character?.isNotEmpty ?? false);
    }
    final now = DateTime.now();
    if (_terminators.contains(e.logicalKey)) {
      final code = _asm.onTerminator(now);
      if (code != null) widget.onCode(code);
      return true;
    }
    final ch = e.character;
    if (ch != null && ch.isNotEmpty && ch.codeUnitAt(0) >= 0x20) {
      _asm.onCharacter(ch, now);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
