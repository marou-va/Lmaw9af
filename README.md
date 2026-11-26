# Lmaw9af (الموقف) — Plateforme de Mise en Relation d'Artisans à Casablanca

Plateforme marocaine de mise en relation directe entre clients et artisans / prestataires de proximité, conçue selon le cahier des charges fonctionnel et technique.

---

## 🌟 Caractéristiques & Choix d'Implémentation Validés

1. **Zone Pilote Exclusive :** **Grand Casablanca** et ses 16 arrondissements & quartiers majeurs (Maârif, Bourgogne, Gauthier, Anfa, Ain Diab, Derb Sultan, Hay Hassani, Sidi Maârouf, Oulfa, Roches Noires, Belvédère, Ain Sebaâ, Sidi Moumen, etc.).
2. **Event Streaming Apache Kafka :** Découplage asynchrone pour les événements vitaux (`lmaw9af.requests.created`, `lmaw9af.quotes.submitted`, `lmaw9af.quotes.accepted`, `lmaw9af.messages.sent`, `lmaw9af.providers.verified`).
3. **Authentification Google & Rôle Unique :** Inscription avec choix unique et immuable du rôle : soit **Client**, soit **Prestataire / Artisan** (sécurité et étanchéité des responsabilités).
4. **Bilingue Intégral :** Français & Arabe marocain / Darija (avec bascule automatique du sens de lecture LTR / RTL).
5. **Transparence Tarifaire & Devis Figé :** Calcul vérifié serveur : `Total = Main d'œuvre + Déplacement + Matériel`.
6. **Confidentialité & Protection de la Vie Privée (Loi CNDP 09-08) :** L'adresse exacte du domicile reste rigoureusement masquée tant que les deux parties n'ont pas validé le devis.
7. **Deux Modes de Déplacement :** Mode A (Le client se déplace) ou Mode B (L'artisan se déplace à domicile) ou Sans déplacement.
8. **Stockage S3 :** Fichiers portfolio publics et coffre-fort privé pour les pièces d'identité CIN avec URLs signées temporaires.

---

## 🏗️ Architecture du Projet

```
Lmaw9af/
├── backend/                  # API NestJS / Express + TypeScript
│   ├── src/
│   │   ├── controllers/      # Routes REST API
│   │   ├── services/         # Kafka, Geo/Casablanca, S3 Storage, Auth, DB
│   │   ├── middlewares/      # Auth JWT & Role Guards (CLIENT, PROVIDER, ADMIN)
│   │   ├── types/            # Interfaces de données TypeScript
│   │   └── main.ts           # Point d'entrée HTTP + WebSockets Socket.IO
│   ├── Dockerfile
│   └── package.json
│
├── frontend/                 # Application Web Next.js 14 / React + Tailwind CSS
│   ├── app/
│   │   ├── page.tsx          # Interface interactive (Explorer, Devis, Chat, Espace Artisan, Admin)
│   │   ├── i18n.ts           # Dictionnaire bilingue FR / AR (RTL)
│   │   ├── layout.tsx
│   │   └── globals.css
│   ├── Dockerfile
│   └── package.json
│
├── docs/                     # Documentation complète des Livrables 1 à 16
│   ├── LIVRABLES_1_A_4.md    # Cadrage produit, personas, stories Gherkin, matrice MVP
│   └── LIVRABLES_5_A_16.md   # Architecture, PostGIS, Kafka, API REST, CNDP
│
└── docker-compose.yml        # Stack complète (Postgres/PostGIS, Kafka, MinIO S3, Backend, Frontend)
```

---

## 🚀 Démarrage Rapide

### 1. En local (déjà configuré et en cours d'exécution) :
- **Application Mobile Flutter :** `cd mobile_app && flutter run -d chrome` (ou `windows` / émulateur Android)
- **Console d'Administration Web :** [http://localhost:3000/admin](http://localhost:3000/admin)
- **Portail Public Web :** [http://localhost:3000](http://localhost:3000)
- **Backend API (PostGIS & Kafka) :** [http://localhost:4000](http://localhost:4000)
- **Vérification d'état :** `curl http://localhost:4000/health`

### 2. Avec Docker Compose :
```bash
docker compose up -d
```
