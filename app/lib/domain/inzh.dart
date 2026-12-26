import 'models/models.dart';

/// The number in the state register that the [barcode] of a tag stands for:
/// `39807112345678` is `KZL112345678`. Null when it is not a tag of cattle,
/// sheep or goats from Kazakhstan.
///
/// The code is the country, two digits of the region, one of the species and
/// the serial number of the animal:
/// https://adilet.zan.kz/rus/docs/V1500011127, supplements 1 and 4.
String? inzhFromBarcode(String barcode) {
  final match = _barcode.firstMatch(withoutSpaces(barcode));
  if (match == null) return null;
  final region = _regions[match[1]];
  return region == null ? null : 'KZ$region${match[2]}';
}

/// The parts of [inzh] that tell animals of one region apart. Null when it is
/// not a number of the state register.
///
/// The serial number alone is printed on the tag too.
({Species species, String serial})? inzhParts(String inzh) {
  final match = _inzh.firstMatch(inzh);
  if (match == null) return null;
  return (
    species: match[1] == '1' ? Species.cattle : Species.sheep,
    serial: match[2]!,
  );
}

String withoutSpaces(String text) => text.replaceAll(_spaces, '');

final _spaces = RegExp(r'\s');
final _barcode = RegExp(r'^398([0-9]{2})([12][0-9]{8,9})$');
final _inzh = RegExp(r'^KZ[A-Z]([12])([0-9]{8,9})$');

const _regions = {
  '01': 'C',
  '02': 'B',
  '03': 'D',
  '04': 'E',
  '05': 'F',
  '06': 'H',
  '07': 'L',
  '08': 'P',
  '09': 'M',
  '10': 'N',
  '11': 'R',
  '12': 'S',
  '13': 'T',
  '14': 'X',
  '15': 'A',
  '16': 'Z',
  '17': 'Y',
  '18': 'Q',
  '19': 'J',
  '20': 'U',
};
