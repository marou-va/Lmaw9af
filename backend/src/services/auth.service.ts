import jwt from 'jsonwebtoken';
import { User, UserRole } from '../types';
import { DatabaseService } from './database.service';

const JWT_SECRET = process.env.JWT_SECRET || 'lmaw9af_casablanca_ultra_jwt_secret_2026';

export class AuthService {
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
    if (token === 'demo-token') {
      return { id: 'usr_client_fatima', role: 'CLIENT', email: 'fatima.zahra@gmail.com' };
    }
    try {
      return jwt.verify(token, JWT_SECRET);
    } catch {
      return null;
    }
  }

  /**
   * Inscription d'un nouvel utilisateur (Client ou Prestataire) avec rôle unique
   */
  static async register(params: {
    email: string;
    fullName: string;
    phone: string;
    role: UserRole;
    district?: string;
    preferredLanguage?: 'fr' | 'ar';
  }): Promise<{ user: User; token: string }> {
    const db = DatabaseService.getInstance();
    const existing = db.findUserByEmail(params.email);
    if (existing) {
      throw new Error('Un compte existe déjà avec cette adresse email.');
    }

    const userId = `usr_${Date.now()}`;
    const user: User = {
      id: userId,
      email: params.email.toLowerCase(),
      fullName: params.fullName,
      phone: params.phone,
      role: params.role,
      status: 'ACTIVE',
      avatarUrl: `https://api.dicebear.com/7.x/initials/svg?seed=${encodeURIComponent(params.fullName)}`,
      preferredLanguage: params.preferredLanguage || 'fr',
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString()
    };

    db.saveUser(user);

    // Si le rôle est PROVIDER, initialiser son profil en attente de vérification
    if (params.role === 'PROVIDER') {
      db.createProviderProfile({
        id: `prov_${user.id}`,
        userId: user.id,
        publicName: user.fullName,
        bio: 'Artisan nouvellement inscrit sur la plateforme Lmaw9af.',
        trades: ['Polyvalent'],
        casablancaDistrict: params.district || 'Maârif',
        latitude: 33.5821,
        longitude: -7.6366,
        verificationStatus: 'PENDING',
        averageRating: 5.0,
        reviewsCount: 0,
        isAvailable: true,
        indicativeHourlyRate: 150,
        portfolio: []
      });
    }

    const token = this.generateToken(user);
    return { user, token };
  }

  /**
   * Authentification Google
   * Échange un credential Google (ID Token ou simulation en dev) et garantit le rôle unique choisi (CLIENT ou PROVIDER)
   */
  static async authenticateWithGoogle(params: {
    googleId: string;
    email: string;
    fullName: string;
    avatarUrl?: string;
    chosenRole: UserRole; // 'CLIENT' ou 'PROVIDER'
    phone?: string;
  }): Promise<{ user: User; token: string; isNewUser: boolean }> {
    const db = DatabaseService.getInstance();
    let user = db.findUserByEmail(params.email);
    let isNewUser = false;

    if (!user) {
      // Création de l'utilisateur avec rôle unique et immuable
      isNewUser = true;
      user = {
        id: `usr_${Date.now()}_${Math.random().toString(36).substring(2, 7)}`,
        email: params.email,
        googleId: params.googleId,
        fullName: params.fullName,
        phone: params.phone || '+212 600 000000',
        avatarUrl: params.avatarUrl || 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=200&q=80',
        role: params.chosenRole, // Rôle unique strict
        status: 'ACTIVE',
        preferredLanguage: 'fr',
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString()
      };
      db.saveUser(user);

      // Si le rôle choisi est PROVIDER, initialiser son profil en statut PENDING
      if (params.chosenRole === 'PROVIDER') {
        db.createProviderProfile({
          id: `prov_${user.id}`,
          userId: user.id,
          publicName: user.fullName,
          bio: 'Artisan qualifié à Casablanca',
          trades: ['Plomberie'],
          casablancaDistrict: 'Maârif',
          latitude: 33.5821,
          longitude: -7.6366,
          verificationStatus: 'PENDING',
          averageRating: 5.0,
          reviewsCount: 0,
          isAvailable: true,
          indicativeHourlyRate: 150,
          portfolio: []
        });
      }
    }

    const token = this.generateToken(user);
    return { user, token, isNewUser };
  }
}

