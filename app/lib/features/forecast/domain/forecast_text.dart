import '../../../core/utils/format.dart';
import '../../voice/domain/ride_speech.dart';
import 'ride_forecast.dart';

/// The forecast in words: for the screen, and out loud.
abstract final class ForecastText {
  static String km(double m) => 'km ${(m / 1000).round()}';

  static String battery(RideForecast f) {
    final short = f.arrivesAtM == null || f.batteryEndsAtM == null
        ? null
        : f.arrivesAtM! - f.batteryEndsAtM!;
    final when = f.batteryEndsAtM == null
        ? 'at about ${Fmt.time(f.batteryEndsAt!)}'
        : 'at about ${km(f.batteryEndsAtM!)}';
    return [
      'Your phone runs out $when',
      if (short != null && short >= 1000)
        ', ${(short / 1000).round()} km before ${f.destination ?? 'the finish'}',
      '. Letting the screen turn off saves the most.',
    ].join();
  }

  static String batteryAloud(RideForecast f) => f.batteryEndsAtM == null
      ? 'Your phone will not last much longer. Turn the screen off to save power.'
      : 'Your phone will run out at about kilometre ${(f.batteryEndsAtM! / 1000).round()}. Turn the screen off to save power.';

  static String dark(RideForecast f) =>
      'Sunset is at ${Fmt.time(f.sunsetAt!)}'
      '${f.sunsetAtM == null ? '' : ', around ${km(f.sunsetAtM!)}'}. '
      'You reach ${f.destination ?? 'the finish'} at about ${Fmt.time(f.arrivesAt!)}. Have your lights ready.';

  static String darkAloud(RideForecast f, DateTime now) =>
      'You will arrive after dark. Sunset is in ${RideSpeech.duration(f.sunsetAt!.difference(now))}. Have your lights ready.';
}
