import '../../domain/models/models.dart';
import '../../domain/weight.dart';
import '../../l10n/app_localizations.dart';
import '../common/numbers.dart';
import 'dates.dart';

/// E.g. «512,5 кг».
String weightKg(AppLocalizations l10n, Weighing weighing) =>
    l10n.valueKg(formatNumber(weighing.kg, decimals: 1));

/// E.g. «370–450 кг». Null for a weight that is known exactly.
String? weightRange(AppLocalizations l10n, Weighing weighing) =>
    switch (weighing) {
      Weighing(:final kgLow?, :final kgHigh?) => l10n.weightRange(
        formatNumber(kgLow),
        formatNumber(kgHigh),
      ),
      _ => null,
    };

/// E.g. «с весов, 01.12.2026».
String weightOrigin(AppLocalizations l10n, Weighing weighing) =>
    '${l10n.weightSource(weighing.source.code)}, ${formatDate(weighing.date)}';

/// E.g. «+15 кг за 30 дн. · 0,5 кг в день».
String gainText(AppLocalizations l10n, Gain gain) => l10n.weightGain(
  '${gain.kg > 0 ? '+' : ''}${_signed(gain.kg)}',
  formatNumber(gain.days),
  _signed(gain.kgPerDay),
);

String _signed(double value) =>
    '${value < 0 ? '−' : ''}${formatNumber(value.abs(), decimals: 1)}';
