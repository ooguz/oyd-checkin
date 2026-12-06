import 'package:flutter/material.dart';

import 'ui/debug_printer_screen.dart';

void main() {
  // Temporary: the BLE spike screen is the entry point until the app shell exists.
  runApp(const MaterialApp(title: 'OYD Check-in', home: DebugPrinterScreen()));
}
