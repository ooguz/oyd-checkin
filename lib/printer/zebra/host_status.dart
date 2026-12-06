/// Parsed `~HS` (Host Status Return). Field positions follow the ZPL II
/// Programming Guide, `~HS`:
///  line 1: aaa,b(paper out),c(pause),dddd,eee(formats in buffer),f(buffer full),...
///  line 2: mmm,n,o(head up),p,q,r,s,t(label waiting),uuuuuuuu(labels remaining),...
class HostStatus {
  const HostStatus({
    required this.paperOut,
    required this.paused,
    required this.formatsInBuffer,
    required this.bufferFull,
    required this.headOpen,
    required this.labelWaiting,
    required this.labelsRemaining,
  });

  final bool paperOut;
  final bool paused;
  final int formatsInBuffer;
  final bool bufferFull;
  final bool headOpen;
  final bool labelWaiting;
  final int labelsRemaining;

  static HostStatus parse(List<String> lines) {
    if (lines.length < 3) throw FormatException('~HS needs 3 lines, got ${lines.length}');
    final a = lines[0].split(','), b = lines[1].split(',');
    if (a.length < 6 || b.length < 9) throw FormatException('short ~HS reply: $lines');
    int n(String v) => int.tryParse(v.trim()) ?? (throw FormatException('bad ~HS field "$v"'));
    bool f(String v) => n(v) != 0;
    return HostStatus(
      paperOut: f(a[1]),
      paused: f(a[2]),
      formatsInBuffer: n(a[4]),
      bufferFull: f(a[5]),
      headOpen: f(b[2]),
      labelWaiting: f(b[7]),
      labelsRemaining: n(b[8]),
    );
  }

  /// Operator-facing reason printing cannot proceed, or null.
  String? get faultText {
    if (paperOut) return 'Zebra: kağıt bitti';
    if (headOpen) return 'Zebra: kapak/kafa açık';
    if (paused) return 'Zebra: duraklatıldı';
    if (bufferFull) return 'Zebra: arabellek dolu';
    return null;
  }

  @override
  String toString() => 'HostStatus(paperOut: $paperOut, paused: $paused, headOpen: $headOpen, '
      'bufferFull: $bufferFull, formats: $formatsInBuffer, remaining: $labelsRemaining, '
      'labelWaiting: $labelWaiting)';
}
