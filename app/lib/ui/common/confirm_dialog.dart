import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'theme.dart';

/// Asks before something is deleted or replaced. True only when [action] was
/// pressed. [details] tell what exactly will be lost.
Future<bool> confirm(
  BuildContext context, {
  required String question,
  String? details,
  required String action,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(question, style: Theme.of(context).textTheme.titleLarge),
              if (details != null) Text(details),
              const SizedBox(height: 4),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: Text(action, textAlign: TextAlign.center),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(AppLocalizations.of(context).cancel),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return answer ?? false;
}
