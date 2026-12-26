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
  'GOOGLE_FAILED': "Google bilan kirish yakunlanmadi. Qayta urinib ko'ring.",
  'GOOGLE_ALREADY_REGISTERED':
      "Bu Google'ning alohida akkaunti bor, akkauntlar birlashtirilmaydi.",
  'USER_NOT_FOUND': 'Foydalanuvchi topilmadi.',
  'USERNAME_TAKEN': 'Bu username band.',
  'CANNOT_DELETE_SELF': "O'zingizni o'chira olmaysiz.",
  'LAST_ADMIN': "Oxirgi adminni o'zgartirib yoki o'chirib bo'lmaydi.",
  'CONFIRMATION_REQUIRED': "Tasdiqlash id si noto'g'ri.",
  'AI_LIMIT_USER': 'Bugungi AI limitingiz tugadi.',
  'AI_LIMIT_POOL': "Bepul AI limiti bugun tugadi. Ertaga qayta urinib ko'ring.",
  'AI_NOT_CONFIGURED': 'AI hozircha sozlanmagan.',
  'AI_UNAVAILABLE': "AI hozir ishlamayapti. Birozdan keyin urinib ko'ring.",
  'AI_PROVIDER_ERROR': 'AI provayderi javob bermadi.',
  'NOT_FOOD': "Bu ovqatga o'xshamaydi.",
  'MEAL_NOT_ACTIVE':
      "Bu ovqat endi tahrirlanmaydi (muddati o'tgan yoki yakunlangan).",
  'MEAL_NOT_FOUND': 'Ovqat topilmadi.',
  'INVALID_ANSWER': "Javob noto'g'ri.",
  'TOO_MANY_PHOTOS': "Rasm soni tarifdagidan ko'p.",
  'PAYLOAD_TOO_LARGE': 'Fayl juda katta.',
  'UNSUPPORTED_IMAGE': 'Faqat JPEG yoki PNG rasm yuboring.',
  'STORAGE_ERROR': "Rasmni saqlab bo'lmadi.",
  'ILLEGAL_ROLE_CHANGE':
      "Bu amalni bajarib bo'lmaydi (o'zingiz yoki asosiy admin).",
  'PRICE_REQUIRED': 'Avval narxni kiriting.',
  'ILLEGAL_STATE': "Amalni hozir bajarib bo'lmaydi.",
  'RESOURCE_NOT_FOUND': 'Topilmadi.',
  'NOT_FOUND': 'Topilmadi.',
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
