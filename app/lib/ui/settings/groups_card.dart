import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/saving.dart';
import '../common/toast.dart';
import 'section_card.dart';

/// Ages at which an animal moves to the next group.
class GroupsCard extends ConsumerStatefulWidget {
  const GroupsCard(this.settings, {super.key});

  final FarmSettings settings;

  @override
  ConsumerState<GroupsCard> createState() => _GroupsCardState();
}

class _GroupsCardState extends ConsumerState<GroupsCard> with Saving {
  static const _maxMonths = 120;

  late final _calf = _field(widget.settings.calfUntilMonths);
  late final _steer = _field(widget.settings.steerUntilMonths);
  late final _heifer = _field(widget.settings.heiferUntilMonths);
  bool _checked = false;

  TextEditingController _field(int months) =>
      TextEditingController(text: '$months');

  @override
  void dispose() {
    for (final field in [_calf, _steer, _heifer]) {
      field.dispose();
    }
    super.dispose();
  }

  /// Null when the field is wrong.
  int? _months(TextEditingController field) {
    final months = parseNumber(field.text)?.toInt();
    return months != null && months >= 1 && months <= _maxMonths
        ? months
        : null;
  }

  Future<void> _save() async {
    final calf = _months(_calf);
    final steer = _months(_steer);
    final heifer = _months(_heifer);
    setState(() => _checked = true);
    if (calf == null || steer == null || heifer == null) return;
    FocusScope.of(context).unfocus();
    final done = AppLocalizations.of(context).doneSaved;
    // This widget is replaced when the ages change.
    final navigator = Navigator.of(context);
    await ref
        .read(farmRepositoryProvider)
        .saveSettings(
          widget.settings.copyWith(
            calfUntilMonths: calf,
            steerUntilMonths: steer,
            heiferUntilMonths: heifer,
          ),
        );
    if (navigator.mounted) showToast(navigator.context, done);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SectionCard(
      title: l10n.settingsGroups,
      children: [
        for (final (label, field) in [
          (l10n.settingsCalfUntil, _calf),
          (l10n.settingsSteerUntil, _steer),
          (l10n.settingsHeiferUntil, _heifer),
        ])
          NumberField(
            label: label,
            controller: field,
            decimals: 0,
            error: _checked && _months(field) == null ? l10n.errorMonths : null,
            onChanged: (_) => setState(() {}),
          ),
        OutlinedButton(onPressed: () => save(_save), child: Text(l10n.save)),
      ],
    );
  }
}
