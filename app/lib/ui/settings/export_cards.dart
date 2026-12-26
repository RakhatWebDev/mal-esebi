import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/export/farm_backup.dart';
import '../../data/export/phone_files.dart';
import '../../data/export/spreadsheet.dart';
import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/clock.dart';
import '../common/confirm_dialog.dart';
import '../common/farm_data.dart';
import '../common/numbers.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import 'export_button.dart';
import 'export_last_copy.dart';
import 'export_table.dart';
import 'removed_card.dart';
import 'section_card.dart';

/// Saves a copy of the farm and restores the farm from it.
class BackupCard extends ConsumerWidget {
  const BackupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final account = ref.watch(accountProvider);
    final isRemoved = ref.watch(isRemovedProvider);
    return SectionCard(
      title: l10n.settingsBackupTitle,
      children: [
        Text(l10n.settingsBackupHint, style: small),
        if (account.value != null && !isRemoved)
          Text(l10n.settingsBackupKeyHint, style: small),
        if (ref.watch(lastBackupProvider) case AsyncData(value: final last))
          Text(
            last == null
                ? l10n.settingsBackupNever
                : l10n.settingsBackupLast(_dayText(last, l10n)),
          ),
        ExportButton(
          label: l10n.settingsBackup,
          isMain: true,
          make: () async => (
            name: _fileName(ref, 'json'),
            mimeType: 'application/json',
            bytes: await ref.read(farmBackupProvider).make(),
          ),
          onDone: (outcome, madeAt) {
            ref.read(lastBackupProvider.notifier).save(madeAt);
            showToast(
              context,
              outcome == ShareOutcome.downloaded
                  ? l10n.doneBackupDownloaded
                  : l10n.doneBackup,
            );
          },
        ),
        ...switch ((account, ref.watch(herdProvider))) {
          (AsyncData(value: null), AsyncData(value: final herd)) => [
            _Restore(heads: herd.length),
          ],
          (AsyncData(value: String()), _) when !isRemoved => [
            Text(l10n.settingsRestoreConnected, style: small),
          ],
          // Not known yet, or taken out of the farm, see [RemovedCard].
          _ => const [],
        },
      ],
    );
  }
}

class _Restore extends ConsumerStatefulWidget {
  const _Restore({required this.heads});

  /// How many animals will be replaced.
  final int heads;

  @override
  ConsumerState<_Restore> createState() => _RestoreState();
}

class _RestoreState extends ConsumerState<_Restore> {
  bool _busy = false;

  /// Why the last file was not restored.
  String? _problem;

  Future<void> _press() async {
    final l10n = AppLocalizations.of(context);
    String? problem;
    try {
      // Some browsers never tell that no file was chosen: the button stays on.
      final bytes = await ref.read(phoneFilesProvider).choose();
      if (bytes == null || !mounted || _busy) return;
      setState(() {
        _busy = true;
        _problem = null;
      });
      // Reading a big copy holds the screen, so first show that it has begun.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) await _restore(bytes, l10n);
    } on DamagedBackupException {
      problem = l10n.errorBackupDamaged;
    } on NewerBackupException {
      problem = l10n.errorBackupNewer;
    } on FarmOnServerException {
      problem = l10n.settingsRestoreConnected;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      problem = l10n.errorUnknown;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  Future<void> _restore(Uint8List bytes, AppLocalizations l10n) async {
    final backup = ref.read(farmBackupProvider);
    final file = backup.read(bytes);
    final heads = formatNumber(file.heads);
    final sure = await confirm(
      context,
      question: l10n.settingsRestoreConfirm,
      details: l10n.settingsRestoreDetails(
        _dayText(file.createdAt, l10n),
        heads,
        formatNumber(widget.heads),
      ),
      action: l10n.settingsRestoreAction,
    );
    if (!sure) return;
    await backup.restore(file);
    if (!mounted) return;
    showToast(context, l10n.doneRestored(heads));
    await ref.read(lastBackupProvider.notifier).save(file.createdAt);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        OutlinedButton(
          onPressed: _busy ? null : _press,
          child: Text(
            _busy ? l10n.exportWait : l10n.settingsRestore,
            textAlign: TextAlign.center,
          ),
        ),
        if (_problem case final problem?)
          Semantics(
            liveRegion: true,
            child: Text(
              problem,
              style: text.bodyMedium!.copyWith(color: AppColors.danger),
            ),
          ),
      ],
    );
  }
}

final _leftProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchLeft(),
);

/// Sends the herd as a table.
class HerdTableCard extends ConsumerWidget {
  const HerdTableCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final herd = ref.watch(herdProvider).value;
    final left = ref.watch(_leftProvider).value;
    final settings = ref.watch(farmProvider).value?.settings;

    Widget button(
      String label, {
      required String extension,
      required String mimeType,
      required Uint8List Function(List<List<Object?>> rows) write,
    }) => ExportButton(
      label: label,
      onDone: (outcome, _) {
        if (outcome == ShareOutcome.downloaded) {
          showToast(context, l10n.doneDownloaded);
        }
      },
      make: herd == null || left == null || settings == null
          ? null
          : () async => (
              name: _fileName(ref, extension),
              mimeType: mimeType,
              bytes: write(
                herdTable(
                  l10n,
                  herd: herd,
                  left: left,
                  today: ref.read(todayProvider),
                  settings: settings,
                ),
              ),
            ),
    );

    return SectionCard(
      title: l10n.settingsExportTitle,
      children: [
        button(
          l10n.settingsExport,
          extension: 'xlsx',
          mimeType:
              'application/vnd.openxmlformats-officedocument'
              '.spreadsheetml.sheet',
          write: (rows) => xlsxFile(rows, sheet: l10n.settingsExportTitle),
        ),
        button(
          l10n.settingsExportCsv,
          extension: 'csv',
          mimeType: 'text/csv',
          write: csvFile,
        ),
        Text(
          l10n.settingsExportCsvHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

String _fileName(WidgetRef ref, String extension) =>
    'mal-esebi-${ref.read(todayProvider).toJson()}.$extension';

/// E.g. «25 декабря 2026».
String _dayText(DateTime instant, AppLocalizations l10n) {
  final day = CalendarDate.onFarm(instant);
  return DateFormat(
    'd MMMM y',
    l10n.localeName,
  ).format(DateTime(day.year, day.month, day.day));
}
