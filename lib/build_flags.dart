/// Compile-time feature flags (`--dart-define=NAME=true`).
library;

/// Zebra QLn320 support (Android only, separate build for now).
/// Build with `--dart-define=OYD_ZEBRA=true`.
const bool zebraEnabled = bool.fromEnvironment('OYD_ZEBRA');
