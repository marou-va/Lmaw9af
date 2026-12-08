export type UserRole = 'CLIENT' | 'PROVIDER' | 'ADMIN';
export type UserStatus = 'ACTIVE' | 'SUSPENDED';

export interface User {
  id: string;
  email: string;
  passwordHash?: string;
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

export interface PredefinedNeed {
  id: string;
  titleFr: string;
  titleAr: string;
}

export interface ServiceCategory {
  id: string;
  nameFr: string;
  nameAr: string;
  predefinedNeeds: PredefinedNeed[];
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
  locationAddress?: string;
  profileCompleted?: boolean;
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
  experienceYears?: number;
  languages?: string[];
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
export type RequestUrgency = 'FLEXIBLE' | 'THIS_WEEK' | 'WITHIN_48H' | 'EMERGENCY';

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

export interface DelayDeclaration {
  delayMinutes: number;
  reason: string;
  declaredAt: string;
  declaredBy: string;
}

export interface ServiceRequest {
  id: string;
  clientId: string;
  providerId: string;
  serviceCategory: string;
  title: string;
  description: string;
  materialsNeeded?: string;
  photos: string[];
  urgency?: RequestUrgency;
  displacementMode: DisplacementMode;
  casablancaDistrict: string;
  incidentAddress?: string; // Address/label of the chosen intervention point
  exactAddress?: string; // Legacy requests only
  latitude: number;
  longitude: number;
  status: RequestStatus;
  delayInfo?: DelayDeclaration;
  scheduledAt: string;
  createdAt: string;
  updatedAt: string;
  completedAt?: string;
  closedAt?: string;
  disputeReason?: string;
  travelOutcome?: TravelOutcome;
}

export interface TripEstimate {
  crowDistanceKm: number;
  drivingDistanceKm: number;
  durationMinutes: number;
  suggestedTravelCostMad: number;
  recommendedWorkDuration?: string;
  routePoints?: Array<[latitude: number, longitude: number]>;
  routeSource?: 'OPENSTREETMAP' | 'ESTIMATE';
}

export type QuoteStatus = 'OFFERED' | 'ACCEPTED' | 'REJECTED' | 'SUPERSEDED';

export interface MaterialItem {
  id: string;
  name: string;
  quantity: number;
  unitPrice: number;
  total: number;
  receiptNote?: string;
}

export interface Quote {
  id: string;
  requestId: string;
  version: number;
  laborPrice: number;     // Prix main d'œuvre en MAD
  travelPrice: number;    // Frais déplacement en MAD
  materialCost: number;   // Fournitures en MAD
  materialItems?: MaterialItem[]; // Détail justifié des achats
  materialJustification?: string; // Explication / référence facture
  totalPrice: number;     // Somme validée
  estimatedDuration: string; // ex: "2 heures", "1 demi-journée"
  estimatedTravelMinutes?: number;
  travelPriceRecommended?: boolean;
  estimatedTravelMinutesRecommended?: boolean;
  estimatedDurationRecommended?: boolean;
  notes?: string;
  status: QuoteStatus;
  createdAt: string;
  acceptedAt?: string;
}

export interface TravelOutcome {
  actualTravelPrice: number;
  actualTravelMinutes: number;
  reportedBy: string;
  reportedAt: string;
}

export interface ChatMessage {
  id: string;
  requestId: string;
  senderId: string;
  senderName: string;
  senderRole: UserRole | 'SYSTEM';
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

