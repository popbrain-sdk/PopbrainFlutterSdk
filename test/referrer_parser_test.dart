import 'package:flutter_test/flutter_test.dart';
import 'package:popbrain_ads_sdk/src/referrer_parser.dart';

void main() {
  test('null referrer is organic', () {
    expect(ReferrerParser.parse(null).isOrganic, isTrue);
  });

  test('empty referrer is organic', () {
    expect(ReferrerParser.parse('').isOrganic, isTrue);
  });

  test('play organic placeholder is organic', () {
    expect(
      ReferrerParser.parse('utm_source=google-play&utm_medium=organic').isOrganic,
      isTrue,
    );
  });

  test('referrer without any attribution signal is organic', () {
    final result = ReferrerParser.parse('utm_source=newsletter&utm_medium=email');
    expect(result.isOrganic, isTrue);
    expect(result.clickId, isNull);
  });

  test('clickId marks the install as paid', () {
    final result =
        ReferrerParser.parse('utm_source=popbrain&clickId=abc123&utm_campaign=summer');
    expect(result.isOrganic, isFalse);
    expect(result.clickId, 'abc123');
    expect(result.campaign, 'summer');
  });

  test('popbrain source alone marks the install as paid', () {
    final result = ReferrerParser.parse('utm_source=Popbrain_Network&utm_campaign=diwali');
    expect(result.isOrganic, isFalse);
    expect(result.campaign, 'diwali');
  });

  test('gclid marks the install as paid', () {
    expect(ReferrerParser.parse('gclid=xyz').isOrganic, isFalse);
  });

  test('empty clickId is not treated as attribution', () {
    final result = ReferrerParser.parse('utm_source=news&clickId=');
    expect(result.isOrganic, isTrue);
    expect(result.clickId, isNull);
  });

  test('alternative clickId keys are recognised', () {
    expect(ReferrerParser.parse('utm_clickId=k1').clickId, 'k1');
    expect(ReferrerParser.parse('click_id=k2').clickId, 'k2');
  });

  test('advertiserId is extracted from the referrer', () {
    expect(ReferrerParser.parse('clickId=c1&advertiserId=adv_99').advertiserId, 'adv_99');
  });

  test('encoded ampersand inside a value does not create a bogus parameter', () {
    // Decoding the whole string before splitting would turn this into two parameters.
    final result = ReferrerParser.parse('clickId=c1&utm_campaign=spring%26summer');
    expect(result.campaign, 'spring&summer');
    expect(result.clickId, 'c1');
    expect(result.params.length, 2);
  });

  test('encoded equals inside a value is preserved', () {
    expect(ReferrerParser.parse('clickId=a%3Db%3Dc').clickId, 'a=b=c');
  });

  test('unencoded equals inside a value is preserved', () {
    expect(ReferrerParser.parse('clickId=a=b=c').clickId, 'a=b=c');
  });

  test('plus is decoded as a space, matching query encoding', () {
    expect(ReferrerParser.parse('clickId=c1&utm_campaign=summer+sale').campaign,
        'summer sale');
  });

  test('malformed segments are skipped', () {
    final result = ReferrerParser.parse('clickId=c1&&novalue&=orphan&utm_campaign=x');
    expect(result.clickId, 'c1');
    expect(result.campaign, 'x');
    expect(result.params.length, 2);
  });

  test('raw referrer is preserved on the result', () {
    const raw = 'utm_source=popbrain&clickId=abc123';
    expect(ReferrerParser.parse(raw).referrer, raw);
  });
}
