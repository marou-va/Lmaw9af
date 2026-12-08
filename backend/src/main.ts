import express from 'express';
import http from 'http';
import cors from 'cors';
import path from 'path';
import dotenv from 'dotenv';
import { Server as SocketIOServer } from 'socket.io';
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

function isRequestParticipant(user: User, request: ServiceRequest): boolean {
  if (user.role === 'CLIENT') return request.clientId === user.id;
  return user.role === 'PROVIDER' &&
    db.findProviderByUserId(user.id)?.id === request.providerId;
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

// Socket.IO reste réservé au chat et aux notifications de demande.
io.on('connection', (socket) => {
  const { requestId } = socket.data as { requestId: string; user: User };
  socket.join(`request_${requestId}`);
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
