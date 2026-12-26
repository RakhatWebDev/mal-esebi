import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/theme.dart';
import 'weight_texts.dart';

/// How the weight changed. Points stand as far apart as their dates. The first
/// and the last one are described under the chart, any other when touched.
class WeightChart extends StatelessWidget {
  /// [history] is newest first and has at least two different dates.
  WeightChart(List<Weighing> history, {super.key})
    : _points = history.reversed.toList();

  final List<Weighing> _points;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final first = _points.first.date;
    final weights = [for (final w in _points) w.kg];
    final (low, high) = (weights.reduce(min), weights.reduce(max));
    // Room for the points, also when the weight did not change.
    final room = max((high - low) * 0.15, 1.0);

    // The list under the chart has the same data for a screen reader.
    return ExcludeSemantics(
      child: Column(
        spacing: 4,
        children: [
          SizedBox(
            height: 140,
            child: LineChart(
              LineChartData(
                minY: low - room,
                maxY: high + room,
                titlesData: const FlTitlesData(show: false),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(
                  border: const Border(
                    bottom: BorderSide(color: AppColors.lineStrong),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchSpotThreshold: 48,
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => AppColors.text,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          _describe(l10n, _points[spot.spotIndex]),
                          text.labelLarge!.copyWith(
                            color: AppColors.background,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    color: AppColors.accent,
                    barWidth: 2,
                    dotData: FlDotData(
                      getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                        radius: 4,
                        color: AppColors.accent,
                        strokeWidth: 2,
                        strokeColor: AppColors.card,
                      ),
                    ),
                    spots: [
                      for (final w in _points)
                        FlSpot(w.date.daysSince(first).toDouble(), w.kg),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              for (final (weighing, align) in [
                (_points.first, TextAlign.start),
                (_points.last, TextAlign.end),
              ])
                Expanded(
                  child: Text(
                    _describe(l10n, weighing),
                    style: text.bodySmall,
                    textAlign: align,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// The same lines as in the list of weighings.
  static String _describe(AppLocalizations l10n, Weighing weighing) => [
    weightKg(l10n, weighing),
    ?weightRange(l10n, weighing),
    weightOrigin(l10n, weighing),
  ].join('\n');
}
