class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.phoneE164,
  });
  final String id;
  final String name;
  final String phoneE164;

  factory EmergencyContact.fromRow(Map<String, dynamic> r) => EmergencyContact(
    id: r['id'] as String,
    name: r['name'] as String,
    phoneE164: r['phone_e164'] as String,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'name': name,
    'phone_e164': phoneE164,
  };

  static const maxContacts = 5;
}

/// Normalises an Indian or international number to E.164, or null if invalid.
/// "98765 43210" → "+919876543210"; "+44 7700 900123" → "+447700900123".
String? toE164(String raw, {String defaultCountryCode = '91'}) {
  var digits = raw.replaceAll(RegExp(r'[^\d+]'), '');
  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';
  if (!digits.startsWith('+')) {
    if (digits.startsWith('0')) digits = digits.substring(1);
    digits = digits.length == 10 ? '+$defaultCountryCode$digits' : '+$digits';
  }
  return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(digits) ? digits : null;
}
