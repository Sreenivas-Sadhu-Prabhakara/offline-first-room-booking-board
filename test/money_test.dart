import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/money.dart';

void main() {
  group('parseMoney — plain numbers', () {
    test('whole and decimal amounts become minor units', () {
      expect(parseMoney('1800').minor, 180000);
      expect(parseMoney('1800.50').minor, 180050);
      expect(parseMoney('0.99').minor, 99);
      expect(parseMoney('  1200  ').minor, 120000);
    });

    test('a currency symbol or Rs is stripped', () {
      expect(parseMoney('₹1800').minor, 180000);
      expect(parseMoney('₱200.50').minor, 20050);
      expect(parseMoney('Rs 1500').minor, 150000);
      expect(parseMoney('1500/-').minor, 150000);
    });
  });

  group('parseMoney — thousands grouping (trap 25)', () {
    test('international grouping', () {
      expect(parseMoney('100,000').minor, 10000000);
      expect(parseMoney('1,234,567').minor, 123456700);
      expect(parseMoney('1,500').minor, 150000);
    });

    test('Indian grouping', () {
      expect(parseMoney('1,00,000').minor, 10000000);
      expect(parseMoney('12,34,567').minor, 123456700);
      expect(parseMoney('1,500').minor, 150000);
      expect(parseMoney('1,00,000.50').minor, 10000050);
    });

    test('a decimal comma is refused, not read as grouping', () {
      // "80,50" must not become 8050 or 80.50.
      final r = parseMoney('80,50');
      expect(r.ok, isFalse);
      expect(r.error, MoneyParseError.badGrouping);
    });

    test('a misplaced group is refused', () {
      // The exact failures named in trap 25.
      expect(parseMoney('1,5').error, MoneyParseError.badGrouping);
      expect(parseMoney('1,00,00').error, MoneyParseError.badGrouping);
      expect(parseMoney('10,00').error, MoneyParseError.badGrouping);
    });
  });

  group('parseMoney — rejections', () {
    test('empty', () {
      expect(parseMoney('').error, MoneyParseError.empty);
      expect(parseMoney('   ').error, MoneyParseError.empty);
    });

    test('rubbish is not a number', () {
      expect(parseMoney('abc').error, MoneyParseError.notANumber);
      expect(parseMoney('2.0.0').error, MoneyParseError.notANumber);
      expect(parseMoney('12x').error, MoneyParseError.notANumber);
    });

    test('more than two decimals is refused, not rounded', () {
      expect(parseMoney('10.005').error, MoneyParseError.tooManyDecimals);
    });

    test('over the cap is refused', () {
      expect(parseMoney('99999999').error, MoneyParseError.tooLarge);
    });
  });

  group('round-trip (trap 25)', () {
    test('every value the tool writes back into a field parses again', () {
      for (final minor in <int>[0, 99, 150000, 10000050, 123456700]) {
        final written = minorToInputString(minor);
        final reparsed = parseMoney(written);
        expect(reparsed.ok, isTrue, reason: 'could not re-read "$written"');
        expect(reparsed.minor, minor, reason: 'round-trip changed "$written"');
      }
    });
  });

  group('formatMoney', () {
    test('groups and shows the fraction only when non-zero', () {
      expect(formatMoney(180000, Currency.inr), '₹1,800');
      expect(formatMoney(10000000, Currency.inr), '₹1,00,000');
      expect(formatMoney(10000000, Currency.php), '₱100,000');
      expect(formatMoney(20050, Currency.php), '₱200.50');
    });
  });
}
