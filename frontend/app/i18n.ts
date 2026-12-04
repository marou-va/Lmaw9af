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
      markStarted: "Démarrer la prestation",
      markFinished: "Marquer comme terminé",
      confirmClosure: "Confirmer la fin & Noter",
      dispute: "Signaler un litige / incident",
      submitDossier: "Soumettre mon dossier CIN",
      approve: "Valider l'artisan",
      reject: "Refuser le dossier"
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
    currency: "MAD"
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
      markStarted: "بداية الخدمة",
      markFinished: "إنهاء الخدمة من طرف المعلم",
      confirmClosure: "تأكيد النهاية والتقييم",
      dispute: "تبليغ على مشكل أو نزاع",
      submitDossier: "إرسال بطاقة التعريف للتحقق",
      approve: "قبول المعلم",
      reject: "رفض الملف"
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
    currency: "درهم"
  }
};

