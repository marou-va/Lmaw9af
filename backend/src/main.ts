import express from 'express';
import http from 'http';
import cors from 'cors';
import path from 'path';
import dotenv from 'dotenv';
import { Server as SocketIOServer } from 'socket.io';
import { apiRouter } from './controllers/api.controller';
import { StorageService } from './services/storage.service';
import { KafkaService } from './services/kafka.service';

dotenv.config();

const app = express();
const server = http.createServer(app);
const port = process.env.PORT || 4000;

// Socket.IO pour le temps réel
const io = new SocketIOServer(server, {
  cors: {
    origin: '*',
    methods: ['GET', 'POST']
  }
});

// Middleware
app.use(cors());
app.use(express.json());

// Dossier public uploads (portfolios)
StorageService.init();
app.use('/uploads', express.static(path.join(process.cwd(), 'uploads')));

// Route racine d'accueil API (évite les 404 dans le navigateur)
app.get('/', (req, res) => {
  res.json({
    status: 'ONLINE',
    service: 'Lmaw9af Backend API',
    city: 'Casablanca & Arrondissements',
    frontendUrl: 'http://localhost:3000',
    adminConsoleUrl: 'http://localhost:3000/admin',
    endpoints: {
      health: 'http://localhost:4000/health',
      districts: 'http://localhost:4000/api/v1/geo/casablanca/districts',
      providersSearch: 'http://localhost:4000/api/v1/providers/search'
    }
  });
});

// Réponse propre pour les requêtes automatiques Chrome DevTools
app.all('/.well-known*', (req, res) => {
  res.status(204).end();
});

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

// Connexion Socket.IO
io.on('connection', (socket) => {
  const requestId = socket.handshake.query.requestId as string;
  if (requestId) {
    socket.join(`request_${requestId}`);
    console.log(`[Socket.IO] Client connecté au salon: request_${requestId}`);
  }

  socket.on('disconnect', () => {
    console.log('[Socket.IO] Client déconnecté');
  });
});

// Liaison Kafka -> Socket.IO pour diffusion en direct des messages et devis
const kafka = KafkaService.getInstance();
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

server.listen(port, () => {
  console.log(`====================================================`);
  console.log(`🚀 Serveur Lmaw9af démarré sur http://localhost:${port}`);
  console.log(`📍 Ville active: Casablanca & ses arrondissements`);
  console.log(`📡 WebSocket & Kafka Streaming opérationnels`);
  console.log(`====================================================`);
});

