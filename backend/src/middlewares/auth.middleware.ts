import { Request, Response, NextFunction } from 'express';
import { AuthService } from '../services/auth.service';
import { DatabaseService } from '../services/database.service';
import { User, UserRole } from '../types';

export interface AuthenticatedRequest extends Request {
  user?: User;
}

export function authMiddleware(req: AuthenticatedRequest, res: Response, next: NextFunction) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Authentification requise. Jeton Bearer manquant.' });
  }

  const token = authHeader.split(' ')[1];
  const payload = AuthService.verifyToken(token);

  if (!payload || !payload.id) {
    return res.status(401).json({ error: 'Jeton d\'authentification expiré ou invalide.' });
  }

  const db = DatabaseService.getInstance();
  const user = db.findUserById(payload.id);

  if (!user || user.status === 'SUSPENDED') {
    return res.status(403).json({ error: 'Compte utilisateur introuvable ou suspendu.' });
  }

  req.user = user;
  next();
}

export function roleGuard(allowedRoles: UserRole[]) {
  return (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
    if (!req.user) {
      return res.status(401).json({ error: 'Authentification requise.' });
    }

    if (!allowedRoles.includes(req.user.role)) {
      return res.status(403).json({ 
        error: `Accès refusé. Rôle requis: [${allowedRoles.join(', ')}]. Votre rôle: ${req.user.role}` 
      });
    }

    next();
  };
}

