import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Time-ordered UUIDv7 for rides and points (ADR-004).
String newId() => _uuid.v7();
