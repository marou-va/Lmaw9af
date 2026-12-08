import express from 'express';
import http from 'http';
import cors from 'cors';
import path from 'path';
import dotenv from 'dotenv';
import { Server as SocketIOServer, Socket } from 'socket.io';
import { apiRouter } from './controllers/api.controller';
import { AuthService } from './services/auth.service';
import { DatabaseService } from './services/database.service';
import { StorageService } from './services/storage.service';
import { KafkaService } from './services/kafka.service';
import { ServiceRequest, User } from './types';

dotenv.config();

const app = express();
const server = http.createServer(app);
const port = Number(process.env.PORT) || 4000;

// Socket.IO pour le temps réel
const io = new SocketIOServer(server, {
  cors: {
    origin: '*',
    methods: ['GET', 'POST']
  }
});
const db = DatabaseService.getInstance();
const kafka = KafkaService.getInstance();
type LiveLocation = {
  userId: string;
  role: User['role'];
  latitude: number;
  longitude: number;
  updatedAt: string;
};
const requestLocations = new Map<string, Map<string, LiveLocation>>();
const sharingSockets = new Map<string, Set<string>>();

function isRequestParticipant(user: User, request: ServiceRequest): boolean {
  if (user.role === 'CLIENT') return request.clientId === user.id;
  return user.role === 'PROVIDER' &&
    db.findProviderByUserId(user.id)?.id === request.providerId;
}

function isTrackingAllowed(request: ServiceRequest): boolean {
  return request.status === 'ACCEPTED' || request.status === 'IN_PROGRESS';
}

function shareKey(requestId: string, userId: string): string {
  return `${requestId}:${userId}`;
}

function getRequestLocations(requestId: string): LiveLocation[] {
  return Array.from(requestLocations.get(requestId)?.values() ?? []);
}

function getSharingUserIds(requestId: string): string[] {
  const prefix = `${requestId}:`;
  return Array.from(sharingSockets.entries())
    .filter(([key, socketIds]) => key.startsWith(prefix) && socketIds.size > 0)
    .map(([key]) => key.slice(prefix.length));
}

function stopLocationSharing(socket: Socket): void {
  const { requestId, user } = socket.data as { requestId?: string; user?: User };
  if (!requestId || !user) return;

  const key = shareKey(requestId, user.id);
  const activeSockets = sharingSockets.get(key);
  if (!activeSockets) return;
  activeSockets.delete(socket.id);
  if (activeSockets.size > 0) return;

  sharingSockets.delete(key);
  requestLocations.get(requestId)?.delete(user.id);
  if (requestLocations.get(requestId)?.size === 0) requestLocations.delete(requestId);
  io.to(`request_${requestId}`).emit('location_sharing_state', {
    userId: user.id,
    sharing: false,
  });
}

io.use((socket, next) => {
  const token = socket.handshake.auth?.token;
  const requestId = socket.handshake.auth?.requestId;
  if (typeof token !== 'string' || typeof requestId !== 'string') {
    return next(new Error('Authentication and request ID are required.'));
  }

  const payload = AuthService.verifyToken(token);
  if (!payload?.id) return next(new Error('Invalid authentication token.'));
  const user = db.findUserById(payload.id);
  const request = db.findRequestById(requestId);
  if (!user || !request || !isRequestParticipant(user, request)) {
    return next(new Error('Access to this request is denied.'));
  }

  socket.data.requestId = requestId;
  socket.data.user = user;
  next();
});

// Middleware
app.use(cors());
app.use(express.json());

// Dossier public uploads (portfolios)
StorageService.init();
app.use('/uploads', express.static(path.join(process.cwd(), 'uploads')));

// Enregistrement des routes API
app.use('/api/v1', apiRouter);

// Health check
app.get('/health', (req, res) => {
  res.json({
    status: 'UP',
    service: 'Lmaw9af Backend API',
    city: 'Casablanca',
    timestamp: new Date().toISOString()
  });
});

// Connexion Socket.IO authentifiée et limitée aux participants de la demande.
io.on('connection', (socket) => {
  const { requestId, user } = socket.data as { requestId: string; user: User };
  const room = `request_${requestId}`;
  socket.join(room);
  const request = db.findRequestById(requestId);
  if (request && isTrackingAllowed(request)) {
    socket.emit('location_snapshot', {
      locations: getRequestLocations(requestId),
      sharingUserIds: getSharingUserIds(requestId),
    });
  }

  socket.on('location_share_start', (payload?: { latitude?: unknown; longitude?: unknown }) => {
    const activeRequest = db.findRequestById(requestId);
    if (user.role !== 'PROVIDER') {
      socket.emit('location_error', { message: 'Seul l’artisan partage sa position pendant le déplacement.' });
      return;
    }
    if (!activeRequest || !isTrackingAllowed(activeRequest)) {
      socket.emit('location_error', { message: 'Le suivi est disponible uniquement après acceptation du devis.' });
      return;
    }

    const key = shareKey(requestId, user.id);
    const activeSockets = sharingSockets.get(key) ?? new Set<string>();
    activeSockets.add(socket.id);
    sharingSockets.set(key, activeSockets);

    const latitude = Number(payload?.latitude);
    const longitude = Number(payload?.longitude);
    if (
      Number.isFinite(latitude) &&
      Number.isFinite(longitude) &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180
    ) {
      const location: LiveLocation = {
        userId: user.id,
        role: user.role,
        latitude,
        longitude,
        updatedAt: new Date().toISOString(),
      };
      const locations = requestLocations.get(requestId) ?? new Map<string, LiveLocation>();
      locations.set(user.id, location);
      requestLocations.set(requestId, locations);
      const provider = db.findProviderByUserId(user.id);
      if (provider) {
        db.updateProviderLocation(provider.id, {
          latitude,
          longitude,
          capturedAt: location.updatedAt,
        });
      }
      io.to(room).emit('live_location_update', location);
    }

    socket.emit('location_snapshot', {
      locations: getRequestLocations(requestId),
      sharingUserIds: getSharingUserIds(requestId),
    });
    io.to(room).emit('location_sharing_state', { userId: user.id, sharing: true });
  });

  socket.on('location_update', (payload: { latitude?: unknown; longitude?: unknown }) => {
    const activeRequest = db.findRequestById(requestId);
    const key = shareKey(requestId, user.id);
    if (user.role !== 'PROVIDER' || !activeRequest || !isTrackingAllowed(activeRequest) || !sharingSockets.get(key)?.has(socket.id)) {
      return;
    }

    const latitude = Number(payload?.latitude);
    const longitude = Number(payload?.longitude);
    if (
      !Number.isFinite(latitude) ||
      !Number.isFinite(longitude) ||
      latitude < -90 ||
      latitude > 90 ||
      longitude < -180 ||
      longitude > 180
    ) {
      socket.emit('location_error', { message: 'Coordonnées GPS invalides.' });
      return;
    }

    const location: LiveLocation = {
      userId: user.id,
      role: user.role,
      latitude,
      longitude,
      updatedAt: new Date().toISOString(),
    };
    const locations = requestLocations.get(requestId) ?? new Map<string, LiveLocation>();
    locations.set(user.id, location);
    requestLocations.set(requestId, locations);
    const provider = db.findProviderByUserId(user.id);
    if (provider) {
      db.updateProviderLocation(provider.id, {
        latitude,
        longitude,
        capturedAt: location.updatedAt,
      });
    }
    io.to(room).emit('live_location_update', location);
  });

  socket.on('location_share_stop', () => stopLocationSharing(socket));
  socket.on('disconnect', () => {
    stopLocationSharing(socket);
  });
});

// Liaison Kafka -> Socket.IO pour diffusion en direct des messages et devis
kafka.subscribe('lmaw9af.messages.sent', (event) => {
  const { requestId } = event.data;
  io.to(`request_${requestId}`).emit('new_message', event.data);
});

kafka.subscribe('lmaw9af.quotes.submitted', (event) => {
  const { requestId } = event.data;
  io.to(`request_${requestId}`).emit('quote_updated', event.data);
});

kafka.subscribe('lmaw9af.quotes.accepted', (event) => {
  const { requestId } = event.data;
  io.to(`request_${requestId}`).emit('quote_accepted', event.data);
});

kafka.subscribe('lmaw9af.requests.delay_declared', (event) => {
  const { requestId } = event.data;
  io.to(`request_${requestId}`).emit('delay_declared', event.data);
});

kafka.subscribe('lmaw9af.requests.tracking_ended', (event) => {
  const { requestId, reason } = event.data;
  const prefix = `${requestId}:`;
  for (const key of sharingSockets.keys()) {
    if (key.startsWith(prefix)) sharingSockets.delete(key);
  }
  requestLocations.delete(requestId);
  io.to(`request_${requestId}`).emit('location_tracking_ended', { reason });
});

kafka.subscribeExternal('lmaw9af.sedona.spatial_analysis', async (event) => {
  try {
    await db.saveSpatialAnalysis(event);
  } catch (error) {
    console.error('Could not persist Sedona spatial result:', error);
  }
});

db.initialize().then(() => {
  server.listen(port, '0.0.0.0', () => {
    console.log(`Lmaw9af API running at http://localhost:${port}`);
    console.log('Casablanca service area active; Kafka reconnects when its profile is enabled.');
  });
}).catch((error) => {
  console.error('Unable to initialize PostgreSQL:', error);
  process.exit(1);
});

process.on('SIGINT', () => { void db.close().finally(() => process.exit(0)); });
process.on('SIGTERM', () => { void db.close().finally(() => process.exit(0)); });
