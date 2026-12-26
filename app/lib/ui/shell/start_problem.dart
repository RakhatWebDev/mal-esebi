import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';

/// Shown instead of the app when its data cannot be opened.
class StartProblem extends StatelessWidget {
  /// The browser has nowhere to keep data, so there is nothing to try again.
  const StartProblem.noStorage({super.key})
    : _texts = _noStorage,
      error = null,
      onRetry = null;

  /// A newer version of the app has saved the data.
  const StartProblem.oldApp({super.key})
    : _texts = _oldApp,
      error = null,
      onRetry = null;

  /// The data has not opened yet and still may.
  const StartProblem.slow({super.key, this.onRetry})
    : _texts = _slow,
      error = null;

  const StartProblem.failed({
    super.key,
    required Object this.error,
    required VoidCallback this.onRetry,
  }) : _texts = _failed;

  /// The title and the hint.
  final (String, String) Function(AppLocalizations) _texts;

  /// Shown too, so that a screenshot is enough to find the reason.
  final Object? error;
  final VoidCallback? onRetry;

  static (String, String) _noStorage(AppLocalizations l10n) =>
      (l10n.noStorageTitle, l10n.noStorageHint);
  static (String, String) _oldApp(AppLocalizations l10n) =>
      (l10n.oldAppTitle, l10n.oldAppHint);
  static (String, String) _slow(AppLocalizations l10n) =>
      (l10n.openSlowTitle, l10n.openSlowHint);
  static (String, String) _failed(AppLocalizations l10n) =>
      (l10n.openFailedTitle, l10n.openFailedHint);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final (title, hint) = _texts(l10n);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Text(
                      title,
                      style: text.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    Text(hint, textAlign: TextAlign.center),
                    if (error case final error?)
                      Text(
                        '$error',
                        style: text.bodySmall,
                        textAlign: TextAlign.center,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (onRetry != null) ...[
                      const SizedBox(height: 4),
                      FilledButton(
                        onPressed: onRetry,
                        child: Text(l10n.openFailedRetry),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
