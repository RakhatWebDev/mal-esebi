import '../../data/repositories/animal_repository.dart';
import '../../domain/herd.dart';
import '../../domain/models/models.dart';
import '../../domain/tagging.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';

/// What a row of the list says before the age: that there is no tag yet, and in
/// the filters about tags and calving also until when or in which month.
List<String> herdMarks(
  AppLocalizations l10n,
  HerdEntry animal, {
  required HerdFilter filter,
  required CalendarDate today,
}) => [
  if (filter == HerdFilter.due)
    if (animal.dueDate case final due?) dueMark(l10n, due, today: today),
  if (animal.tagTemp)
    switch (animal.birthDate) {
      final birth? when filter == HerdFilter.noTag => l10n.animalTagDue(
        formatDate(tagDeadline(birth)),
      ),
      _ => l10n.herdNoTag,
    },
];

/// E.g. «март 2027», or «ноябрь 2026, месяц уже прошёл».
String dueMark(
  AppLocalizations l10n,
  CalendarDate due, {
  required CalendarDate today,
}) => [
  formatMonth(due, l10n.localeName),
  if (due < today.firstOfMonth) l10n.duePast,
].join(', ');
