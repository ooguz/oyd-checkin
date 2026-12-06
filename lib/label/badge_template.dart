import '../pretix/models.dart';

/// Shown when Pretix has no attendee name.
const String guestName = 'Misafir';

class _FormatError implements Exception {}

/// Python `str.format`-style substitution for named fields only.
String _format(String tpl, Map<String, String> ctx) {
  final out = StringBuffer();
  var i = 0;
  while (i < tpl.length) {
    final c = tpl[i];
    if (c == '{') {
      if (i + 1 < tpl.length && tpl[i + 1] == '{') {
        out.write('{');
        i += 2;
        continue;
      }
      final end = tpl.indexOf('}', i + 1);
      if (end < 0) throw _FormatError();
      final key = tpl.substring(i + 1, end);
      final v = ctx[key];
      if (v == null) throw _FormatError();
      out.write(v);
      i = end + 1;
    } else if (c == '}') {
      if (i + 1 < tpl.length && tpl[i + 1] == '}') {
        out.write('}');
        i += 2;
        continue;
      }
      throw _FormatError();
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

/// Badge text from [template] with `{attendee_name}`, `{company}`, `{order}`,
/// `{item}`; a literal `\n` is a line break. Port of desktop badge_text.py.
String buildBadgeText(Attendee a, String template) {
  final name = a.name.trim().isEmpty ? guestName : a.name.trim();
  final ctx = {
    'attendee_name': name,
    'company': a.company.trim(),
    'order': a.orderCode ?? '',
    'item': a.item.trim(),
  };
  var tpl = template.trim();
  if (tpl.isEmpty) tpl = '{attendee_name}';
  tpl = tpl.replaceAll(r'\n', '\n');
  String out;
  try {
    out = _format(tpl, ctx);
  } on _FormatError {
    out = name;
  }
  out = out.trim();
  return out.isEmpty ? name : out;
}
