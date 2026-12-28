/// The same rules as packages/core/src/schemas.ts. The database enforces them too.
abstract final class Validate {
  static String? name(String? v) => (v ?? '').trim().isEmpty ? 'Enter the customer name' : null;
  static String cleanMobile(String v) => v.replaceAll(RegExp(r'[\s()-]'), '');

  /// A number from the phone's contacts. +91, 0091 and a leading 0 are dropped from
  /// Indian numbers, so one person is not saved twice under two spellings.
  static String contactMobile(String v) {
    final kept = v.replaceAll(RegExp(r'[^0-9+]'), '');
    return RegExp(r'^(?:\+91|0091|91|0)?([6-9][0-9]{9})$').firstMatch(kept)?[1] ?? kept;
  }

  static String? mobile(String? v) =>
      RegExp(r'^\+?[0-9]{8,15}$').hasMatch(cleanMobile(v ?? '')) ? null : 'Enter a valid mobile number';
  static String? optionalMobile(String? v) => (v ?? '').trim().isEmpty ? null : mobile(v);
  static String? email(String? v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid email';
  static String? optionalEmail(String? v) => (v ?? '').trim().isEmpty ? null : email(v);
  static String? password(String? v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null;
  static String? required(String? v, String message) => (v ?? '').trim().isEmpty ? message : null;

  static String cleanAmount(String v) => v.trim().replaceAll(',', '');
  static String? amount(String? v) {
    final text = cleanAmount(v ?? '');
    if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(text)) return 'Enter an amount with up to 2 decimals';
    return double.parse(text) > 0 ? null : 'Amount must be more than zero';
  }

  static String? optionalAmount(String? v) => (v ?? '').trim().isEmpty ? null : amount(v);
}
