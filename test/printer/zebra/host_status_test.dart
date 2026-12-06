import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/zebra/host_status.dart';

// Field layout: ZPL II Programming Guide, ~HS "Host Status Return".
const idle = ['030,0,0,0245,000,0,0,0,000,0,0,0', '000,0,0,0,0,2,4,0,00000000,1,000', '1234,0'];

void main() {
  test('idle printer has no fault', () {
    final s = HostStatus.parse(idle);
    expect(s.faultText, isNull);
    expect(s.formatsInBuffer, 0);
    expect(s.labelsRemaining, 0);
    expect(s.labelWaiting, isFalse);
  });

  test('paper out', () {
    final s = HostStatus.parse(['030,1,0,0245,000,0,0,0,000,0,0,0', idle[1], idle[2]]);
    expect(s.paperOut, isTrue);
    expect(s.faultText, 'Zebra: kağıt bitti');
  });

  test('head open', () {
    final s = HostStatus.parse([idle[0], '000,0,1,0,0,2,4,0,00000000,1,000', idle[2]]);
    expect(s.headOpen, isTrue);
    expect(s.faultText, 'Zebra: kapak/kafa açık');
  });

  test('paused, buffer full, busy and label waiting fields', () {
    final s = HostStatus.parse(['030,0,1,0245,002,1,0,0,000,0,0,0', '000,0,0,0,0,2,4,1,00000003,1,000', idle[2]]);
    expect(s.paused, isTrue);
    expect(s.bufferFull, isTrue);
    expect(s.formatsInBuffer, 2);
    expect(s.labelWaiting, isTrue);
    expect(s.labelsRemaining, 3);
    expect(s.faultText, 'Zebra: duraklatıldı');
  });

  test('malformed reply throws FormatException', () {
    expect(() => HostStatus.parse(idle.sublist(0, 2)), throwsFormatException);
    expect(() => HostStatus.parse(['030,0', idle[1], idle[2]]), throwsFormatException);
  });
}
