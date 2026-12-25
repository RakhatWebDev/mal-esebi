import '../common/numbers.dart';

/// An amount of hay without its unit. What a calf eats in a day is 0,003 t,
/// and [formatTonnes] alone would round it to nothing.
String formatHay(double tonnes) =>
    tonnes < 0.01 ? formatNumber(tonnes, decimals: 4) : formatTonnes(tonnes);
