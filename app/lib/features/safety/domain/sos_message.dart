import '../../../core/models/geo_point.dart';
import '../../../core/utils/format.dart';

/// The text a rider sends to their emergency contacts (ADR-032). Plain
/// letters only: one other sign makes every SMS part hold less than half.
String sosText({
  String? name,
  GeoPoint? at,
  double? accuracyM,
  DateTime? when,
  String? liveUrl,
}) => [
  name == null || name.isEmpty
      ? 'SOS. I need help.'
      : 'SOS. This is $name. I need help.',
  if (at != null)
    'I am here${when == null ? '' : ' (${Fmt.time(when)})'}: '
        'https://maps.google.com/?q=${at.lat.toStringAsFixed(5)},${at.lng.toStringAsFixed(5)}'
  else
    'My phone has no location right now.',
  if (at != null && accuracyM != null && accuracyM > 100)
    'Only a rough place, within ${Fmt.metres(accuracyM)}.',
  if (liveUrl != null) 'Follow me live: $liveUrl',
].join(' ');

/// Opens the phone's SMS app with everyone filled in. The rider presses send:
/// iPhones allow nothing else, and Google Play keeps silent SMS for messaging
/// apps.
Uri smsUri(List<String> phones, String body, {required bool ios}) {
  final to = phones.join(',');
  final text = Uri.encodeComponent(body);
  return Uri.parse(
    ios ? 'sms:/open?addresses=$to&body=$text' : 'sms:$to?body=$text',
  );
}
