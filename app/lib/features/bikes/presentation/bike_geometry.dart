import 'dart:math' as math;
import 'dart:ui';

import '../domain/bike.dart';

enum BikeBar { drop, flat, riser, aero, bullhorn }

enum BikeFrame { diamond, stepThrough, folding }

/// Measurements of a typical bike of each kind, in millimetres and degrees,
/// as on a maker's geometry chart. The drawing is worked out from these, so
/// the proportions are those of a real bike.
///
/// Points have their origin on the ground below the bottom bracket, x forward
/// and y up.
class BikeGeometry {
  const BikeGeometry({
    this.wheelR = 340,
    this.tyre = 28,
    this.rim = 30,
    this.bbDrop = 72,
    this.chainstay = 410,
    this.stack = 555,
    this.reach = 385,
    this.headAngle = 73,
    this.seatAngle = 73.5,
    this.headTube = 145,
    this.seatTube = 500,
    this.rake = 45,
    this.saddle = 720,
    this.topTubeDrop = 25,
    this.tube = 36,
    this.bar = BikeBar.drop,
    this.frame = BikeFrame.diamond,
    this.paint = const Color(0xFFE9EAEC),
    this.sidewall,
    this.knobs = false,
    this.suspension = false,
    this.discBrakes = true,
    this.discWheel = false,
    this.gears = true,
    this.battery = false,
    this.rack = false,
    this.mudguards = false,
    this.bottles = 0,
    this.stabilisers = false,
    this.crank = 172,
    this.chainring = 100,
  });

  final double wheelR, tyre, rim;
  final double bbDrop, chainstay, stack, reach;
  final double headAngle, seatAngle;
  final double headTube, seatTube, rake;

  /// Bottom bracket to the top of the saddle, along the seat tube.
  final double saddle;

  /// How far down the seat tube the top tube joins.
  final double topTubeDrop;
  final double tube;
  final BikeBar bar;
  final BikeFrame frame;
  final Color paint;

  /// Tan tyre walls; null for black ones.
  final Color? sidewall;
  final bool knobs, suspension, discBrakes, discWheel, gears, battery;
  final bool rack, mudguards, stabilisers;
  final int bottles;
  final double crank, chainring;

  static double _rad(double deg) => deg * math.pi / 180;

  Offset get bb => Offset(0, wheelR - bbDrop);
  Offset get rear =>
      Offset(-math.sqrt(chainstay * chainstay - bbDrop * bbDrop), wheelR);

  /// Down along the steering axis.
  Offset get steer =>
      Offset(math.cos(_rad(headAngle)), -math.sin(_rad(headAngle)));

  /// Up along the seat tube.
  Offset get seat =>
      Offset(-math.cos(_rad(seatAngle)), math.sin(_rad(seatAngle)));

  Offset get headTop => bb + Offset(reach, stack);
  Offset get headLow => headTop + steer * headTube;

  /// Square to the steering axis, forward.
  Offset get ahead => Offset(-steer.dy, steer.dx);

  Offset get front {
    final atAxle = headLow + ahead * rake;
    return atAxle + steer * ((atAxle.dy - wheelR) / -steer.dy);
  }

  double get wheelbase => front.dx - rear.dx;
  Offset get seatTop => bb + seat * seatTube;
  Offset get saddleTop => bb + seat * saddle;

  static BikeGeometry of(BikeKind k) => switch (k) {
    BikeKind.road => const BikeGeometry(rim: 42, bottles: 2),
    BikeKind.gravel => const BikeGeometry(
      wheelR: 350,
      tyre: 42,
      bbDrop: 75,
      chainstay: 430,
      stack: 585,
      headAngle: 71,
      headTube: 150,
      seatTube: 480,
      rake: 50,
      saddle: 715,
      topTubeDrop: 35,
      tube: 40,
      paint: Color(0xFFB9B6AC),
      sidewall: Color(0xFF9C8566),
      knobs: true,
      bottles: 2,
    ),
    BikeKind.mtb => const BikeGeometry(
      wheelR: 370,
      tyre: 60,
      rim: 26,
      bbDrop: 40,
      chainstay: 437,
      stack: 620,
      reach: 445,
      headAngle: 66.5,
      seatAngle: 75,
      headTube: 110,
      seatTube: 430,
      rake: 44,
      saddle: 690,
      topTubeDrop: 25,
      tube: 48,
      bar: BikeBar.riser,
      paint: Color(0xFF8D949B),
      knobs: true,
      suspension: true,
      bottles: 1,
      chainring: 72,
    ),
    BikeKind.hybrid => const BikeGeometry(
      wheelR: 352,
      tyre: 38,
      rim: 24,
      bbDrop: 68,
      chainstay: 442,
      stack: 610,
      headAngle: 71,
      seatAngle: 73,
      headTube: 160,
      seatTube: 470,
      rake: 50,
      saddle: 705,
      tube: 38,
      bar: BikeBar.flat,
      paint: Color(0xFFC6CACE),
      rack: true,
      mudguards: true,
      bottles: 1,
      chainring: 88,
    ),
    BikeKind.tt => const BikeGeometry(
      tyre: 25,
      rim: 82,
      bbDrop: 74,
      chainstay: 400,
      stack: 505,
      reach: 415,
      headAngle: 72.5,
      seatAngle: 78,
      headTube: 105,
      seatTube: 510,
      rake: 43,
      saddle: 745,
      topTubeDrop: 18,
      tube: 58,
      bar: BikeBar.aero,
      discWheel: true,
      discBrakes: false,
      chainring: 108,
    ),
    BikeKind.ebike => const BikeGeometry(
      wheelR: 355,
      tyre: 47,
      rim: 26,
      bbDrop: 62,
      chainstay: 465,
      stack: 640,
      reach: 395,
      headAngle: 69,
      seatAngle: 72,
      headTube: 185,
      seatTube: 460,
      rake: 50,
      saddle: 700,
      tube: 44,
      bar: BikeBar.flat,
      frame: BikeFrame.stepThrough,
      paint: Color(0xFFA4A9AF),
      battery: true,
      rack: true,
      mudguards: true,
      chainring: 80,
    ),
    BikeKind.fixie => const BikeGeometry(
      wheelR: 338,
      tyre: 26,
      rim: 44,
      bbDrop: 58,
      chainstay: 402,
      stack: 560,
      reach: 388,
      headAngle: 74,
      seatAngle: 74,
      headTube: 135,
      seatTube: 545,
      rake: 38,
      topTubeDrop: 14,
      tube: 29,
      bar: BikeBar.bullhorn,
      paint: Color(0xFFF2F2F2),
      discBrakes: false,
      gears: false,
      chainring: 96,
    ),
    BikeKind.folding => const BikeGeometry(
      wheelR: 218,
      tyre: 40,
      rim: 20,
      bbDrop: -62,
      chainstay: 395,
      stack: 300,
      reach: 400,
      headAngle: 72,
      seatAngle: 71,
      headTube: 125,
      seatTube: 300,
      rake: 30,
      saddle: 680,
      tube: 52,
      bar: BikeBar.flat,
      frame: BikeFrame.folding,
      paint: Color(0xFFD9DBDD),
      discBrakes: false,
      mudguards: true,
      crank: 165,
      chainring: 100,
    ),
    BikeKind.kids => const BikeGeometry(
      wheelR: 205,
      tyre: 46,
      rim: 20,
      bbDrop: -20,
      chainstay: 290,
      stack: 325,
      reach: 245,
      headAngle: 69,
      seatAngle: 70,
      headTube: 95,
      seatTube: 235,
      rake: 28,
      saddle: 385,
      topTubeDrop: 60,
      tube: 34,
      bar: BikeBar.riser,
      paint: Color(0xFFEDEDED),
      knobs: true,
      discBrakes: false,
      gears: false,
      stabilisers: true,
      crank: 95,
      chainring: 55,
    ),
    BikeKind.other => const BikeGeometry(
      wheelR: 345,
      tyre: 32,
      rim: 24,
      chainstay: 430,
      stack: 590,
      headAngle: 72,
      headTube: 150,
      seatTube: 520,
      saddle: 710,
      topTubeDrop: 18,
      tube: 32,
      bar: BikeBar.flat,
      paint: Color(0xFFCFD2D5),
      discBrakes: false,
      bottles: 1,
    ),
  };
}
