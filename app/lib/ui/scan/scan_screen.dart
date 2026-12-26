import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/find.dart';
import '../../domain/groups.dart';
import '../../domain/inzh.dart';
import '../../l10n/app_localizations.dart';
import '../common/animal_row.dart';
import '../common/animal_texts.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/labeled_field.dart';
import '../common/theme.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'new_number.dart';
import 'scanned_code.dart';
import 'tag_camera.dart';

/// Lets the person find an animal of the herd by its tag. Null when none was
/// chosen.
Future<HerdEntry?> scanForAnimal(BuildContext context) =>
    _open(context, const ScanScreen(findsAnimal: true));

/// Reads the number of a tag that is not in the herd yet, for [fillNumber].
/// Null when none was read.
Future<String?> scanForNumber(BuildContext context) =>
    _open(context, const ScanScreen(findsAnimal: false));

Future<T?> _open<T>(BuildContext context, Widget screen) {
  // The keyboard would cover the scanner and come back after it.
  FocusManager.instance.primaryFocus?.unfocus();
  return Navigator.of(
    context,
    // Over the bottom bar.
    rootNavigator: true,
  ).push<T>(MaterialPageRoute(builder: (_) => screen));
}

/// Closes with an animal of the herd or with a number, see [scanForAnimal] and
/// [scanForNumber].
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key, required this.findsAnimal});

  final bool findsAnimal;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  late final TagCamera _camera = ref.read(tagCameraProvider)();
  late final AppLifecycleListener _lifecycle;
  late final GoRouter _router;
  late final Uri _address;
  var _checker = CodeChecker();

  /// A scanned number is put here too, so there is one place to look at.
  final _text = TextEditingController();
  final _result = GlobalKey();

  /// The number is complete: it was scanned, or the person has said so.
  bool _isWhole = false;

  /// The last code was not from a tag.
  bool _isOther = false;

  @override
  void initState() {
    super.initState();
    _camera.onCodes = _read;
    unawaited(_camera.start());
    _lifecycle = AppLifecycleListener(
      onHide: _camera.stop,
      // The person may come back from the settings of the phone.
      onShow: _camera.start,
    );
    _router = GoRouter.of(context);
    _address = _router.state.uri;
    _router.routerDelegate.addListener(_closeWithPage);
    _router.routeInformationProvider.addListener(_closeWithSamePage);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_closeWithPage);
    _router.routeInformationProvider.removeListener(_closeWithSamePage);
    _lifecycle.dispose();
    _camera.dispose();
    _text.dispose();
    super.dispose();
  }

  bool get _isOpen => mounted && (ModalRoute.isCurrentOf(context) ?? false);

  /// The back button of a browser changes the page under this one. Closes only
  /// the scanner, as in the installed app.
  void _closeWithPage() {
    if (!_isOpen || _router.state.uri == _address) return;
    Navigator.pop(context);
    scheduleMicrotask(() => _router.go('$_address'));
  }

  /// The history of a browser can have one page twice in a row.
  void _closeWithSamePage() {
    final uri = _router.routeInformationProvider.value.uri;
    if (_isOpen && uri == _address) Navigator.pop(context);
  }

  void _read(List<BarCode> codes) {
    if (!_isOpen || _isAnswering) return;
    switch (_checker.add(codes)) {
      case ScannedTag(:final inzh):
        unawaited(HapticFeedback.mediumImpact());
        _text.text = inzh;
        _finish();
      case ScannedOther():
        setState(() => _isOther = true);
      case null:
    }
  }

  /// The person is typing or choosing. The camera sees the next tag meanwhile,
  /// and it must not take the place of the answer.
  bool get _isAnswering =>
      MediaQuery.viewInsetsOf(context).bottom > 0 ||
      (widget.findsAnimal ? _find().isNotEmpty : _number.isNotEmpty);

  String get _number => readInzhFrom(_text.text) ?? _text.text.trim();

  /// Those that the number can mean.
  List<HerdEntry> _find() => _number.isEmpty
      ? const []
      : findByNumber(ref.read(herdProvider).value ?? const [], _number);

  /// Closes the scanner when it is clear which animal or number is meant.
  void _finish() {
    if (_number.isEmpty) return;
    if (!widget.findsAnimal) return Navigator.pop(context, _number);
    final found = _find();
    if (found.length == 1) return Navigator.pop(context, found.single);
    setState(() {
      _isWhole = true;
      _isOther = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final result = _result.currentContext;
      if (result != null) Scrollable.ensureVisible(result, alignment: 1);
    });
  }

  void _addNew() {
    ref.read(newNumberProvider.notifier).send(_number);
    Navigator.pop(context);
    // As the bottom bar does it: a browser remembers only the open section.
    Router.neglect(context, () => _router.go(Routes.add));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final herd = ref.watch(herdProvider).value ?? const [];
    return Scaffold(
      body: AppPage(
        title: l10n.scanTitle,
        backLabel: l10n.cancel,
        slivers: [
          SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (_, place) {
                // The field has to be seen when the phone lies on its side too.
                final screen = MediaQuery.sizeOf(context);
                final width = screen.height < min(480, screen.width)
                    ? (place.maxWidth - _gap) / 2
                    : place.maxWidth;
                return Wrap(
                  spacing: _gap,
                  runSpacing: _gap,
                  children: [
                    SizedBox(width: width, child: _Picture(_camera)),
                    SizedBox(width: width, child: _answers(l10n, herd)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static const _gap = 12.0;

  Widget _answers(AppLocalizations l10n, List<HerdEntry> herd) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: _gap,
    children: [
      _status(l10n),
      // A part of the field: in a browser a tap outside of it closes the
      // keyboard, and everything moves under the finger.
      TextFieldTapRegion(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _gap,
          children: [
            _byHand(l10n),
            if (widget.findsAnimal && _number.isNotEmpty) ..._found(l10n, herd),
          ],
        ),
      ),
    ],
  );

  Widget _status(AppLocalizations l10n) => ValueListenableBuilder(
    valueListenable: _camera.state,
    builder: (_, state, _) => Semantics(
      liveRegion: true,
      child: Text(switch (state) {
        CameraState.noAccess => l10n.cameraNoAccess,
        CameraState.broken => l10n.scanNoCamera,
        _ when _isOther => l10n.scanNotTag,
        _ => l10n.scanHint,
      }, textAlign: TextAlign.center),
    ),
  );

  Widget _byHand(AppLocalizations l10n) => LabeledField(
    label: l10n.scanByHand,
    // The number keyboard of an iPhone has no key for it.
    trailing: IconButton.filled(
      tooltip: MaterialLocalizations.of(context).okButtonLabel,
      onPressed: _finish,
      style: LabeledField.buttonStyle,
      icon: const Icon(Icons.check),
    ),
    child: TextField(
      controller: _text,
      // Tags are numbers; letters can still be pasted.
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autocorrect: false,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      // What is found stands under the field and has to be above the keyboard.
      scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 180),
      onChanged: (_) => setState(() {
        _isWhole = _isOther = false;
        // Now the same tag can be scanned again.
        _checker = CodeChecker();
      }),
      onSubmitted: (_) => _finish(),
    ),
  );

  List<Widget> _found(AppLocalizations l10n, List<HerdEntry> herd) {
    final found = findByNumber(herd, _number);
    if (found.isEmpty && !_isWhole && _canGoOn(herd)) return const [];
    return [
      if (found.length != 1)
        Semantics(
          key: _result,
          liveRegion: true,
          child: Text(
            found.isEmpty ? l10n.scanNotFound : l10n.scanSeveral,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      if (found.isEmpty)
        OutlinedButton(onPressed: _addNew, child: Text(l10n.emptyAddOne)),
      for (final animal in found)
        _Animal(animal, onTap: () => Navigator.pop(context, animal)),
    ];
  }

  /// Whether the text can be the beginning of a number that is in the herd.
  bool _canGoOn(List<HerdEntry> herd) {
    final start = withoutSpaces(_text.text).toUpperCase();
    if (start.length < 4) return true;
    // The digits under a bar code.
    if (start.startsWith('398') && start.length < 14) return true;
    return herd.any(
      (animal) => [
        animal.tag,
        ...animal.oldTags,
        if (animal.inzh case final inzh?) ...[inzh, ?inzhParts(inzh)?.serial],
      ].any((number) => number.toUpperCase().startsWith(start)),
    );
  }
}

/// What the camera sees, with its light.
class _Picture extends StatelessWidget {
  const _Picture(this.camera);

  final TagCamera camera;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: ColoredBox(
      color: AppColors.text,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(child: camera.buildView()),
            Align(
              alignment: const Alignment(0, -0.4),
              child: ValueListenableBuilder(
                valueListenable: camera.state,
                builder: (_, state, _) => switch (state) {
                  CameraState.starting => const SizedBox.shrink(),
                  CameraState.on => const _Aim(),
                  _ => const Icon(
                    Icons.no_photography_outlined,
                    size: 64,
                    color: AppColors.lineStrong,
                  ),
                },
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _Light(camera),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shows how large the bar code should be. It is read around the frame too.
class _Aim extends StatelessWidget {
  const _Aim();

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: 0.8,
    heightFactor: 0.45,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white, width: 3),
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );
}

class _Light extends StatelessWidget {
  const _Light(this.camera);

  final TagCamera camera;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: camera.light,
    builder: (context, light, _) {
      final isOn = light ?? false;
      return MergeSemantics(
        child: Semantics(
          toggled: isOn,
          child: FilledButton.icon(
            onPressed: light == null ? null : () => camera.setLight(!isOn),
            style: FilledButton.styleFrom(
              backgroundColor: isOn ? Colors.white : AppColors.text,
              foregroundColor: isOn ? AppColors.text : Colors.white,
              disabledBackgroundColor: AppColors.text,
              disabledForegroundColor: AppColors.lineStrong,
            ),
            icon: Icon(
              isOn ? Icons.flashlight_on : Icons.flashlight_off_outlined,
            ),
            label: Text(AppLocalizations.of(context).scanLight),
          ),
        ),
      );
    },
  );
}

class _Animal extends ConsumerWidget {
  const _Animal(this.animal, {required this.onTap});

  final HerdEntry animal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(farmProvider).requireValue.settings;
    return AnimalRow(
      id: animal.id,
      species: animal.species,
      tag: animal.tag,
      group: l10n.groupSingle(groupOf(animal, today, settings).code),
      details: animalDetails(l10n, animal, today: today),
      isExample: animal.isExample,
      onTap: onTap,
    );
  }
}
