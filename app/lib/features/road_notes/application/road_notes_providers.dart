import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';
import '../../../core/utils/ids.dart';
import '../../profile/application/profile_providers.dart';
import '../../rides/application/network_status.dart';
import '../../routes/application/route_follow.dart';
import '../../safety/application/ride_warner.dart';
import '../../safety/data/ride_alerts.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/road_note_store.dart';
import '../data/supabase_road_notes_api.dart';
import '../domain/note_spotter.dart';
import '../domain/road_note.dart';

final _log = Logger('road_notes');

/// Null without a backend.
final roadNotesApiProvider = Provider<RoadNotesApi?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null
      ? null
      : SupabaseRoadNotesApi(client, ref.watch(clockProvider));
});

final roadNoteStoreProvider = Provider<RoadNoteStore>(
  (ref) => RoadNoteStore(ref.watch(appDatabaseProvider)),
);

/// Every note on this phone that still counts.
final roadNotesProvider = StreamProvider<List<RoadNote>>((ref) {
  final user = ref.watch(currentUserIdProvider);
  if (user == null) return Stream.value(const []);
  final now = ref.watch(clockProvider);
  return ref
      .watch(roadNoteStoreProvider)
      .watch(user)
      .map(
        (l) => [
          for (final n in l)
            if (n.expiresAt.isAfter(now())) n,
        ],
      );
});

/// Where a note would go, or why it can't go here.
sealed class NotePlace {
  const NotePlace();
}

class NoteHere extends NotePlace {
  const NoteHere(this.at);
  final GeoPoint at;
}

class NoNoteHere extends NotePlace {
  const NoNoteHere(this.why);
  final String why;
}

final roadNotesControllerProvider = Provider<RoadNotesController>(
  RoadNotesController.new,
);

/// Writes notes and keeps this phone's copy up to date (ADR-037). Everything
/// is stored here first; the server hears about it when there is internet.
class RoadNotesController {
  RoadNotesController(this._ref);
  final Ref _ref;

  /// Far enough for a few hours without internet.
  static const aroundM = 20000;
  static const _linePoints = 1500;
  static const _noSignal =
      'No GPS right now, so the place isn\'t known. Try again in a moment.';

  Future<void>? _pushing;
  bool _again = false;

  String? get _user => _ref.read(currentUserIdProvider);
  RoadNoteStore get _store => _ref.read(roadNoteStoreProvider);
  DateTime _now() => _ref.read(clockProvider)();

  /// The place at this moment. Asked when the rider taps, not after they have
  /// chosen what it is: by then they're further on.
  NotePlace here() {
    final ride = _ref.read(rideRecorderProvider);
    final at = ride.lastFix;
    if (_user == null) return const NoNoteHere('Sign in to leave notes.');
    if (!ride.active || at == null || !ride.hasSignal(_now())) {
      return const NoNoteHere(_noSignal);
    }
    final zone = _ref.read(myProfileProvider).value?.privacyZoneM ?? 300;
    final start = ride.track.firstOrNull;
    if (start != null &&
        haversineM(start.lat, start.lng, at.lat, at.lng) < zone) {
      return NoNoteHere(
        'You are within $zone m of where you started. Notes aren\'t kept here, so they can\'t point to your home.',
      );
    }
    return NoteHere(at);
  }

  Future<RoadNote> add(RoadNoteKind kind, GeoPoint at) async {
    final now = _now();
    final note = RoadNote(
      id: newId(),
      kind: kind,
      at: at,
      notedAt: now,
      expiresAt: now.add(kind.life),
      mine: true,
      change: RoadNoteChange.add,
    );
    _ref.read(roadNoteWatchProvider.notifier).noted(note.id);
    await _store.add(_user!, note);
    unawaited(push());
    return note;
  }

  Future<void> undo(RoadNote note) => _answer(note.id, RoadNoteChange.remove);

  Future<void> answer(RoadNote note, {required bool still}) => _answer(
    note.id,
    still
        ? RoadNoteChange.still
        : note.mine
        ? RoadNoteChange.remove
        : RoadNoteChange.gone,
  );

  Future<void> _answer(String id, RoadNoteChange change) async {
    final user = _user;
    if (user == null) return;
    await _store.answer(user, id, change);
    unawaited(push());
  }

  /// Sends what the server doesn't know yet. Never throws: what couldn't go
  /// goes the next time.
  Future<void> push() {
    _again = true;
    return _pushing ??= _push().whenComplete(() => _pushing = null);
  }

  Future<void> _push() async {
    while (_again) {
      _again = false;
      final api = _ref.read(roadNotesApiProvider);
      final user = _user;
      if (api == null ||
          user == null ||
          _ref.read(networkStatusProvider).value?.online == false) {
        return;
      }
      try {
        final changed = await _store.changed(user);
        final added = [
          for (final n in changed)
            if (n.change == RoadNoteChange.add) n,
        ];
        for (var i = 0; i < added.length; i += 50) {
          final some = added.sublist(i, math.min(i + 50, added.length));
          final res = await api.add(some);
          for (final n in some) {
            if (!res.handled.contains(n.id)) continue;
            // Somebody noted it before: theirs stays, and counts as confirmed.
            if (res.known.contains(n.id)) {
              await _store.delete(user, n.id);
            } else {
              await _store.settled(user, n.id, RoadNoteChange.add);
            }
          }
          for (final n in some.where((n) => res.known.contains(n.id))) {
            await around(n.at);
          }
        }
        for (final n in changed) {
          if (n.change case final c? when c != RoadNoteChange.add) {
            await api.answer(n.id, still: c == RoadNoteChange.still);
            await _store.settled(user, n.id, c);
          }
        }
      } catch (e) {
        _log.info('notes not sent yet: $e');
        return;
      }
    }
  }

  /// Gets the notes around a place. The server is told the place to about a
  /// kilometre, no closer.
  Future<bool> around(GeoPoint p) {
    final centre = GeoPoint(
      (p.lat * 100).round() / 100,
      (p.lng * 100).round() / 100,
    );
    return _fetch(
      [centre],
      aroundM,
      (q) => haversineM(centre.lat, centre.lng, q.lat, q.lng) < aroundM - 50,
    );
  }

  /// Gets the notes along a route, for riding it without internet.
  Future<bool> along(List<GeoPoint> route) {
    if (route.length < 2) return Future.value(false);
    final step = (route.length / _linePoints).ceil();
    final line = [
      for (var i = 0; i < route.length; i += step) route[i],
      if ((route.length - 1) % step != 0) route.last,
    ];
    var length = 0.0;
    for (var i = 1; i < line.length; i++) {
      length += haversineM(
        line[i - 1].lat,
        line[i - 1].lng,
        line[i].lat,
        line[i].lng,
      );
    }
    // A line of few points cuts corners, so it gets more room.
    final within = (150 + length / (line.length - 1) * 0.15)
        .clamp(200, 1000)
        .round();
    return _fetch(line, within, (q) => metresToLine(q, line) < within - 50);
  }

  Future<bool> _fetch(
    List<GeoPoint> line,
    int withinM,
    bool Function(GeoPoint) covers,
  ) async {
    final api = _ref.read(roadNotesApiProvider);
    final user = _user;
    if (api == null || user == null) return false;
    try {
      final notes = await api.near(line, withinM: withinM);
      if (user != _user) return false;
      await _store.merge(user, notes, covers, _now());
      return true;
    } catch (e) {
      _log.info('notes not loaded: $e');
      return false;
    }
  }
}

/// Metres from [p] to the nearest part of [line].
double metresToLine(GeoPoint p, List<GeoPoint> line) {
  final kx = 111320 * math.cos(p.lat * math.pi / 180);
  const ky = 110540.0;
  var best = double.infinity;
  for (var i = 1; i < line.length; i++) {
    final ax = (line[i - 1].lng - p.lng) * kx;
    final ay = (line[i - 1].lat - p.lat) * ky;
    final dx = (line[i].lng - p.lng) * kx - ax;
    final dy = (line[i].lat - p.lat) * ky - ay;
    final len2 = dx * dx + dy * dy;
    final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
    final x = ax + t * dx, y = ay + t * dy;
    best = math.min(best, x * x + y * y);
  }
  return math.sqrt(best);
}

/// Keeps the copy fresh while the app runs: sends waiting changes when the
/// internet is back, and during a ride gets what lies around and along the
/// route.
final roadNotesKeeperProvider = Provider<void>((ref) {
  final notes = ref.read(roadNotesControllerProvider);
  GeoPoint? got;
  var busy = false;

  Future<void> look({bool anew = false}) async {
    final ride = ref.read(rideRecorderProvider);
    final at = ride.lastFix;
    if (busy ||
        !ride.active ||
        at == null ||
        ref.read(networkStatusProvider).value?.online != true) {
      return;
    }
    final last = got;
    if (!anew &&
        last != null &&
        haversineM(last.lat, last.lng, at.lat, at.lng) < 8000) {
      return;
    }
    busy = true;
    // Also after a failure: the next try is after some kilometres, or when
    // the internet comes back, not at every fix.
    got = at;
    await notes.around(at);
    busy = false;
  }

  ref.listen(networkStatusProvider.select((n) => n.value?.online), (_, online) {
    if (online != true) return;
    unawaited(notes.push());
    unawaited(look(anew: true));
    final route = ref.read(routeFollowProvider)?.route;
    if (route != null) unawaited(notes.along(route.points));
  }, fireImmediately: true);
  ref.listen(currentUserIdProvider, (_, user) {
    if (user != null) unawaited(notes.push());
  });
  // About every kilometre, not at every fix.
  ref.listen(
    rideRecorderProvider.select((r) {
      final p = r.active ? r.lastFix : null;
      return p == null ? null : ((p.lat * 100).round(), (p.lng * 100).round());
    }),
    (_, at) {
      if (at == null) {
        got = null;
        return;
      }
      // Also what failed to go out before, though the internet was there.
      unawaited(notes.push());
      unawaited(look());
    },
  );
  ref.listen(routeFollowProvider.select((f) => f?.route), (_, route) {
    if (route != null) unawaited(notes.along(route.points));
  });
});

/// What the ride screen shows about notes right now.
class RoadNoteWatch {
  const RoadNoteWatch({this.ahead, this.aheadM = 0, this.passed});
  final RoadNote? ahead;
  final double aheadM;

  /// "Is it still there?"
  final RoadNote? passed;
}

/// Warns about notes ahead on any ride, with the screen off too.
final roadNoteWatchProvider = NotifierProvider<RoadNoteWatcher, RoadNoteWatch>(
  RoadNoteWatcher.new,
);

class RoadNoteWatcher extends Notifier<RoadNoteWatch> {
  static const askFor = Duration(seconds: 45);

  NoteSpotter _spotter = NoteSpotter();
  List<RoadNote> _notes = const [];
  double _nearest = double.infinity;
  Timer? _ask;

  @override
  RoadNoteWatch build() {
    _spotter = NoteSpotter();
    _nearest = double.infinity;
    ref.onDispose(() => _ask?.cancel());
    // A new ride starts from nothing.
    final ride = ref.watch(rideRecorderProvider.select((r) => r.rideId));
    if (ride == null) return const RoadNoteWatch();
    ref.listen(
      roadNotesProvider,
      (_, next) => _notes = next.value ?? const [],
      fireImmediately: true,
    );
    ref.listen(rideRecorderProvider.select((r) => r.lastFix), (_, at) {
      if (at != null) _look(at);
    });
    return const RoadNoteWatch();
  }

  void noted(String id) => _spotter.noted(id);

  void _look(GeoPoint at) {
    if (ref.read(rideRecorderProvider).phase != RecorderPhase.recording) {
      return;
    }
    final seen = _spotter.update(at, _notes);
    var ahead = state.ahead;
    var metres = 0.0;
    if (ahead != null) {
      metres = haversineM(at.lat, at.lng, ahead.at.lat, ahead.at.lng);
      _nearest = math.min(_nearest, metres);
      // Ridden past it, or turned off before it.
      if (metres > _nearest + 80) ahead = null;
    }
    if (seen.ahead.isNotEmpty) {
      (ahead, metres) = seen.ahead.first;
      _nearest = metres;
      _warn(seen.ahead);
    }
    final passed = seen.passed;
    if (passed != null && !passed.mine) {
      _ask?.cancel();
      _ask = Timer(
        askFor,
        () => _show(ahead: state.ahead, metres: state.aheadM),
      );
      _show(ahead: ahead, metres: metres, passed: passed);
    } else if (ahead != state.ahead || ahead != null) {
      _show(ahead: ahead, metres: metres, passed: state.passed);
    }
  }

  void _show({RoadNote? ahead, double metres = 0, RoadNote? passed}) {
    if (ref.mounted) {
      state = RoadNoteWatch(ahead: ahead, aheadM: metres, passed: passed);
    }
  }

  void _warn(List<(RoadNote, double)> ahead) {
    final (first, m) = ahead.first;
    ref
        .read(rideWarnerProvider)
        .warn(
          RideAlert.roadNote,
          title: noteAloud(first, m),
          body: first.mine ? 'You noted this.' : 'Another rider noted this.',
          aloud: [for (final (n, d) in ahead) noteAloud(n, d)].join(' '),
        );
  }

  /// The rider's answer to "Still there?".
  Future<void> answer({required bool still}) async {
    final note = state.passed;
    if (note == null) return;
    _ask?.cancel();
    _show(ahead: state.ahead, metres: state.aheadM);
    await ref.read(roadNotesControllerProvider).answer(note, still: still);
  }
}
