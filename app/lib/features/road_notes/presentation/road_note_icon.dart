import 'package:flutter/material.dart';

import '../domain/road_note.dart';

IconData roadNoteIcon(RoadNoteKind k) => switch (k) {
  RoadNoteKind.dogs => Icons.pets_rounded,
  RoadNoteKind.badRoad => Icons.warning_amber_rounded,
  RoadNoteKind.water => Icons.water_drop_outlined,
  RoadNoteKind.puncture => Icons.build_rounded,
};
