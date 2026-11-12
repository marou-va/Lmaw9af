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
      avatarUrl: json['avatarUrl'] ?? 'https://images.unsplash.com/photo-1534528741775-53994a69daeb',
      role: json['role'] == 'PROVIDER'
          ? UserRole.provider
          : (json['role'] == 'ADMIN' ? UserRole.admin : UserRole.client),
      preferredLanguage: json['preferredLanguage'] ?? 'fr',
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

class ProviderProfileModel {
  final String id;
  final String userId;
  final String publicName;
  final String bio;
  final List<String> trades;
  final String casablancaDistrict;
  final double latitude;
  final double longitude;
  final String verificationStatus; // 'APPROVED', 'PENDING', 'REJECTED'
  final double averageRating;
  final int reviewsCount;
  final bool isAvailable;
  final double indicativeHourlyRate;
  final double? distanceKm;
  final String? cinNumber;
  final List<PortfolioItemModel> portfolio;

  ProviderProfileModel({
    required this.id,
    required this.userId,
    required this.publicName,
    required this.bio,
    required this.trades,
    required this.casablancaDistrict,
    required this.latitude,
    required this.longitude,
    required this.verificationStatus,
    required this.averageRating,
    required this.reviewsCount,
    required this.isAvailable,
    required this.indicativeHourlyRate,
    this.distanceKm,
    this.cinNumber,
    required this.portfolio,
  });

  bool get isApproved => verificationStatus == 'APPROVED';

  factory ProviderProfileModel.fromJson(Map<String, dynamic> json) {
    return ProviderProfileModel(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      publicName: json['publicName'] ?? '',
      bio: json['bio'] ?? '',
      trades: (json['trades'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      casablancaDistrict: json['casablancaDistrict'] ?? 'Maârif',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 33.5821,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -7.6366,
      verificationStatus: json['verificationStatus'] ?? 'PENDING',
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 5.0,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
      isAvailable: json['isAvailable'] ?? true,
      indicativeHourlyRate: (json['indicativeHourlyRate'] as num?)?.toDouble() ?? 150.0,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      cinNumber: json['cinNumber'],
      portfolio: (json['portfolio'] as List<dynamic>?)
              ?.map((e) => PortfolioItemModel.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class QuoteModel {
  final String id;
  final String requestId;
  final int version;
  final double laborPrice;
  final double travelPrice;
  final double materialCost;
  final double totalPrice;
  final String estimatedDuration;
  final String notes;
  final String status; // 'OFFERED', 'ACCEPTED', 'REJECTED'

  QuoteModel({
    required this.id,
    required this.requestId,
    required this.version,
    required this.laborPrice,
    required this.travelPrice,
    required this.materialCost,
    required this.totalPrice,
    required this.estimatedDuration,
    required this.notes,
    required this.status,
  });

  factory QuoteModel.fromJson(Map<String, dynamic> json) {
    return QuoteModel(
      id: json['id'] ?? '',
      requestId: json['requestId'] ?? '',
      version: json['version'] ?? 1,
      laborPrice: (json['laborPrice'] as num?)?.toDouble() ?? 0.0,
      travelPrice: (json['travelPrice'] as num?)?.toDouble() ?? 0.0,
      materialCost: (json['materialCost'] as num?)?.toDouble() ?? 0.0,
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ?? 0.0,
      estimatedDuration: json['estimatedDuration'] ?? '1 heure',
      notes: json['notes'] ?? '',
      status: json['status'] ?? 'OFFERED',
    );
  }
}

class ServiceRequestModel {
  final String id;
  final String clientId;
  final String providerId;
  final String serviceCategory;
  final String title;
  final String description;
  final String displacementMode; // 'MODE_A_CLIENT_MOVES', 'MODE_B_PROVIDER_MOVES', 'NO_TRAVEL'
  final String casablancaDistrict;
  final String exactAddress;
  final double latitude;
  final double longitude;
  final String status;
  final String scheduledAt;
  final QuoteModel? latestQuote;

  ServiceRequestModel({
    required this.id,
    required this.clientId,
    required this.providerId,
    required this.serviceCategory,
    required this.title,
    required this.description,
    required this.displacementMode,
    required this.casablancaDistrict,
    required this.exactAddress,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.scheduledAt,
    this.latestQuote,
  });

  bool get isAddressUnlocked =>
      ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'].contains(status);

  factory ServiceRequestModel.fromJson(Map<String, dynamic> json) {
    return ServiceRequestModel(
      id: json['id'] ?? '',
      clientId: json['clientId'] ?? '',
      providerId: json['providerId'] ?? '',
      serviceCategory: json['serviceCategory'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      displacementMode: json['displacementMode'] ?? 'MODE_B_PROVIDER_MOVES',
      casablancaDistrict: json['casablancaDistrict'] ?? '',
      exactAddress: json['exactAddress'] ?? '[Adresse masquée]',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 33.5821,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -7.6366,
      status: json['status'] ?? 'DRAFT_SENT',
      scheduledAt: json['scheduledAt'] ?? '',
      latestQuote: json['latestQuote'] != null ? QuoteModel.fromJson(json['latestQuote']) : null,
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
  final String createdAt;

  ChatMessageModel({
    required this.id,
    required this.requestId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.content,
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
      createdAt: json['createdAt'] ?? '',
    );
  }
}

