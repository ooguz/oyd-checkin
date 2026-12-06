import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/label/badge_template.dart';
import 'package:oyd_checkin/pretix/models.dart';

Attendee a({String name = 'Ada Lovelace', String company = 'OYD'}) => Attendee(
      positionId: 7,
      orderCode: 'ABC12',
      name: name,
      company: company,
      item: 'Konferans',
      secret: 's3cr3t',
    );

void main() {
  test('template fills all fields', () {
    expect(buildBadgeText(a(), '{attendee_name}\\n{company}'), 'Ada Lovelace\nOYD');
    expect(buildBadgeText(a(), '{order} {item}'), 'ABC12 Konferans');
  });

  test('default template is the name', () {
    expect(buildBadgeText(a(), ''), 'Ada Lovelace');
  });

  test('desktop: name and company with dash', () {
    final t = buildBadgeText(a(name: 'Ada', company: 'ACME'), '{attendee_name} — {company}');
    expect(t, 'Ada — ACME');
  });

  test('unknown placeholder falls back to name', () {
    expect(buildBadgeText(a(), '{foo}'), 'Ada Lovelace');
  });

  test('unbalanced brace falls back to name', () {
    expect(buildBadgeText(a(), '{attendee_name'), 'Ada Lovelace');
  });

  test('empty attendee name falls back to Misafir', () {
    expect(buildBadgeText(a(name: '  '), '{attendee_name}'), 'Misafir');
  });

  test('blank result falls back to name', () {
    expect(buildBadgeText(a(company: ''), '{company}'), 'Ada Lovelace');
  });
}
