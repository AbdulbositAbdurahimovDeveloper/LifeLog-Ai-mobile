/// Backend xatosi. Mantiq uchun `code` ishlatiladi, `message` odamga ko'rsatiladi.
class ApiError implements Exception {
  const ApiError(
    this.status,
    this.code, {
    this.message,
    this.fieldErrors = const {},
    this.retryAfter,
  });

  const ApiError.network() : this(0, 'NETWORK');
  const ApiError.unauthorized() : this(401, 'UNAUTHORIZED');

  final int status;
  final String code;
  final String? message;

  /// maydon nomi -> matn (faqat VALIDATION_FAILED da)
  final Map<String, String> fieldErrors;

  /// Necha soniyadan keyin qayta urinish mumkin (429 da)
  final int? retryAfter;

  @override
  String toString() => 'ApiError($status, $code)';
}

// Backend matnidan boshqacha ko'rsatiladigan kodlar. Qolganida backend matni chiqadi.
const _messages = {
  'NETWORK':
      "Internetga ulanib bo'lmadi. Aloqani tekshirib, qayta urinib ko'ring.",
  'UNAUTHORIZED': 'Seans tugadi. Qayta kiring.',
  'FORBIDDEN': "Bu amal uchun ruxsat yo'q.",
  'REQUEST_INVALID': "So'rov noto'g'ri.",
  'INTERNAL_ERROR': "Serverda xatolik. Birozdan keyin urinib ko'ring.",
};

String errorMessage(Object error) {
  if (error is! ApiError) return 'Xatolik yuz berdi.';
  final text = _messages[error.code] ?? error.message ?? 'Xatolik yuz berdi.';
  final wait = error.retryAfter;
  if (error.status == 429 && wait != null) {
    return "$text $wait soniyadan keyin urinib ko'ring.";
  }
  return text;
}
