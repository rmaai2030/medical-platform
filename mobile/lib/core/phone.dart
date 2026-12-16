/// Same rules as the server (backend/src/common/phone.ts):
/// Egyptian mobiles start with 010, 011, 012 or 015 and have 11 digits.
/// Returns +20XXXXXXXXXX, or null when the number is not valid.
String? normalizeEgyptianMobile(String input) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final a = arabicIndic.indexOf(ch);
    final p = persian.indexOf(ch);
    if (a >= 0) {
      buffer.write(a);
    } else if (p >= 0) {
      buffer.write(p);
    } else if (!' -().'.contains(ch)) {
      buffer.write(ch);
    }
  }
  var s = buffer.toString();
  if (s.startsWith('+')) {
    s = s.substring(1);
  } else if (s.startsWith('00')) {
    s = s.substring(2);
  }

  String national;
  if (s.startsWith('20') && s.length == 12) {
    national = '0${s.substring(2)}';
  } else if (s.length == 11) {
    national = s;
  } else if (s.length == 10 && s.startsWith('1')) {
    national = '0$s';
  } else {
    return null;
  }
  if (!RegExp(r'^01[0125]\d{8}$').hasMatch(national)) return null;
  return '+20${national.substring(1)}';
}

/// +201012345678 → 010 1234 5678 (for display)
String formatLocalPhone(String e164) {
  if (!e164.startsWith('+20') || e164.length != 13) return e164;
  final n = '0${e164.substring(3)}';
  return '${n.substring(0, 3)} ${n.substring(3, 7)} ${n.substring(7)}';
}
