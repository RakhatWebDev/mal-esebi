import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import 'photos_mobile.dart';

/// Photos of animals are taken only on an iPhone Pro.
final takesPhotosProvider = FutureProvider<bool>(
  (ref) => ref.watch(lidarWeighServiceProvider).isSupported(),
);

class PhotosCard extends ConsumerWidget {
  const PhotosCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    child: MergeSemantics(
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(AppLocalizations.of(context).settingsPhotosMobile),
          ),
          Switch(
            value: ref.watch(photosMobileProvider).value ?? false,
            onChanged: ref.read(photosMobileProvider.notifier).choose,
          ),
        ],
      ),
    ),
  );
}
