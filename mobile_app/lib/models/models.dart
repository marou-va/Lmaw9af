enum UserRole { client, provider, admin }

class UserModel {
  final String id;
  final String email;
  final String fullName;
  final String phone;
  final String avatarUrl;
  final UserRole role;
  final String preferredLanguage;

  UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.avatarUrl,
    required this.role,
    this.preferredLanguage = 'fr',
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? '',
      email: json['email'] ?? '',
      fullName: json['fullName'] ?? '',
      phone: json['phone'] ?? '+212 600 000000',
      avatarUrl:
          json['avatarUrl'] ??
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=300&q=80',
      role: json['role'] == 'PROVIDER'
          ? UserRole.provider
          : (json['role'] == 'ADMIN' ? UserRole.admin : UserRole.client),
      preferredLanguage: json['preferredLanguage'] ?? 'fr',
    );
  }
}

class PredefinedNeedModel {
  final String id;
  final String titleFr;
  final String titleAr;

  PredefinedNeedModel({
    required this.id,
    required this.titleFr,
    required this.titleAr,
  });

  factory PredefinedNeedModel.fromJson(Map<String, dynamic> json) {
    return PredefinedNeedModel(
      id: json['id'] ?? '',
      titleFr: json['titleFr'] ?? '',
      titleAr: json['titleAr'] ?? '',
    );
  }
}

class ServiceCategoryModel {
  final String id;
  final String nameFr;
  final String nameAr;
  final List<PredefinedNeedModel> predefinedNeeds;

  ServiceCategoryModel({
    required this.id,
    required this.nameFr,
    required this.nameAr,
    required this.predefinedNeeds,
  });

  factory ServiceCategoryModel.fromJson(Map<String, dynamic> json) {
    return ServiceCategoryModel(
      id: json['id'] ?? '',
      nameFr: json['nameFr'] ?? '',
      nameAr: json['nameAr'] ?? '',
      predefinedNeeds:
          (json['predefinedNeeds'] as List<dynamic>?)
              ?.map((e) => PredefinedNeedModel.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class CasablancaDistrictModel {
  final String id;
  final String nameFr;
  final String nameAr;
  final double latitude;
  final double longitude;
  final String zone;

  CasablancaDistrictModel({
    required this.id,
    required this.nameFr,
    required this.nameAr,
    required this.latitude,
    required this.longitude,
    required this.zone,
  });

  factory CasablancaDistrictModel.fromJson(Map<String, dynamic> json) {
    return CasablancaDistrictModel(
      id: json['id'] ?? '',
      nameFr: json['nameFr'] ?? '',
      nameAr: json['nameAr'] ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 33.5821,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -7.6366,
      zone: json['zone'] ?? 'Centre',
    );
  }
}

class PortfolioItemModel {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final String serviceCategory;

  PortfolioItemModel({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.serviceCategory,
  });

  factory PortfolioItemModel.fromJson(Map<String, dynamic> json) {
    return PortfolioItemModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
      serviceCategory: json['serviceCategory'] ?? '',
    );
  }
}

class DrivingEstimateModel {
  final double drivingDistanceKm;
  final int durationMinutes;

  DrivingEstimateModel({
    required this.drivingDistanceKm,
    required this.durationMinutes,
  });

  factory DrivingEstimateModel.fromJson(Map<String, dynamic> json) {
    return DrivingEstimateModel(
      drivingDistanceKm: (json['drivingDistanceKm'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 10,
    );
  }
}

class ProviderProfileModel {
  final String id;
  final String userId;
  final String publicName;
  final String avatarUrl;
  final String bio;
  final List<String> trades;
  final String casablancaDistrict;
  final double latitude;
  final double longitude;
  final String? locationAddress;
  final bool profileCompleted;
  final String
  verificationStatus; // 'APPROVED', 'PENDING', 'REJECTED', 'SUSPENDED'
  final String? verificationNotes;
  final double averageRating;
  final int reviewsCount;
  final bool isAvailable;
  final double indicativeHourlyRate;
  final int experienceYears;
  final List<String> languages;
  final double? distanceKm;
  final DrivingEstimateModel? drivingEstimate;
  final int openRequestsCount;
  final int closedRequestsCount;
  final String? cinNumber;
  final String? cinRectoUrl;
  final String? cinVersoUrl;
  final List<PortfolioItemModel> portfolio;

  ProviderProfileModel({
    required this.id,
    required this.userId,
    required this.publicName,
    required this.avatarUrl,
    required this.bio,
    required this.trades,
    required this.casablancaDistrict,
    required this.latitude,
    required this.longitude,
    this.locationAddress,
    this.profileCompleted = true,
    required this.verificationStatus,
    this.verificationNotes,
    required this.averageRating,
    required this.reviewsCount,
    required this.isAvailable,
    required this.indicativeHourlyRate,
    this.experienceYears = 1,
    this.languages = const ['Darija', 'Français'],
    this.distanceKm,
    this.drivingEstimate,
    this.openRequestsCount = 0,
    this.closedRequestsCount = 0,
    this.cinNumber,
    this.cinRectoUrl,
    this.cinVersoUrl,
    required this.portfolio,
  });

  bool get isApproved => verificationStatus == 'APPROVED';

  factory ProviderProfileModel.fromJson(Map<String, dynamic> json) {
    return ProviderProfileModel(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      publicName: json['publicName'] ?? '',
      avatarUrl:
          json['avatarUrl'] ??
          'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=300&q=80',
      bio: json['bio'] ?? '',
      trades:
          (json['trades'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      casablancaDistrict: json['casablancaDistrict'] ?? 'Maârif',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 33.5821,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -7.6366,
      locationAddress: json['locationAddress']?.toString(),
      profileCompleted: json['profileCompleted'] as bool? ?? true,
      verificationStatus: json['verificationStatus'] ?? 'PENDING',
      verificationNotes: json['verificationNotes'],
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
      isAvailable: json['isAvailable'] ?? true,
      indicativeHourlyRate:
          (json['indicativeHourlyRate'] as num?)?.toDouble() ?? 150.0,
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 1,
      languages:
          (json['languages'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          ['Darija', 'Français'],
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      drivingEstimate: json['drivingEstimate'] != null
          ? DrivingEstimateModel.fromJson(json['drivingEstimate'])
          : null,
      openRequestsCount: (json['openRequestsCount'] as num?)?.toInt() ?? 0,
      closedRequestsCount: (json['closedRequestsCount'] as num?)?.toInt() ?? 0,
      cinNumber: json['cinNumber'],
      cinRectoUrl: json['cinRectoUrl'],
      cinVersoUrl: json['cinVersoUrl'],
      portfolio:
          (json['portfolio'] as List<dynamic>?)
              ?.map((e) => PortfolioItemModel.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class MaterialItemModel {
  final String id;
  final String name;
  final int quantity;
  final double unitPrice;
  final double total;
  final String receiptNote;

  MaterialItemModel({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    this.receiptNote = '',
  });

  factory MaterialItemModel.fromJson(Map<String, dynamic> json) {
    return MaterialItemModel(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0.0,
      total: (json['total'] as num?)?.toDouble() ?? 0.0,
      receiptNote: json['receiptNote'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'total': total,
    'receiptNote': receiptNote,
  };
}

class QuoteModel {
  final String id;
  final String requestId;
  final int version;
  final double laborPrice;
  final double travelPrice;
  final double materialCost;
  final List<MaterialItemModel> materialItems;
  final String materialJustification;
  final double totalPrice;
  final String estimatedDuration;
  final int estimatedTravelMinutes;
  final bool travelPriceRecommended;
  final bool estimatedTravelMinutesRecommended;
  final bool estimatedDurationRecommended;
  final String notes;
  final String status; // 'OFFERED', 'ACCEPTED', 'REJECTED'

  QuoteModel({
    required this.id,
    required this.requestId,
    required this.version,
    required this.laborPrice,
    required this.travelPrice,
    required this.materialCost,
    this.materialItems = const [],
    this.materialJustification = '',
    required this.totalPrice,
    required this.estimatedDuration,
    this.estimatedTravelMinutes = 0,
    this.travelPriceRecommended = false,
    this.estimatedTravelMinutesRecommended = false,
    this.estimatedDurationRecommended = false,
    required this.notes,
    required this.status,
  });

  factory QuoteModel.fromJson(Map<String, dynamic> json) {
    return QuoteModel(
      id: json['id'] ?? '',
      requestId: json['requestId'] ?? '',
      version: (json['version'] as num?)?.toInt() ?? 1,
      laborPrice: (json['laborPrice'] as num?)?.toDouble() ?? 0.0,
      travelPrice: (json['travelPrice'] as num?)?.toDouble() ?? 0.0,
      materialCost: (json['materialCost'] as num?)?.toDouble() ?? 0.0,
      materialItems:
          (json['materialItems'] as List<dynamic>?)
              ?.map((e) => MaterialItemModel.fromJson(e))
              .toList() ??
          [],
      materialJustification: json['materialJustification'] ?? '',
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ?? 0.0,
      estimatedDuration: json['estimatedDuration'] ?? '1 heure',
      estimatedTravelMinutes:
          (json['estimatedTravelMinutes'] as num?)?.toInt() ?? 0,
      travelPriceRecommended: json['travelPriceRecommended'] == true,
      estimatedTravelMinutesRecommended:
          json['estimatedTravelMinutesRecommended'] == true,
      estimatedDurationRecommended:
          json['estimatedDurationRecommended'] == true,
      notes: json['notes'] ?? '',
      status: json['status'] ?? 'OFFERED',
    );
  }
}

class DelayDeclarationModel {
  final int delayMinutes;
  final String reason;
  final String declaredAt;
  final String declaredBy;

  DelayDeclarationModel({
    required this.delayMinutes,
    required this.reason,
    required this.declaredAt,
    required this.declaredBy,
  });

  factory DelayDeclarationModel.fromJson(Map<String, dynamic> json) {
    return DelayDeclarationModel(
      delayMinutes: (json['delayMinutes'] as num?)?.toInt() ?? 15,
      reason: json['reason'] ?? '',
      declaredAt: json['declaredAt'] ?? '',
      declaredBy: json['declaredBy'] ?? '',
    );
  }
}

class TravelOutcomeModel {
  final double actualTravelPrice;
  final int actualTravelMinutes;
  final String reportedAt;

  const TravelOutcomeModel({
    required this.actualTravelPrice,
    required this.actualTravelMinutes,
    required this.reportedAt,
  });

  factory TravelOutcomeModel.fromJson(Map<String, dynamic> json) {
    return TravelOutcomeModel(
      actualTravelPrice: (json['actualTravelPrice'] as num?)?.toDouble() ?? 0,
      actualTravelMinutes: (json['actualTravelMinutes'] as num?)?.toInt() ?? 0,
      reportedAt: json['reportedAt'] ?? '',
    );
  }
}

class LiveLocationModel {
  final String userId;
  final String role;
  final double latitude;
  final double longitude;
  final String updatedAt;

  const LiveLocationModel({
    required this.userId,
    required this.role,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
  });

  factory LiveLocationModel.fromJson(Map<String, dynamic> json) {
    return LiveLocationModel(
      userId: json['userId'] ?? '',
      role: json['role'] ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      updatedAt: json['updatedAt'] ?? '',
    );
  }
}

class TripEstimateModel {
  final double crowDistanceKm;
  final double drivingDistanceKm;
  final int durationMinutes;
  final double suggestedTravelCostMad;
  final String? recommendedWorkDuration;
  final List<List<double>> routePoints;

  const TripEstimateModel({
    required this.crowDistanceKm,
    required this.drivingDistanceKm,
    required this.durationMinutes,
    required this.suggestedTravelCostMad,
    this.recommendedWorkDuration,
    this.routePoints = const [],
  });

  factory TripEstimateModel.fromJson(Map<String, dynamic> json) {
    return TripEstimateModel(
      crowDistanceKm: (json['crowDistanceKm'] as num?)?.toDouble() ?? 0.0,
      drivingDistanceKm: (json['drivingDistanceKm'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      suggestedTravelCostMad:
          (json['suggestedTravelCostMad'] as num?)?.toDouble() ?? 0.0,
      recommendedWorkDuration: json['recommendedWorkDuration']?.toString(),
      routePoints: (json['routePoints'] as List<dynamic>?)
              ?.whereType<List<dynamic>>()
              .where(
                (point) =>
                    point.length >= 2 &&
                    point[0] is num &&
                    point[1] is num,
              )
              .map(
                (point) => [
                  (point[0] as num).toDouble(),
                  (point[1] as num).toDouble(),
                ],
              )
              .toList() ??
          const [],
    );
  }
}

class ServiceRequestModel {
  final String id;
  final String clientId;
  final String providerId;
  final String? providerName;
  final String? providerAvatarUrl;
  final String? clientName;
  final String serviceCategory;
  final String title;
  final String description;
  final String materialsNeeded;
  final List<String> photos;
  final String urgency;
  final String
  displacementMode; // 'MODE_A_CLIENT_MOVES', 'MODE_B_PROVIDER_MOVES', 'NO_TRAVEL'
  final String casablancaDistrict;
  final String incidentAddress;
  final double latitude;
  final double longitude;
  final String status;
  final DelayDeclarationModel? delayInfo;
  final TravelOutcomeModel? travelOutcome;
  final TripEstimateModel? tripEstimate;
  final String scheduledAt;
  final String createdAt;
  final String updatedAt;
  final String? completedAt;
  final String? closedAt;
  final QuoteModel? latestQuote;

  ServiceRequestModel({
    required this.id,
    required this.clientId,
    required this.providerId,
    this.providerName,
    this.providerAvatarUrl,
    this.clientName,
    required this.serviceCategory,
    required this.title,
    required this.description,
    this.materialsNeeded = '',
    this.photos = const [],
    this.urgency = 'THIS_WEEK',
    required this.displacementMode,
    required this.casablancaDistrict,
    this.incidentAddress = '',
    required this.latitude,
    required this.longitude,
    required this.status,
    this.delayInfo,
    this.travelOutcome,
    this.tripEstimate,
    required this.scheduledAt,
    this.createdAt = '',
    this.updatedAt = '',
    this.completedAt,
    this.closedAt,
    this.latestQuote,
  });

  bool get isClosed => ['CLOSED_BY_CLIENT', 'CANCELLED', 'DISPUTE'].contains(status);

  bool get isAddressUnlocked => [
    'ACCEPTED',
    'IN_PROGRESS',
    'COMPLETED_BY_PROVIDER',
    'CLOSED_BY_CLIENT',
  ].contains(status) || incidentAddress.isNotEmpty;

  String get exactAddress => incidentAddress;

  String? get closingDate => closedAt ?? completedAt;

  factory ServiceRequestModel.fromJson(Map<String, dynamic> json) {
    return ServiceRequestModel(
      id: json['id'] ?? '',
      clientId: json['clientId'] ?? '',
      providerId: json['providerId'] ?? '',
      providerName: json['providerName'],
      providerAvatarUrl: json['providerAvatarUrl'],
      clientName: json['clientName'],
      serviceCategory: json['serviceCategory'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      materialsNeeded: json['materialsNeeded']?.toString() ?? '',
      photos:
          (json['photos'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList() ??
          const [],
      urgency: json['urgency'] ?? 'THIS_WEEK',
      displacementMode: json['displacementMode'] ?? 'MODE_B_PROVIDER_MOVES',
      casablancaDistrict: json['casablancaDistrict'] ?? '',
      incidentAddress: json['incidentAddress']?.toString() ??
          (((json['exactAddress']?.toString() ?? '').startsWith('['))
              ? ''
              : json['exactAddress']?.toString() ?? ''),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 33.5821,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -7.6366,
      status: json['status'] ?? 'DRAFT_SENT',
      delayInfo: json['delayInfo'] != null
          ? DelayDeclarationModel.fromJson(json['delayInfo'])
          : null,
      travelOutcome: json['travelOutcome'] != null
          ? TravelOutcomeModel.fromJson(json['travelOutcome'])
          : null,
      tripEstimate: json['tripEstimate'] != null
          ? TripEstimateModel.fromJson(json['tripEstimate'])
          : null,
      scheduledAt: json['scheduledAt'] ?? '',
      createdAt: json['createdAt'] ?? '',
      updatedAt: json['updatedAt'] ?? '',
      completedAt: json['completedAt'],
      closedAt: json['closedAt'],
      latestQuote: json['latestQuote'] != null
          ? QuoteModel.fromJson(json['latestQuote'])
          : null,
    );
  }
}

class ChatMessageModel {
  final String id;
  final String requestId;
  final String senderId;
  final String senderName;
  final String senderRole;
  final String content;
  final String? attachmentUrl;
  final String createdAt;

  ChatMessageModel({
    required this.id,
    required this.requestId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.content,
    this.attachmentUrl,
    required this.createdAt,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id'] ?? '',
      requestId: json['requestId'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? '',
      senderRole: json['senderRole'] ?? 'CLIENT',
      content: json['content'] ?? '',
      attachmentUrl: json['attachmentUrl'],
      createdAt: json['createdAt'] ?? '',
    );
  }
}

class ReviewModel {
  final String id;
  final String clientName;
  final int rating;
  final String comment;
  final String createdAt;

  ReviewModel({
    required this.id,
    required this.clientName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    return ReviewModel(
      id: json['id'] ?? '',
      clientName: json['clientName'] ?? 'Client',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment'] ?? '',
      createdAt: json['createdAt'] ?? '',
    );
  }
}
