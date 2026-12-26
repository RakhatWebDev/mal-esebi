import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/above_keyboard.dart';
import '../common/clock.dart';
import '../common/saving.dart';
import '../common/toast.dart';
import '../shell/app_page.dart';
import 'dates.dart';
import 'leave_form.dart';

/// Gives true when it was saved.
Future<bool> openLeaveScreen(BuildContext context, Animal animal) async =>
    await Navigator.push(
      context,
      MaterialPageRoute<bool>(builder: (_) => LeaveScreen(animal)),
    ) ??
    false;

/// Marks that an animal was sold, slaughtered, died or got lost. For one that
/// left before, corrects why and when.
class LeaveScreen extends ConsumerStatefulWidget {
  const LeaveScreen(this.animal, {super.key});

  /// As it was when the form was opened.
  final Animal animal;

  @override
  ConsumerState<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends ConsumerState<LeaveScreen> with Saving {
  late final _form = widget.animal.isInHerd
      ? LeaveForm()
      : LeaveForm.of(widget.animal);

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final animal = widget.animal;
    return Scaffold(
      body: AppPage(
        title: l10n.leaveTitle,
        backLabel: l10n.cancel,
        slivers: [
          SliverToBoxAdapter(
            child: ListenableBuilder(
              listenable: _form,
              builder: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(
                    l10n.animalTitle(animal.tag),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  LeaveReasonFields(
                    form: _form,
                    today: today,
                    first: firstDayAfter(
                      earliestLeaving(
                        birth: animal.birthDate,
                        birthApprox: animal.birthApprox,
                        purchase: animal.purchaseDate,
                      ),
                      today,
                    ),
                  ),
                  if (_form.reason != null) ...[
                    if (_form.asksForKg || _form.asksForPrice)
                      LeaveNumberFields(
                        form: _form,
                        onSubmitted: () => save(_leave),
                      ),
                    AboveKeyboard(
                      fields: [_form.kgFocus, _form.priceFocus],
                      child: FilledButton(
                        onPressed: () => save(_leave),
                        child: Text(
                          animal.isInHerd ? l10n.leaveSubmit : l10n.save,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _leave() async {
    final entered = _form.read(ref.read(todayProvider));
    if (entered == null) return;
    final animal = widget.animal;
    await ref
        .read(animalRepositoryProvider)
        .leave(
          animal.id,
          date: entered.date,
          reason: entered.reason,
          kg: entered.kg,
          salePrice: entered.price,
        );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    showToast(
      context,
      animal.isInHerd ? l10n.doneLeft(animal.tag) : l10n.doneSaved,
    );
    Navigator.pop(context, true);
  }
}
