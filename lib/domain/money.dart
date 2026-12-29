/// Money handling for the booking board.
///
/// Every amount in this app is a whole number of **minor units** held in an
/// `int` — paise for Indian rupees, centavos for Philippine pesos. Integers are
/// used instead of `double` so a nightly rate multiplied over a stay, and a
/// list of bookings added up, can never drift by a fraction of a paise.
///
/// Rounding: there is none. A rate is entered to at most two decimal places
/// and a total is `rate x nights`, which is exact in minor units. No figure is
/// ever rounded down to zero behind the user's back.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How a currency groups the digits to the left of the decimal point.
enum DigitGrouping {
  /// Last three digits, then groups of two: `12,34,567`.
  indian,

  /// Groups of three: `1,234,567`.
  western,
}

/// The two currencies this board supports.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian),
  php('PHP', '₱', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  /// ISO 4217 code, e.g. `INR`.
  final String code;

  /// Display symbol, e.g. `₹`.
  final String symbol;

  /// Digit grouping convention used when formatting.
  final DigitGrouping grouping;

  /// Minor units in one major unit. 100 for both supported currencies.
  static const int minorUnitsPerMajor = 100;

  /// Parses a stored currency code, falling back to [Currency.inr].
  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

/// Currency symbols stripped before a typed rate is read.
const List<String> _currencyMarkers = <String>[
  '₹',
  '₱',
  'rs.',
  'rs',
  'inr',
  'php',
];

/// Groups [digits] (a string of `0`-`9` only) according to [grouping].
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// Formats [minor] minor units for display, e.g. `₹1,800` or `₱200.50`.
///
/// The fractional part is shown only when it is non-zero.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = StringBuffer()
    ..write(groupDigits(major.toString(), currency.grouping));
  if (frac != 0) {
    body
      ..write('.')
      ..write(frac.toString().padLeft(2, '0'));
  }
  final symbol = withSymbol ? currency.symbol : '';
  return '${negative ? '-' : ''}$symbol$body';
}

/// Renders [minor] for a text field the user is about to edit: `1800` when the
/// amount is whole, `1800.50` when it is not.
///
/// No symbol and no grouping, so whatever comes back out of the field reads
/// straight back through [parseMoneyDigits]. This is the round-trip rule
/// (trap 25): every value the tool writes into an input parses again.
String minorToInputString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = frac == 0
      ? '$major'
      : '$major.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}$body';
}

/// Renders [minor] as a plain decimal string such as `1800.00`, for the CSV
/// export, which a spreadsheet reads back as a number.
String minorToDecimalString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = (abs % Currency.minorUnitsPerMajor).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$major.$frac';
}

/// The largest rate a single booking line may hold: ₹/₱ 1,00,00,000 a night in
/// minor units. Anything bigger is a slipped finger, not a room rate. The cap
/// also keeps a long digit run from overflowing an `int`.
const int maxRateMinor = 1000000000;

/// Why a typed amount was rejected, so the UI can say exactly what was wrong
/// with what the user typed rather than a bare "invalid".
enum MoneyParseError {
  /// Nothing to parse.
  empty,

  /// Characters that are not part of a number, or a decimal comma such as
  /// `80,50`.
  notANumber,

  /// Commas that are not a well-formed thousands grouping, such as `1,5` or
  /// `1,00,00`.
  badGrouping,

  /// More than two digits after the decimal point.
  tooManyDecimals,

  /// Over [maxRateMinor].
  tooLarge,
}

/// The result of reading a typed amount: either [minor] units, or an [error].
class MoneyParse {
  const MoneyParse.ok(this.minor) : error = null;
  const MoneyParse.fail(this.error) : minor = null;

  final int? minor;
  final MoneyParseError? error;

  bool get ok => error == null;
}

// A plain run of digits, no commas.
final RegExp _plain = RegExp(r'^\d+$');
// Western grouping: 1,234 or 12,345,678 — groups of exactly three after the
// first (one to three) group.
final RegExp _western = RegExp(r'^\d{1,3}(,\d{3})+$');
// Indian grouping: 1,500 or 1,00,000 or 12,34,567 — a final group of three,
// preceded by groups of exactly two.
final RegExp _indian = RegExp(r'^\d{1,2}(,\d{2})*,\d{3}$');

/// Reads an amount written in digits and returns it in minor units, or the
/// reason it could not be read.
///
/// Accepts a plain run of digits (`1800`, `1800.50`), a well-formed thousands
/// grouping in either the Indian (`1,00,000`) or the international (`100,000`)
/// convention, and an optional leading currency symbol or `Rs`. It refuses a
/// decimal comma (`80,50`) and a malformed grouping (`1,5`, `1,00,00`) rather
/// than silently turning it into the wrong number — the trap that turned
/// `1,5` into 15 (trap 25). Over two decimal places is refused rather than
/// rounded.
MoneyParse parseMoney(String raw) {
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return const MoneyParse.fail(MoneyParseError.empty);

  for (final marker in _currencyMarkers) {
    if (s.startsWith(marker)) {
      s = s.substring(marker.length).trim();
      break;
    }
  }
  if (s.endsWith('/-')) s = s.substring(0, s.length - 2);
  if (s.endsWith('/')) s = s.substring(0, s.length - 1);
  s = s.trim();
  if (s.isEmpty) return const MoneyParse.fail(MoneyParseError.empty);

  // Split the optional decimal part off first, so a decimal comma never looks
  // like a thousands separator.
  String intPart;
  String fracPart;
  final dot = s.indexOf('.');
  if (dot >= 0) {
    intPart = s.substring(0, dot);
    fracPart = s.substring(dot + 1);
    if (s.indexOf('.', dot + 1) >= 0) {
      return const MoneyParse.fail(MoneyParseError.notANumber);
    }
    if (!RegExp(r'^\d{1,2}$').hasMatch(fracPart)) {
      if (RegExp(r'^\d+$').hasMatch(fracPart)) {
        return const MoneyParse.fail(MoneyParseError.tooManyDecimals);
      }
      return const MoneyParse.fail(MoneyParseError.notANumber);
    }
  } else {
    intPart = s;
    fracPart = '';
  }

  if (intPart.isEmpty) return const MoneyParse.fail(MoneyParseError.notANumber);

  String digits;
  if (_plain.hasMatch(intPart)) {
    digits = intPart;
  } else if (intPart.contains(',')) {
    if (_western.hasMatch(intPart) || _indian.hasMatch(intPart)) {
      digits = intPart.replaceAll(',', '');
    } else {
      // Only reach here when the non-comma characters are all digits;
      // otherwise it is not a number at all.
      return MoneyParse.fail(
        RegExp(r'^[\d,]+$').hasMatch(intPart)
            ? MoneyParseError.badGrouping
            : MoneyParseError.notANumber,
      );
    }
  } else {
    return const MoneyParse.fail(MoneyParseError.notANumber);
  }

  final major = int.tryParse(digits);
  if (major == null) {
    return const MoneyParse.fail(MoneyParseError.tooLarge);
  }
  if (major > maxRateMinor ~/ Currency.minorUnitsPerMajor) {
    return const MoneyParse.fail(MoneyParseError.tooLarge);
  }
  final frac = fracPart.isEmpty ? 0 : int.parse(fracPart.padRight(2, '0'));
  final minor = major * Currency.minorUnitsPerMajor + frac;
  if (minor > maxRateMinor) {
    return const MoneyParse.fail(MoneyParseError.tooLarge);
  }
  return MoneyParse.ok(minor);
}
