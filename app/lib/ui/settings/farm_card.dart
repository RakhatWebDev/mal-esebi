import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/confirm_dialog.dart';
import '../common/farm_data.dart';
import '../common/saving.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import '../onboarding/server_request.dart';
import '../onboarding/start_screen.dart';
import '../onboarding/text_line.dart';
import '../shell/router.dart';
import 'removed_card.dart';
import 'section_card.dart';
import 'share_text.dart';

/// The name of the farm and the code for workers.
class FarmCard extends ConsumerWidget {
  const FarmCard(this.farm, {super.key});

  final Farm farm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = farm.joinCode;
    final onPhoneOnly =
        ref.watch(farmMembershipProvider) != null &&
        ref.watch(accountProvider) is AsyncData<String?> &&
        ref.watch(accountProvider).value == null;
    return SectionCard(
      title: AppLocalizations.of(context).settingsFarm,
      children: [
        // A new key when another phone renames the farm, to show the name.
        _Name(farm.name, key: ValueKey(farm.name)),
        if (onPhoneOnly)
          const StartChoices()
        else if (code != null && !ref.watch(isRemovedProvider))
          _Code(code),
      ],
    );
  }
}

class _Name extends ConsumerStatefulWidget {
  const _Name(this.name, {super.key});

  final String name;

  @override
  ConsumerState<_Name> createState() => _NameState();
}

class _NameState extends ConsumerState<_Name> with Saving {
  late final _name = TextEditingController(text: widget.name);
  bool _empty = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = textOrNull(_name);
    setState(() => _empty = name == null);
    if (name == null) return;
    FocusScope.of(context).unfocus();
    final done = AppLocalizations.of(context).doneSaved;
    // This widget is replaced when the name changes.
    final navigator = Navigator.of(context);
    await ref.read(farmRepositoryProvider).rename(name);
    if (navigator.mounted) showToast(navigator.context, done);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TextLine(
          label: l10n.fieldFarmName,
          controller: _name,
          error: _empty ? l10n.errorFarmName : null,
          onSubmitted: () => save(_save),
        ),
        OutlinedButton(onPressed: () => save(_save), child: Text(l10n.save)),
      ],
    );
  }
}

class _Code extends ConsumerStatefulWidget {
  const _Code(this.code);

  final String code;

  @override
  ConsumerState<_Code> createState() => _CodeState();
}

class _CodeState extends ConsumerState<_Code> with ServerRequest {
  Future<void> _share(BuildContext button) async {
    final box = button.findRenderObject()! as RenderBox;
    final label = AppLocalizations.of(context).settingsJoinCode;
    await ref.read(shareTextProvider)(
      '$label: ${widget.code}',
      origin: box.localToGlobal(Offset.zero) & box.size,
    );
  }

  Future<void> _change() async {
    final l10n = AppLocalizations.of(context);
    final sure = await confirm(
      context,
      question: l10n.settingsJoinCodeChangeConfirm,
      action: l10n.settingsJoinCodeChange,
    );
    if (sure && mounted) await ask((farm) => farm.changeCode(), (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final role = ref.watch(myRoleProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.settingsJoinCode, style: text.bodySmall),
              Text(
                widget.code,
                style: text.headlineMedium!.copyWith(
                  letterSpacing: 4,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
        ),
        Builder(
          builder: (button) => FilledButton(
            onPressed: () => _share(button),
            child: Text(
              l10n.settingsJoinCodeShare,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (role == MemberRole.owner)
          TextButton(
            onPressed: busy ? null : _change,
            child: Text(
              l10n.settingsJoinCodeChange,
              textAlign: TextAlign.center,
            ),
          ),
        // For someone who was removed by mistake, or has come back.
        if (role == MemberRole.worker)
          TextButton(
            onPressed: () => context.push(Routes.joinFarm),
            child: Text(l10n.startJoin, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}
