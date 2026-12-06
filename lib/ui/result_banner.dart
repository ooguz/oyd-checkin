import 'package:flutter/material.dart';

import '../app/checkin_state.dart';
import '../l10n/app_localizations.dart';

/// Localized text for a Pretix redeem error reason (desktop gui.py table).
String reasonText(AppLocalizations l, String reason) => switch (reason) {
      'already_redeemed' => l.reasonAlreadyRedeemed,
      'invalid' => l.reasonInvalid,
      'canceled' => l.reasonCanceled,
      'unpaid' => l.reasonUnpaid,
      'revoked' => l.reasonRevoked,
      'blocked' => l.reasonBlocked,
      'ambiguous' => l.reasonAmbiguous,
      'rules' => l.reasonRules,
      'incomplete' => l.reasonIncomplete,
      'product' => l.reasonProduct,
      'unapproved' => l.reasonUnapproved,
      'invalid_time' => l.reasonInvalidTime,
      _ => l.reasonUnknown(reason),
    };

class ResultBanner extends StatelessWidget {
  const ResultBanner({
    super.key,
    required this.result,
    required this.onRetry,
    required this.onReprint,
    required this.onReinstall,
  });

  final CheckinResult result;
  final VoidCallback onRetry;
  final VoidCallback onReprint;
  final VoidCallback onReinstall;

  static const green = Color(0xFF2E7D32);
  static const amber = Color(0xFFF9A825);
  static const orange = Color(0xFFEF6C00);
  static const red = Color(0xFFC62828);

  static Color colorFor(CheckinResult r) => switch (r) {
        Printed(:final requireAttention) => requireAttention ? amber : green,
        NeedsVerification() || AlreadyRedeemed() => amber,
        PrintFailed() || CheckedInNotPrinted() => orange,
        _ => red,
      };

  /// True for results that warrant the stronger "look up" haptic.
  static bool isAlert(CheckinResult r) => colorFor(r) != green;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (String title, String? subtitle, Widget? action) = switch (result) {
      Printed(:final label, :final attendee, :final seq, :final reprint, :final requireAttention) => (
          attendee?.name.isNotEmpty == true ? attendee!.name : label.split('\n').first,
          [
            reprint ? l.resultReprinted(seq) : l.resultPrinted(seq),
            if (requireAttention) l.resultAttention,
          ].join('\n'),
          null,
        ),
      NeedsVerification(:final attendee) => (attendee.name, l.verifyTitle, null),
      AlreadyRedeemed(:final attendee) => (attendee.name, l.alreadyTitle, null),
      CheckedInNotPrinted(:final attendee) => (
          attendee.name,
          l.resultCheckedInNotPrinted,
          TextButton(onPressed: onReprint, child: Text(l.actionReprint)),
        ),
      PrintFailed(:final checkedIn, :final error) => (
          checkedIn ? l.resultPrintFailed : l.resultPrintFailedManual,
          error,
          FilledButton(onPressed: onReprint, child: Text(l.actionReprint)),
        ),
      Rejected(:final reason, :final explanation) => (reasonText(l, reason), explanation, null),
      Incomplete() => (l.resultIncomplete, null, null),
      NetworkError() => (
          l.resultNetwork,
          l.errorNetwork,
          FilledButton(onPressed: onRetry, child: Text(l.actionRetry)),
        ),
      DeviceRevoked() => (
          l.resultDeviceRevoked,
          null,
          FilledButton(onPressed: onReinstall, child: Text(l.actionReinstall)),
        ),
      SetupCodeScanned() => (l.resultSetupCode, null, null),
      PrinterNotReady() => (l.resultPrinterNotReady, null, null),
    };
    final color = colorFor(result);
    final fg = color == amber ? Colors.black : Colors.white;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(color == green ? Icons.check_circle : Icons.error, color: fg, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: fg),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              if (subtitle != null && subtitle.isNotEmpty)
                Text(subtitle, style: TextStyle(color: fg)),
            ]),
          ),
          ?action,
        ]),
      ),
    );
  }
}
