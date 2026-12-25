import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// A new UUID v7. Ids are made on the phone so records can be created offline.
String newId() => _uuid.v7();
