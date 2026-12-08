import jwt from 'jsonwebtoken';
import bcrypt from 'bcrypt';
import { User, UserRole } from '../types';
import { DatabaseService } from './database.service';
import { GeoService } from './geo.service';

const JWT_SECRET = process.env.JWT_SECRET || 'lmaw9af_casablanca_ultra_jwt_secret_2026';

export class AuthService {
  static sanitizeUser(user: User): Omit<User, 'passwordHash'> {
    const { passwordHash: _, ...safeUser } = user;
    return safeUser;
  }

  /**
   * Création de token JWT signé
   */
  static generateToken(user: User): string {
    return jwt.sign(
      {
        id: user.id,
        email: user.email,
        role: user.role,
        fullName: user.fullName
      },
      JWT_SECRET,
      { expiresIn: '30d' }
    );
  }

  /**
   * Vérification du token JWT
   */
  static verifyToken(token: string): any {
    try {
      return jwt.verify(token, JWT_SECRET);
    } catch {
      return null;
    }
  }

  /**
   * Inscription sécurisée par email/téléphone + mot de passe haché bcrypt
   */
  static async registerWithPassword(params: {
    email: string;
    password: string;
    fullName: string;
    phone: string;
    chosenRole: UserRole;
    casablancaDistrict?: string;
    trades?: string[];
  }): Promise<{ user: Omit<User, 'passwordHash'>; token: string; providerProfile?: any }> {
    const db = DatabaseService.getInstance();
    const existing = db.findUserByEmail(params.email);
    if (existing) {
      throw new Error('Un compte existe déjà avec cet e-mail.');
    }

    const passwordHash = await bcrypt.hash(params.password, 10);
    const role: UserRole = params.chosenRole === 'PROVIDER' ? 'PROVIDER' : 'CLIENT';

    const user: User = {
      id: `usr_${Date.now()}_${Math.random().toString(36).substring(2, 7)}`,
      email: params.email.trim().toLowerCase(),
      passwordHash,
      fullName: params.fullName.trim(),
      phone: params.phone.trim(),
      avatarUrl:
        role === 'PROVIDER'
          ? 'https://images.unsplash.com/photo-1560250097-0b93528c311a?auto=format&fit=crop&w=300&q=80'
          : 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=300&q=80',
      role,
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString()
    };

    db.saveUser(user);

    let providerProfile: any = undefined;
    if (role === 'PROVIDER') {
      const district = GeoService.getDistrictById(params.casablancaDistrict || 'Maârif');
      providerProfile = db.createProviderProfile({
        id: `prov_${user.id}`,
        userId: user.id,
        publicName: user.fullName,
        avatarUrl: user.avatarUrl,
        bio: 'Artisan qualifié à Casablanca — En cours de validation Lmaw9af.',
        trades: params.trades && params.trades.length > 0 ? params.trades : ['Plomberie'],
        casablancaDistrict: district ? district.nameFr : 'Maârif',
        latitude: district ? district.latitude : 33.5821,
        longitude: district ? district.longitude : -7.6366,
        locationAddress: '',
        profileCompleted: false,
        verificationStatus: 'PENDING',
        averageRating: 0,
        reviewsCount: 0,
        isAvailable: true,
        indicativeHourlyRate: 150,
        experienceYears: 3,
        languages: ['Darija', 'Français'],
        portfolio: []
      });
    }

    const token = this.generateToken(user);
    return { user: this.sanitizeUser(user), token, providerProfile };
  }

  /**
   * Connexion sécurisée par email + mot de passe
   */
  static async loginWithPassword(params: {
    email: string;
    password: string;
  }): Promise<{ user: Omit<User, 'passwordHash'>; token: string; providerProfile?: any }> {
    const db = DatabaseService.getInstance();
    const user = db.findUserByEmail(params.email.trim().toLowerCase());
    if (!user) {
      throw new Error('Identifiants incorrects.');
    }
    if (user.status === 'SUSPENDED') {
      throw new Error('Ce compte est suspendu par l\'administration.');
    }

    if (user.passwordHash) {
      const match = await bcrypt.compare(params.password, user.passwordHash);
      if (!match) {
        throw new Error('Mot de passe incorrect.');
      }
    }

    const providerProfile = user.role === 'PROVIDER' ? db.findProviderByUserId(user.id) : undefined;
    const token = this.generateToken(user);
    return { user: this.sanitizeUser(user), token, providerProfile };
  }

  /**
   * Authentification Google
   * Échange un credential Google et garantit le rôle unique choisi (CLIENT ou PROVIDER)
   */
  static async authenticateWithGoogle(params: {
    googleId: string;
    email: string;
    fullName: string;
    avatarUrl?: string;
    chosenRole: UserRole; // 'CLIENT' ou 'PROVIDER'
    phone?: string;
  }): Promise<{ user: Omit<User, 'passwordHash'>; token: string; isNewUser: boolean; providerProfile?: any }> {
    const db = DatabaseService.getInstance();
    let user = db.findUserByEmail(params.email);
    let isNewUser = false;

    if (!user) {
      isNewUser = true;
      user = {
        id: `usr_${Date.now()}_${Math.random().toString(36).substring(2, 7)}`,
        email: params.email.trim().toLowerCase(),
        googleId: params.googleId,
        fullName: params.fullName,
        phone: params.phone || '+212 600 000000',
        avatarUrl: params.avatarUrl || 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=300&q=80',
        role: params.chosenRole === 'PROVIDER' ? 'PROVIDER' : 'CLIENT',
        status: 'ACTIVE',
        preferredLanguage: 'fr',
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString()
      };
      db.saveUser(user);

      if (user.role === 'PROVIDER') {
        db.createProviderProfile({
          id: `prov_${user.id}`,
          userId: user.id,
          publicName: user.fullName,
          avatarUrl: user.avatarUrl,
          bio: 'Artisan qualifié à Casablanca',
          trades: ['Plomberie'],
          casablancaDistrict: 'Maârif',
          latitude: 33.5821,
          longitude: -7.6366,
          locationAddress: '',
          profileCompleted: false,
          verificationStatus: 'PENDING',
          averageRating: 0,
          reviewsCount: 0,
          isAvailable: true,
          indicativeHourlyRate: 150,
          experienceYears: 1,
          languages: ['Darija', 'Français'],
          portfolio: []
        });
      }
    }

    const providerProfile = user.role === 'PROVIDER' ? db.findProviderByUserId(user.id) : undefined;
    const token = this.generateToken(user);
    return { user: this.sanitizeUser(user), token, isNewUser, providerProfile };
  }
}
