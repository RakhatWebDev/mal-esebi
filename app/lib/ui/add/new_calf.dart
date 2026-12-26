import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/models.dart';
import '../common/handover.dart';

/// The mother of a newborn, on her way from her card to the form for a new
/// animal.
final newCalfProvider = NotifierProvider<Handover<Animal>, Animal?>(
  Handover.new,
);
