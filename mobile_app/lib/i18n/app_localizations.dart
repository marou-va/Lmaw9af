import 'package:flutter/material.dart';

class AppI18n {
  static bool isArabic = false;

  static TextDirection get textDirection =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;

  static String get appName => isArabic ? 'الموقف (Lmaw9af)' : 'Lmaw9af';
  static String get casablancaBadge =>
      isArabic ? 'الدار البيضاء فقط' : 'Casablanca uniquement';

  // Navigation
  static String get navExplore => isArabic ? 'استكشاف' : 'Explorer';
  static String get navRequests => isArabic ? 'الطلبات' : 'Demandes';
  static String get navArtisan => isArabic ? 'فضاء المعلم' : 'Espace Artisan';
  static String get navSedona => isArabic ? 'تحليل سيدونا' : 'Sedona';
  static String get navProfile => isArabic ? 'حسابي' : 'Profil';

  // Badges & Actions
  static String get verifiedBadge =>
      isArabic ? 'ملف موثوق من طرف الموقف' : 'Profil vérifié par Lmaw9af';
  static String get requestService =>
      isArabic ? 'طلب خدمة ودوفي' : 'Demander un devis';
  static String get acceptQuote =>
      isArabic ? 'قبول الدوفي (تثبيت الثمن)' : 'Accepter ce devis (Prix figé)';
  static String get addressLockedAlert => isArabic
      ? 'العنوان الدقيق كيبقى مخفي حتى يوافق الطرفين على الدوفي'
      : 'Adresse exacte masquée jusqu\'à l\'acceptation bilatérale du devis.';
  static String get addressUnlocked =>
      isArabic ? 'العنوان الدقيق مفتوح للطرفين' : 'Adresse exacte révélée';

  // Displacement Modes
  static String get modeBProviderMoves => isArabic
      ? 'الخيار ب : المعلم كيتنقل لعند الزبون'
      : 'Mode B : Le prestataire se déplace';
  static String get modeAClientMoves => isArabic
      ? 'الخيار أ : الزبون كيتنقل عند المعلم'
      : 'Mode A : Le client se déplace';
  static String get modeNoTravel =>
      isArabic ? 'بدون تنقل (عن بعد)' : 'Sans déplacement';

  // Devis
  static String get quoteTitle => isArabic ? 'تفاصيل الدوفي' : 'Détail du Devis';
  static String get laborCost => isArabic ? 'أجرة الخدمة' : 'Main d\'œuvre';
  static String get travelCost => isArabic ? 'مصاريف التنقل' : 'Déplacement';
  static String get materialsCost => isArabic ? 'السلعة والقطع' : 'Fournitures';
  static String get totalCash =>
      isArabic ? 'المجموع نقداً (كاش)' : 'Total à régler en espèces';

  // Categories
  static String get allCategories => isArabic ? 'جميع الحرف' : 'Tous les métiers';
  static String get plumbing => isArabic ? 'البلومبي' : 'Plomberie';
  static String get electricity => isArabic ? 'التريسيان' : 'Électricité';
  static String get cleaning => isArabic ? 'التنظيف' : 'Ménage';
  static String get carpentry => isArabic ? 'النجارة' : 'Menuiserie';

  static String get knnTitle => isArabic ? 'أقرب 3 معلمين (KNN)' : 'Les 3 artisans les plus proches (KNN)';
}

