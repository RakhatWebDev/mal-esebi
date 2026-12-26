import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../common/empty_herd.dart';
import '../common/farm_data.dart';
import '../shell/app_page.dart';
import 'weigh_form.dart';
import 'weighed_today.dart';

class WeighScreen extends ConsumerWidget {
  const WeighScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(herdCountsProvider)?.total;
    return AppPage(
      title: AppLocalizations.of(context).weighTitle,
      slivers: [
        if (total == 0)
          const SliverToBoxAdapter(child: EmptyHerd())
        else if (total != null) ...const [
          SliverToBoxAdapter(child: WeighForm()),
          WeighedToday(),
        ],
      ],
    );
  }
}
