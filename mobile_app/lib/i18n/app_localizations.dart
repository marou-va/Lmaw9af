import 'package:flutter/material.dart';

class AppI18n {
  static bool isArabic = false;

  static TextDirection get textDirection =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;

  static String get appName => isArabic ? 'الموقف' : 'Lmaw9af';
  static String get casablancaBadge =>
      isArabic ? 'الدار البيضاء' : 'Casablanca';

  // Auth
  static String get authTitle =>
      isArabic ? 'مرحباً بكم في الموقف' : 'Bienvenue sur Lmaw9af';
  static String get authSubtitle => isArabic
      ? 'منصة الثقة للربط المباشر مع المعلمين والحرفيين بالدار البيضاء'
      : 'Artisans vérifiés à Casablanca • Devis clair & déplacements maîtrisés';
  static String get loginTab => isArabic ? 'تسجيل الدخول' : 'Connexion';
  static String get registerTab => isArabic ? 'إنشاء حساب' : 'Inscription';
  static String get emailLabel => isArabic ? 'البريد الإلكتروني' : 'E-mail';
  static String get passwordLabel => isArabic ? 'كلمة المرور' : 'Mot de passe';
  static String get fullNameLabel => isArabic ? 'الاسم الكامل' : 'Nom complet';
  static String get phoneLabel =>
      isArabic ? 'رقم الهاتف (+212)' : 'Téléphone (+212)';
  static String get chooseRoleLabel => isArabic
      ? 'اختر نوع حسابك (دور واحد) :'
      : 'Choisissez votre profil (rôle unique) :';
  static String get roleClient =>
      isArabic ? 'زبون (أبحث عن معلم)' : 'Client (Je cherche un artisan)';
  static String get roleProvider =>
      isArabic ? 'معلم / حرفي (أقدم خدمات)' : 'Artisan / Prestataire';
  static String get loginBtn => isArabic ? 'دخول آمن' : 'Se connecter';
  static String get registerBtn =>
      isArabic ? 'إنشاء الحساب' : 'Créer mon compte';
  static String get googleLoginBtn =>
      isArabic ? 'المتابعة عبر Google' : 'Continuer avec Google';
  static String get demoQuickLogin =>
      isArabic ? 'دخول سريع للتجربة :' : 'Accès rapide démo :';
  static String get serverConfigTitle =>
      isArabic ? 'رابط الخادم (API)' : 'Serveur API';
  static String get logout => isArabic ? 'تسجيل الخروج' : 'Se déconnecter';

  // Navigation (Client vs Artisan separated)
  static String get navExplore => isArabic ? 'اكتشف' : 'Explorer';
  static String get navRequests => isArabic ? 'طلباتي' : 'Mes Demandes';
  static String get navProfile => isArabic ? 'حسابي' : 'Profil';
  static String get navArtisanRequests =>
      isArabic ? 'الطلبات الواردة' : 'Demandes reçues';
  static String get navArtisanProfile =>
      isArabic ? 'ملفي المهني' : 'Mon Profil Pro';

  // Badges & Status
  static String get verifiedBadge =>
      isArabic ? 'معلم موثوق من الموقف' : 'Profil vérifié par Lmaw9af';
  static String get pendingBadge =>
      isArabic ? 'قيد المراجعة من الإدارة' : 'En attente de validation Admin';
  static String get availableNow => isArabic ? 'متاح حالياً' : 'Disponible';
  static String get unavailableNow => isArabic ? 'غير متاح' : 'Indisponible';

  // Client Explore
  static String get allDistricts =>
      isArabic ? 'جميع أحياء الدار البيضاء' : 'Tous les quartiers';
  static String get allCategories =>
      isArabic ? 'جميع الحرف' : 'Tous les métiers';
  static String get tradeFilterLabel => isArabic ? 'المهنة' : 'Métier';
  static String get districtFilterLabel => isArabic ? 'الحي' : 'Quartier';
  static String get exploreFilters =>
      isArabic ? 'تصفية الحرفيين' : 'Filtrer les artisans';
  static String get clearFilters =>
      isArabic ? 'مسح' : 'Effacer';
  static String get gpsActiveLabel =>
      isArabic ? 'موقعي الحالي (GPS)' : 'Ma position actuelle (GPS)';
  static String get gpsOffLabel =>
      isArabic ? 'البحث اليدوي عن عنوان' : 'Recherche manuelle par adresse';
  static String get knnTitle => isArabic
      ? 'أقرب 5 معلمين لموقعك (KNN)'
      : 'Top 5 artisans les plus proches (KNN)';
  static String get artisansCountSuffix => isArabic
      ? 'معلمين موثوقين بالدار البيضاء'
      : 'artisans vérifiés à Casablanca';
  static String get viewProfileBtn =>
      isArabic ? 'الملف والأعمال' : 'Voir profil';
  static String get requestService =>
      isArabic ? 'طلب خدمة' : 'Demander un devis';

  // Create Request & Predefined Needs
  static String get newRequestTitle =>
      isArabic ? 'طلب خدمة جديد' : 'Nouvelle demande';
  static String get selectCategoryLabel =>
      isArabic ? 'نوع الحرفة :' : 'Catégorie de métier :';
  static String get selectQuickNeedLabel => isArabic
      ? 'اختر نوع الخدمة / المشكل (لتوفير الوقت) :'
      : 'Sélection rapide du besoin (gain de temps) :';
  static String get customTitleLabel =>
      isArabic ? 'أو اكتب عنواناً مخصصاً :' : 'Titre du besoin :';
  static String get descriptionLabel =>
      isArabic ? 'وصف إضافي وتفاصيل :' : 'Description détaillée :';
  static String get districtLabel =>
      isArabic ? 'الحي (الدار البيضاء) :' : 'Quartier (Casablanca) :';
  static String get exactAddressLabel => isArabic
      ? 'العنوان الدقيق (الشارع، العمارة، الطابق) :'
      : 'Adresse exacte (Rue, Immeuble, Étage) :';
  static String get requestLocationButton => isArabic
      ? 'استخدام موقعي لتحسين تقدير السعر'
      : 'Utiliser ma position pour affiner le devis';
  static String get requestLocationSaved => isArabic
      ? 'تم حفظ الموقع لهذا الطلب'
      : 'Position enregistrée pour cette demande';
  static String get requestLocationPrivacy => isArabic
      ? 'لن تتم مشاركة موقعك الدقيق مع الحرفي إلا بعد قبول عرض السعر.'
      : 'Votre position précise sera partagée avec l’artisan uniquement après acceptation du devis.';
  static String get sendRequestBtn =>
      isArabic ? 'إرسال الطلب' : 'Envoyer la demande';

  // Displacement Modes & Pricing Explanation
  static String get displacementTitle => isArabic
      ? 'طريقة التنقل وتسعيرة المشوار :'
      : 'Mode de déplacement & Règle tarifaire :';
  static String get modeBProviderMoves => isArabic
      ? 'الخيار ب : المعلم يتنقل إلى منزلك'
      : 'Mode B : L\'artisan se déplace chez vous';
  static String get modeAClientMoves => isArabic
      ? 'الخيار أ : تتنقل أنت إلى ورشة المعلم'
      : 'Mode A : Vous vous déplacez chez l\'artisan';
  static String get modeNoTravel =>
      isArabic ? 'بدون تنقل (عن بعد / نفس المكان)' : 'Sans déplacement';

  static String getDisplacementExplanation(String mode) {
    if (mode == 'MODE_B_PROVIDER_MOVES') {
      return isArabic
          ? '• الخيار ب (المعلم كيجي لعندك): كيتزاد تعويض التنقل حسب المسافة في الدار البيضاء (من 30 إلى 100 درهم) زيادة على أجرة اليد العاملة والسلعة المبررة.'
          : '• Mode B (Artisan à domicile) : Des frais de déplacement s\'appliquent selon la distance à Casablanca (30 à 100 MAD indicatifs), en plus de la main d\'œuvre et des fournitures justifiées.';
    }
    if (mode == 'MODE_A_CLIENT_MOVES') {
      return isArabic
          ? '• الخيار أ (أنت كتمشي لعند المعلم): مصاريف التنقل كتكون 0 درهم! كتخلص فقط أجرة الخدمة والسلعة المتفق عليها.'
          : '• Mode A (Vous vous déplacez) : Les frais de déplacement sont de 0 MAD ! Vous ne réglez que la main d\'œuvre et les éventuelles fournitures.';
    }
    return isArabic
        ? '• بدون تنقل: مصاريف التنقل هي 0 درهم.'
        : '• Sans déplacement : Aucun frais de déplacement (0 MAD).';
  }

  // Privacy
  static String get addressLockedAlert => isArabic
      ? 'حماية الخصوصية: عنوانك الدقيق يبقى مخفياً ولا يظهر للمعلم إلا بعد موافقتك على الدوفي.'
      : 'Confidentialité (CNDP) : Votre adresse exacte reste masquée jusqu\'à votre acceptation du devis.';
  static String get addressUnlocked =>
      isArabic ? 'تم كشف العنوان الدقيق للطرفين' : 'Adresse exacte débloquée';

  // Quotes & Material Justification
  static String get quoteTitle =>
      isArabic ? 'تفاصيل الدوفي المسبق' : 'Détail du Devis';
  static String get laborCost => isArabic ? 'اليد العاملة' : 'Main d\'œuvre';
  static String get travelCost => isArabic ? 'التنقل' : 'Déplacement';
  static String get materialsCost =>
      isArabic ? 'السلعة/المشتريات' : 'Achats / Pièces';
  static String get totalCash =>
      isArabic ? 'المجموع المؤدى كاش' : 'Total à payer (espèces)';
  static String get materialJustificationTitle => isArabic
      ? 'تبرير المشتريات والسلعة :'
      : 'Justification des achats & pièces :';
  static String get acceptQuote => isArabic
      ? 'الموافقة على الدوفي وتثبيت الثمن'
      : 'Accepter le devis (Figer le prix)';
  static String get estimatedTravelDuration => isArabic
      ? 'المدة المقدرة للتنقل (بالدقائق)'
      : 'Durée estimée du trajet (minutes)';
  static String get estimatedWorkDuration =>
      isArabic ? 'المدة المقدرة للتدخل' : 'Durée estimée de l’intervention';
  static String get estimatedWorkDurationHint => isArabic
      ? 'اترك الحقل فارغاً لاستخدام توصية النظام.'
      : 'Laissez vide pour utiliser la recommandation du système.';
  static String travelPriceRecommendationHint(int price) => isArabic
      ? 'الموصى به: $price درهم. اترك الحقل فارغاً لاستخدام التوصية.'
      : 'Recommandé : $price MAD. Laissez vide pour appliquer la recommandation.';
  static String travelTimeRecommendationHint(int minutes) => isArabic
      ? 'الموصى به: $minutes دقيقة. اترك الحقل فارغاً لاستخدام التوصية.'
      : 'Recommandé : $minutes min. Laissez vide pour appliquer la recommandation.';
  static String get noTravelDurationHint =>
      isArabic ? 'بدون تنقل' : 'Aucun déplacement';
  static String get systemRecommendationHint => isArabic
      ? 'بعض القيم موصى بها من النظام وتتحسن مع عروض الأسعار المقبولة وبيانات التنقل الفعلية.'
      : 'Certaines valeurs sont recommandées par le système et s’améliorent avec les devis acceptés et les trajets déclarés.';

  // Live location sharing
  static String get trackingTitle =>
      isArabic ? 'تتبع التنقل' : 'Suivi de déplacement';
  static String get trackingMapHeader =>
      isArabic ? 'مشاركة الموقع مباشرة' : 'Partage de position en direct';
  static String get trackingClientLabel => isArabic ? 'الزبون' : 'Client';
  static String get trackingProviderLabel => isArabic ? 'الحرفي' : 'Artisan';
  static String get shareMyLocation =>
      isArabic ? 'مشاركة موقعي' : 'Partager ma position';
  static String get stopSharing => isArabic ? 'إيقاف' : 'Arrêter';
  static String get trackingPrivacy => isArabic
      ? 'المشاركة اختيارية، ولا يراها سوى طرفي الطلب، وتتوقف عند انتهاء الطلب.'
      : 'Le partage est volontaire, visible uniquement par les deux participants et s’arrête à la fin de la demande.';
  static String get trackingWaiting => isArabic
      ? 'تُعرض خريطة OpenStreetMap أعلاه؛ فعّل «مشاركة موقعي» لتتبع المسار المباشر.'
      : 'Activez « Partager ma position » pour diffuser votre trajet en direct sur la carte OSM.';
  static String get requestPhotosTitle => isArabic
      ? 'صور الطلب المرفقة'
      : 'Photos de la demande';
  static String get openedAtLabel => isArabic ? 'تاريخ الفتح' : 'Ouverte le';
  static String get closedAtLabel => isArabic ? 'تاريخ الإغلاق' : 'Fermée le';
  static String get closedBadgeLabel => isArabic ? 'مغلقة' : 'Fermée';
  static String get estimatedTripTitle => isArabic
      ? 'تقدير المسار والمدة والتنقل'
      : 'Estimation trajet, durée & déplacement';

  static String formatDateTime(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '—';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final yyyy = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy $hh:$min';
  }
  static String get travelOutcomeTitle =>
      isArabic ? 'التنقل الفعلي المنجز' : 'Trajet réellement effectué';
  static String get travelOutcomeDescription => isArabic
      ? 'تساعد هذه البيانات الفعلية على تحسين عروض الأسعار القادمة.'
      : 'Ce relevé réel aide à améliorer les prochains devis.';
  static String get actualTravelPrice => isArabic
      ? 'التكلفة الفعلية للتنقل (درهم)'
      : 'Coût réel du déplacement (MAD)';
  static String get actualTravelMinutes => isArabic
      ? 'المدة الفعلية للتنقل (بالدقائق)'
      : 'Durée réelle du trajet (minutes)';
  static String get continueWithoutOutcome =>
      isArabic ? 'المتابعة دون تسجيل' : 'Continuer sans relever';
  static String get saveOutcome => isArabic ? 'حفظ' : 'Enregistrer';
  static String get invalidTravelOutcome => isArabic
      ? 'يرجى إدخال مدة وتكلفة صحيحتين.'
      : 'Saisissez une durée et un coût valides.';

  // Delay Declaration
  static String get declareDelayBtn =>
      isArabic ? 'إعلان تأخير' : 'Déclarer un retard';
  static String get delayAlertTitle =>
      isArabic ? 'تنبيه بتأخير المعلم' : 'Retard déclaré par l\'artisan';

  // Lifecycle Actions
  static String get startWorkBtn =>
      isArabic ? 'بدء الخدمة' : 'Démarrer l\'intervention';
  static String get finishWorkBtn =>
      isArabic ? 'إنهاء العمل' : 'Marquer terminé';
  static String get closeWorkBtn =>
      isArabic ? 'تأكيد النهاية والتقييم' : 'Confirmer la fin & Noter';
  static String get disputeBtn =>
      isArabic ? 'تبليغ عن مشكل' : 'Signaler un litige';
  static String get writeMessageHint =>
      isArabic ? 'اكتب رسالتك هنا...' : 'Écrire un message...';

  static String translateUrgency(String urgency) {
    if (isArabic) {
      switch (urgency) {
        case 'FLEXIBLE': return 'موعد مرن';
        case 'WITHIN_48H': return 'خلال 48 ساعة';
        case 'EMERGENCY': return 'عاجل';
        default: return 'هذا الأسبوع';
      }
    }
    switch (urgency) {
      case 'FLEXIBLE': return 'Flexible';
      case 'WITHIN_48H': return 'Sous 48 h';
      case 'EMERGENCY': return 'Urgent';
      default: return 'Cette semaine';
    }
  }
  static String translateStatus(String status) {
    if (!isArabic) {
      switch (status) {
        case 'DRAFT_SENT':
          return 'Demande envoyée';
        case 'DISCUSSION':
          return 'Discussion en cours';
        case 'QUOTE_OFFERED':
          return 'Devis reçu · à examiner';
        case 'ACCEPTED':
          return 'Devis accepté';
        case 'IN_PROGRESS':
          return 'Intervention en cours';
        case 'COMPLETED_BY_PROVIDER':
          return 'Travail terminé · confirmation attendue';
        case 'CLOSED_BY_CLIENT':
          return 'Prestation clôturée';
        case 'DISPUTE':
          return 'Litige signalé · examen nécessaire';
        case 'CANCELLED':
          return 'Demande annulée';
        default:
          return status;
      }
    }
    switch (status) {
      case 'DRAFT_SENT':
        return 'تم إرسال الطلب';
      case 'DISCUSSION':
        return 'قيد النقاش';
      case 'QUOTE_OFFERED':
        return 'تم اقتراح دوفي';
      case 'ACCEPTED':
        return 'تم قبول الدوفي';
      case 'IN_PROGRESS':
        return 'العمل جاري الآن';
      case 'COMPLETED_BY_PROVIDER':
        return 'أنهى المعلم العمل';
      case 'CLOSED_BY_CLIENT':
        return 'مكتملة ومغلقة';
      case 'DISPUTE':
        return 'نزاع قيد المراجعة';
      case 'CANCELLED':
        return 'ملغاة';
      default:
        return status;
    }
  }

  static String translateQuoteStatus(String status) {
    if (isArabic) {
      switch (status) {
        case 'OFFERED':
          return 'مقترح';
        case 'ACCEPTED':
          return 'مقبول';
        case 'REJECTED':
          return 'مرفوض';
        case 'SUPERSEDED':
          return 'تم تعويضه';
      }
    }
    switch (status) {
      case 'OFFERED':
        return 'Proposé';
      case 'ACCEPTED':
        return 'Accepté';
      case 'REJECTED':
        return 'Refusé';
      case 'SUPERSEDED':
        return 'Remplacé';
      default:
        return status;
    }
  }
}
