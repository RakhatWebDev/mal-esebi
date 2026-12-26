import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/farm_data.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import '../shell/router.dart';
import 'first_start.dart';
import 'server_request.dart';
import 'start_page.dart';
import 'text_line.dart';

class CreateFarmScreen extends ConsumerStatefulWidget {
  const CreateFarmScreen({super.key});

  @override
  ConsumerState<CreateFarmScreen> createState() => _CreateFarmScreenState();
}

class _CreateFarmScreenState extends ConsumerState<CreateFarmScreen>
    with ServerRequest {
  late final _farm = TextEditingController(
    text: ref.read(farmProvider).value?.name,
  );
  final _person = TextEditingController();
  bool _noName = false;

  /// The server has this farm already, and not from this phone.
  bool _isTaken = false;

  @override
  void dispose() {
    _farm.dispose();
    _person.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = textOrNull(_farm);
    setState(() => _noName = name == null);
    if (name == null) return;
    await ask(
      (farm) => farm.create(name: name, displayName: textOrNull(_person)),
      (farm) {
        if (farm == null) {
          setState(() => _isTaken = true);
          return;
        }
        ref.read(firstStartOpenProvider.notifier).done();
        final code = farm.joinCode!;
        showToast(context, AppLocalizations.of(context).doneFarmCreated(code));
        // The code stays there, with a button that sends it.
        leaveStart(context, Routes.settings);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StartPage(
      title: l10n.startCreate,
      backLabel: l10n.back,
      children: [
        TextLine(
          label: l10n.fieldFarmName,
          controller: _farm,
          error: _noName ? l10n.errorFarmName : null,
          onChanged: (_) => setState(() => _noName = false),
        ),
        TextLine(
          label: l10n.fieldMemberName,
          controller: _person,
          onSubmitted: _create,
        ),
        if (_isTaken) ...[
          Text(
            l10n.errorFarmTaken,
            style: Theme.of(context).textTheme.bodyMedium!
                .copyWith(color: AppColors.danger),
          ),
          FilledButton(
            onPressed: () => context.push(Routes.restoreFarm),
            child: Text(l10n.startRestore, textAlign: TextAlign.center),
          ),
        ] else
          FilledButton(
            onPressed: busy ? null : _create,
            child: Text(l10n.startCreate, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}
