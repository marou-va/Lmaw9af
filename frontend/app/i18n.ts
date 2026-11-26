export type Locale = 'fr' | 'ar';

export const translations = {
  fr: {
    appName: "Lmaw9af",
    cityBadge: "Casablanca uniquement",
    tagline: "Plateforme de mise en relation avec les artisans de proximité à Casablanca",
    subtagline: "Finie l'attente sur la voie publique. Profils vérifiés, devis clair et déplacements maîtrisés.",
    nav: {
      search: "Trouver un artisan",
      requests: "Mes Demandes",
      providerSpace: "Espace Artisan",
      adminSpace: "Administration",
      login: "Se connecter avec Google",
      roleIndicator: "Connecté en tant que :"
    },
    roles: {
      client: "Client",
      provider: "Artisan / Prestataire",
      admin: "Modérateur Admin"
    },
    verificationBadge: "Profil vérifié par Lmaw9af",
    districts: {
      all: "Tous les quartiers de Casablanca",
      select: "Choisir un quartier",
      proximityGps: "Activer ma position GPS",
      gpsActive: "GPS Activé (Casablanca)"
    },
    trades: {
      all: "Tous les métiers",
      plumbing: "Plomberie & Sanitaire",
      electricity: "Électricité & Éclairage",
      cleaning: "Ménage & Entretien",
      carpentry: "Menuiserie & Bois",
      painting: "Peinture & Décoration",
      locksmith: "Serrurerie"
    },
    actions: {
      requestService: "Demander un service",
      contact: "Discuter & Demander un devis",
      viewProfile: "Voir le profil complet",
      acceptQuote: "Accepter ce devis (Verrouiller le prix)",
      rejectQuote: "Refuser / Demander révision",
      markStarted: "Démarrer la prestation",
      markFinished: "Marquer comme terminé",
      confirmClosure: "Confirmer la fin & Noter",
      dispute: "Signaler un litige / incident",
      submitDossier: "Soumettre mon dossier CIN",
      approve: "Valider l'artisan",
      reject: "Refuser le dossier",
      addPortfolio: "Ajouter une réalisation",
      estimateTrip: "Simulateur de Déplacement"
    },
    reviews: {
      title: "Évaluer la prestation",
      subtitle: "Votre avis aide à valoriser les artisans sérieux de Casablanca.",
      ratingLabel: "Note globale",
      commentLabel: "Commentaire détaillé sur l'intervention",
      submit: "Publier mon avis vérifié",
      criteriaQuality: "Qualité du travail",
      criteriaPunctuality: "Ponctualité & Respect des délais",
      criteriaCleanliness: "Propreté du chantier",
      criteriaQuote: "Respect du devis initial"
    },
    portfolio: {
      title: "Portfolio des Réalisations",
      addTitle: "Ajouter un chantier à votre vitrine",
      projectTitle: "Titre du chantier (ex: Rénovation salle de bain)",
      description: "Description des travaux effectués",
      category: "Métier / Spécialité",
      imageUrl: "URL ou photo du chantier",
      save: "Enregistrer la réalisation"
    },
    tripEstimator: {
      title: "Calculateur d'Itinéraire Urbain à Casablanca",
      origin: "Quartier de départ",
      destination: "Quartier de destination",
      calculate: "Calculer le trajet",
      crowDistance: "Distance à vol d'oiseau",
      drivingDistance: "Distance routière estimée (x1.32)",
      drivingDuration: "Durée moyenne dans le trafic (24 km/h)",
      suggestedCost: "Forfait déplacement recommandé"
    },
    modes: {
      title: "Mode de déplacement :",
      modeA: "Mode A : Le client se déplace (Atelier / Point de rencontre)",
      modeB: "Mode B : L'artisan se déplace chez le client",
      noTravel: "Sans déplacement (À distance)"
    },
    quoteBreakdown: {
      title: "Détail du Devis Préalable (Prix Figé)",
      labor: "Main d'œuvre",
      travel: "Frais de déplacement",
      materials: "Fournitures & Pièces",
      total: "Total à régler en espèces",
      duration: "Durée estimée"
    },
    privacyAlert: "Pour votre sécurité, l'adresse exacte du domicile reste masquée jusqu'à l'acceptation bilatérale du devis.",
    currency: "MAD",
    sedonaTab: 'Analyse Sedona',
    sedonaTitle: 'Apache Sedona — Analyse Spatiale Avancée',
    sedonaSubtitle: 'Traitement géospatial distribué en temps réel via Apache Spark',
    sedonaHeatmapTitle: 'Carte de Chaleur de la Demande',
    sedonaTravelMatrix: 'Matrice de Distances Inter-Quartiers',
    sedonaClusters: 'Clusters Spatiaux des Artisans',
    sedonaKnnTitle: 'Recherche KNN Spatiale',
    sedonaStatus: 'État du Moteur Sedona',
    sedonaHotspot: 'Point Chaud',
    sedonaNormal: 'Normal',
    sedonaLowDemand: 'Faible Demande',
    sedonaHighDemand: 'Forte Demande',
    sedonaMediumDemand: 'Demande Modérée'
  },
  ar: {
    appName: "الموقف (Lmaw9af)",
    cityBadge: "خاص بالدار البيضاء",
    tagline: "منصة الربط المباشر مع الحرفيين والمعلمين بالدار البيضاء",
    subtagline: "وداعاً للانتظار في الشارع. معلمين موثوقين، ثمن واضح، وخدمة فالمستوى.",
    nav: {
      search: "قلّب على حرايفي",
      requests: "الطلبات ديالي",
      providerSpace: "فضاء المعلم",
      adminSpace: "لوحة الإدارة",
      login: "تسجيل الدخول بـ Google",
      roleIndicator: "داخل بصفتك :"
    },
    roles: {
      client: "زبون (Client)",
      provider: "معلم / حرايفي (Prestataire)",
      admin: "مشرف الإدارة"
    },
    verificationBadge: "ملف موثوق ومفحوص من طرف الموقف",
    districts: {
      all: "جميع أحياء الدار البيضاء",
      select: "اختار الحي ديالك",
      proximityGps: "تفعيل الموقع GPS",
      gpsActive: "GPS مفعل (الدار البيضاء)"
    },
    trades: {
      all: "جميع الحرف",
      plumbing: "البلومبي (Plomberie)",
      electricity: "التريسيان (Électricité)",
      cleaning: "التنظيف والنظافة (Ménage)",
      carpentry: "النجارة والسريرات",
      painting: "الصباغة والديكور",
      locksmith: "السوارجية"
    },
    actions: {
      requestService: "طلب خدمة",
      contact: "تواصل مع المعلم وطلب دوفي",
      viewProfile: "شوف البروفيل كامل",
      acceptQuote: "الموافقة على الدوفي (تثبيت الثمن)",
      rejectQuote: "رفض / طلب تعديل الدوفي",
      markStarted: "بداية الخدمة",
      markFinished: "إنهاء الخدمة من طرف المعلم",
      confirmClosure: "تأكيد النهاية والتقييم",
      dispute: "تبليغ على مشكل أو نزاع",
      submitDossier: "إرسال بطاقة التعريف للتحقق",
      approve: "قبول المعلم",
      reject: "رفض الملف",
      addPortfolio: "إضافة عمل للواجهة",
      estimateTrip: "حساب مصاريف التنقل"
    },
    reviews: {
      title: "تقييم الخدمة",
      subtitle: "الرأي ديالك كيعاون فتشجيع الحرفيين الموثوقين بالدار البيضاء.",
      ratingLabel: "التقييم العام",
      commentLabel: "ملاحظات على الخدمة وطريقة العمل",
      submit: "نشر التقييم الموثوق",
      criteriaQuality: "جودة الخدمة",
      criteriaPunctuality: "احترام الوقت والمواعيد",
      criteriaCleanliness: "النظافة بعد الخدمة",
      criteriaQuote: "احترام الثمن المتفق عليه"
    },
    portfolio: {
      title: "معرض الأعمال والخدمات السابقة",
      addTitle: "إضافة خدمة سابقة للواجهة ديالك",
      projectTitle: "عنوان الخدمة (مثال: إصلاح حمام فالمعاريف)",
      description: "وصف الخدمة والعمل المنجز",
      category: "الحرفة أو التخصص",
      imageUrl: "رابط أو صورة الخدمة",
      save: "حفظ العمل"
    },
    tripEstimator: {
      title: "حساب مسار التنقل بالدار البيضاء",
      origin: "حي الانطلاق",
      destination: "حي الوصول",
      calculate: "حساب المسار",
      crowDistance: "المسافة المباشرة",
      drivingDistance: "مسافة الطريق المقدرة (x1.32)",
      drivingDuration: "الوقت المقدر وسط حركة السير (24 كلم/س)",
      suggestedCost: "ثمن التنقل المقترح"
    },
    modes: {
      title: "طريقة التنقل :",
      modeA: "الخيار أ : الزبون كيتنقل عند المعلم (فالمحل أو نقطة تلاقي)",
      modeB: "الخيار ب : المعلم كيتنقل حتى لعند الزبون للدار",
      noTravel: "بدون تنقل (عن بعد)"
    },
    quoteBreakdown: {
      title: "تفاصيل الدوفي المسبق (ثمن متبت ومحمي)",
      labor: "أجرة اليد العاملة (الخدمة)",
      travel: "مصاريف الديبلاصمون",
      materials: "السلعة وقطع الغيار",
      total: "المجموع المؤدى كاش",
      duration: "الوقت المقدر"
    },
    privacyAlert: "حفاظاً على السلامة والخصوصية ديالك، العنوان الدقيق كيبقى مخفي حتى يوافق الطرفين على الدوفي.",
    currency: "درهم",
    sedonaTab: 'تحليل سيدونا',
    sedonaTitle: 'أباتشي سيدونا — التحليل المكاني المتقدم',
    sedonaSubtitle: 'معالجة جغرافية مكانية موزعة في الوقت الحقيقي عبر Apache Spark',
    sedonaHeatmapTitle: 'خريطة حرارية للطلب',
    sedonaTravelMatrix: 'مصفوفة المسافات بين الأحياء',
    sedonaClusters: 'تجمعات الحرفيين المكانية',
    sedonaKnnTitle: 'البحث المكاني KNN',
    sedonaStatus: 'حالة محرك سيدونا',
    sedonaHotspot: 'نقطة ساخنة',
    sedonaNormal: 'عادي',
    sedonaLowDemand: 'طلب منخفض',
    sedonaHighDemand: 'طلب مرتفع',
    sedonaMediumDemand: 'طلب متوسط'
  }
};

