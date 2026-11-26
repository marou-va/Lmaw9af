export type UserRole = 'CLIENT' | 'PROVIDER' | 'ADMIN';
export type UserStatus = 'ACTIVE' | 'SUSPENDED';

export interface User {
  id: string;
  email: string;
  googleId?: string;
  fullName: string;
  phone: string;
  avatarUrl: string;
  role: UserRole;
  status: UserStatus;
  preferredLanguage: 'fr' | 'ar';
  createdAt: string;
  updatedAt: string;
}

export type VerificationStatus = 'PENDING' | 'APPROVED' | 'REJECTED' | 'SUSPENDED';

export interface CasablancaDistrict {
  id: string;
  nameFr: string;
  nameAr: string;
  latitude: number;
  longitude: number;
  zone: 'Centre' | 'Est' | 'Ouest' | 'Sud' | 'Périphérie';
}

export interface ServiceCategory {
  id: string;
  nameFr: string;
  nameAr: string;
  iconName: string;
}

export interface ProviderProfile {
  id: string;
  userId: string;
  publicName: string;
  avatarUrl?: string;
  bio: string;
  trades: string[]; // e.g. ["plombier", "electricien"]
  casablancaDistrict: string; // e.g. "Maârif", "Derb Sultan"
  latitude: number;
  longitude: number;
  verificationStatus: VerificationStatus;
  cinNumber?: string;
  cinRectoUrl?: string;
  cinVersoUrl?: string;
  verificationNotes?: string;
  verifiedAt?: string;
  averageRating: number;
  reviewsCount: number;
  isAvailable: boolean;
  indicativeHourlyRate?: number;
  portfolio: PortfolioItem[];
}

export interface PortfolioItem {
  id: string;
  title: string;
  description: string;
  imageUrl: string;
  serviceCategory: string;
  createdAt: string;
}

export type DisplacementMode = 'MODE_A_CLIENT_MOVES' | 'MODE_B_PROVIDER_MOVES' | 'NO_TRAVEL';

export type RequestStatus = 
  | 'DRAFT_SENT'
  | 'DISCUSSION'
  | 'QUOTE_OFFERED'
  | 'ACCEPTED'
  | 'IN_PROGRESS'
  | 'COMPLETED_BY_PROVIDER'
  | 'CLOSED_BY_CLIENT'
  | 'CANCELLED'
  | 'DISPUTE';

export interface ServiceRequest {
  id: string;
  clientId: string;
  providerId: string;
  serviceCategory: string;
  title: string;
  description: string;
  photos: string[];
  displacementMode: DisplacementMode;
  casablancaDistrict: string;
  exactAddress?: string; // Visible ONLY after ACCEPTED
  latitude: number;
  longitude: number;
  status: RequestStatus;
  scheduledAt: string;
  createdAt: string;
  updatedAt: string;
  completedAt?: string;
}

export type QuoteStatus = 'OFFERED' | 'ACCEPTED' | 'REJECTED' | 'SUPERSEDED';

export interface Quote {
  id: string;
  requestId: string;
  version: number;
  laborPrice: number;     // Prix main d'œuvre en MAD
  travelPrice: number;    // Frais déplacement en MAD
  materialCost: number;   // Fournitures en MAD
  totalPrice: number;     // Somme validée
  estimatedDuration: string; // ex: "2 heures", "1 demi-journée"
  notes?: string;
  status: QuoteStatus;
  createdAt: string;
  acceptedAt?: string;
}

export interface ChatMessage {
  id: string;
  requestId: string;
  senderId: string;
  senderName: string;
  senderRole: UserRole;
  content: string;
  attachmentUrl?: string;
  isRead: boolean;
  createdAt: string;
}

export interface Review {
  id: string;
  requestId: string;
  clientId: string;
  clientName: string;
  providerId: string;
  rating: number; // 1 to 5
  comment: string;
  moderationStatus: 'APPROVED' | 'FLAGGED';
  createdAt: string;
}

export interface AdminAuditLog {
  id: string;
  adminId: string;
  adminName: string;
  action: string;
  targetId: string;
  targetType: string;
  metadata?: Record<string, any>;
  createdAt: string;
}

