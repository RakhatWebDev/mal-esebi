import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/farm_data.dart';
import '../common/saving.dart';
import '../common/toast.dart';
import 'inzh_field.dart';
import 'leave_screen.dart';
import 'leave_texts.dart';
import 'tag_field.dart';

/// Says why and when an animal left the herd and who changed its card last.
/// Brings it back when it was marked by mistake.
class LeaveCard extends ConsumerStatefulWidget {
  const LeaveCard(this.animal, {super.key});

  final Animal animal;

  @override
  ConsumerState<LeaveCard> createState() => _LeaveCardState();
}

class _LeaveCardState extends ConsumerState<LeaveCard> with Saving {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final animal = widget.animal;
    final changedBy = ref
        .watch(membersProvider)
        .value
        ?.where((member) => member.userId == animal.updatedBy)
        .firstOrNull;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leftOnText(l10n, animal.leftReason, animal.leftDate)
                    case final left?)
                  Text(left, style: text.titleLarge),
                if (salePriceText(l10n, animal.salePrice) case final price?)
                  Text(price),
                if (changedBy != null)
                  Text(
                    l10n.animalChangedBy(
                      changedBy.displayName ??
                          l10n.memberRole(changedBy.role.code),
                    ),
                    style: text.bodySmall,
                  ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () => save(_return),
            child: Text(l10n.animalReturn, textAlign: TextAlign.center),
          ),
          TextButton(
            onPressed: () => openLeaveScreen(context, animal),
            child: Text(
              '${l10n.animalEdit}: ${l10n.leaveTitle}',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _return() async {
    final animals = ref.read(animalRepositoryProvider);
    final id = widget.animal.id;
    var tag = widget.animal.tag;
    // This card is gone once the animal is back.
    final page = Navigator.of(context).context;
    try {
      await animals.returnToHerd(id);
    } on TagTakenException {
      if (!mounted) return;
      final newTag = await showDialog<String>(
        context: context,
        builder: (_) => _NewTagDialog(
          taken: tag,
          isTemporary: widget.animal.tagTemp,
          onTag: (newTag) => animals.returnToHerd(id, tag: newTag),
        ),
      );
      if (newTag == null) return;
      tag = newTag;
    }
    if (page.mounted) {
      showToast(page, AppLocalizations.of(page).doneReturned(tag));
    }
  }
}

/// Asks for another number: the old one was given to another animal. Closes
/// with the number that was saved.
class _NewTagDialog extends StatefulWidget {
  const _NewTagDialog({
    required this.taken,
    required this.isTemporary,
    required this.onTag,
  });

  final String taken;
  final bool isTemporary;

  /// Throws [TagTakenException].
  final Future<void> Function(String tag) onTag;

  @override
  State<_NewTagDialog> createState() => _NewTagDialogState();
}

class _NewTagDialogState extends State<_NewTagDialog> with Saving {
  final _tag = TextEditingController();
  FieldError? _error;

  @override
  void dispose() {
    _tag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(l10n.animalReturnTag(widget.taken)),
              TagField(
                label: l10n.fieldNewTag,
                controller: _tag,
                // A temporary number has a slash.
                keyboardType: widget.isTemporary
                    ? TextInputType.datetime
                    : TextInputType.number,
                error: _error?.call(l10n),
                onChanged: () => setState(() => _error = null),
              ),
              FilledButton(
                onPressed: () => save(_return),
                child: Text(l10n.animalReturn, textAlign: TextAlign.center),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _return() async {
    final tag = _tag.text.trim();
    try {
      await widget.onTag(tag);
    } on EmptyTagException {
      if (mounted) setState(() => _error = (l10n) => l10n.errorTagEmpty);
      return;
    } on TagTakenException {
      if (mounted) setState(() => _error = (l10n) => l10n.errorTagTaken(tag));
      return;
    }
    if (mounted) Navigator.pop(context, tag);
  }
}
