# Lmaw9af (الموقف) — Livrables de Cadrage Fonctionnel & Produit (Phases 1 à 4)

---

## 1. Résumé Exécutif, Problème, Proposition de Valeur & Hypothèses

### 1.1 Contexte et Problème
Au Maroc, le « Maw9af » traditionnel désigne le lieu public (carrefour, place, abords de quincailleries) où des artisans et journaliers (plombiers, électriciens, peintres, maçons, femmes et hommes de ménage) attendent physiquement que des clients viennent les solliciter.

Ce mode de fonctionnement historique présente des dysfonctionnements critiques pour les deux parties :

| Dimension | Problème Côté Client | Problème Côté Artisan / Prestataire |
| :--- | :--- | :--- |
| **Sécurité & Confiance** | Risque d'introduire un inconnu non identifié chez soi ; aucune traçabilité en cas de vol, malfaçon ou dégât. | Vulnérabilité sur la voie publique, précarité sociale, dégradation de l'image du métier. |
| **Transparence Tarifaire** | Asymétrie d'information, surfacturation à la tête du client, surprise sur les frais de déplacement une fois l'artisan sur place. | Négociations agressives sur le pas de la porte, risque de non-paiement ou travail non rémunéré. |
| **Efficacité & Proximité** | Perte de temps à se déplacer au Maw9af physique ou à chercher dans un répertoire téléphonique obsolète. | Journées entières passées sans mission ; dépendance exclusive à un bouche-à-oreille très restreint. |
| **Valorisation des Compétences** | Difficulté à juger de la compétence réelle de l'artisan avant qu'il ne commence le chantier. | Incapacité à valoriser ses chantiers passés, ses diplômes ou certifications professionnelles. |

### 1.2 Proposition de Valeur

* **Pour les Clients :**
  1. **Confiance certifiée :** Seuls les prestataires dont l'identité et les justificatifs ont été validés par l'administration Lmaw9af sont visibles.
  2. **Clarté totale du coût :** Fixation préalable du devis (Prix du travail + Frais de déplacement éventuels) avec acceptation formelle des deux parties avant toute intervention.
  3. **Respect de la vie privée :** L'adresse exacte et la géolocalisation précise restent masquées tant que les deux parties n'ont pas validé le devis.
  4. **Recours et clôture maîtrisée :** Le client valide la fin de la prestation et attribue une note/avis uniquement sur mission achevée.

* **Pour les Prestataires :**
  1. **Dignité et confort de travail :** Remplacement de l'attente sur la voie publique par une vitrine numérique accessible 24/7 sur smartphone.
  2. **Protection contre les abus :** Règles strictes de déplacement, devis figé et traçabilité des échanges en cas de litige.
  3. **Portfolio visuel valorisant :** Possibilité de présenter des photos de réalisations concrètes (avant/après carrelage, plomberie, peinture, installation électrique).

### 1.3 Hypothèses Clés à Valider sur le Marché Marocain

1. **Hypothèse Numérique & Ergonomie (UX) :** Les artisans, souvent habitués aux échanges vocaux (WhatsApp) et à la Darija, adopteront l'application si l'interface est ultra-visuelle, simplifiée, disponible en arabe/darija et français.
2. **Hypothèse de Confiance :** Le badge « Profil vérifié par Lmaw9af » (basé sur la vérification d'une pièce d'identité officielle CIN et d'un appel téléphonique de validation) rassure suffisamment les ménages marocains pour franchir le pas.
3. **Hypothèse Déplacement / Devis :** Les clients acceptent de payer un forfait déplacement transparent si l'artisan vient à domicile, ou préfèrent choisir l'option « Le client se déplace » pour faire des économies.
4. **Hypothèse Monétaire (MVP Cash) :** Le modèle de règlement direct de la main à la main (espèces / virement instantané) à la fin de la prestation est la clé pour éliminer toute friction d'adoption au démarrage au Maroc, en attendant l'intégration future du paiement électronique.

---

## 2. Personas, Parcours Utilisateur & User Stories

### 2.1 Personas Détaillés

#### Persona 1 : Le Client — Fatima Zahra, 34 ans, Casablanca (Quartier Bourgogne)
* **Profil :** Cadre supérieure dans une entreprise tech, mère d'un enfant, planning chargé.
* **Besoin :** Fuite sous l'évier un samedi matin + recherche d'une aide ménagère de confiance une fois par semaine.
* **Frustrations :** Ne fait pas confiance aux numéros gribouillés sur les poteaux, peur des arnaques et du manque de ponctualité.
* **Comportement tech :** Utilise son smartphone en français/arabe, adepte des livraisons à domicile, veut tout régler en quelques taps.

#### Persona 2 : Le Prestataire — Si Brahim, 46 ans, Casablanca (Derb Sultan)
* **Profil :** Plombier-électricien qualifié avec 18 ans de métier, artisan sérieux et soigné.
* **Besoin :** Stabiliser ses revenus sans devoir passer 3 heures par jour au rond-point du Maw9af à attendre des clients aléatoires.
* **Frustrations :** Clients qui refusent de payer le déplacement après 45 minutes de trajet dans les bouchons ; marchandage excessif.
* **Comportement tech :** Smartphone Android standard, utilisation intensive des messages vocaux WhatsApp, lit l'arabe couramment, français basique.

#### Persona 3 : L'Administrateur / Opérateur — Mehdi, 27 ans, Rabat (Siège Opérations)
* **Profil :** Opérateur support et conformité chez Lmaw9af.
* **Besoin :** Traiter rapidement la file d'attente d'inscriptions prestataires, s'assurer de la validité des CIN, modérer les signalements.
* **Frustrations :** Photos de mauvaise qualité téléversées, descriptions inappropriées, conflits clients/artisans de mauvaise foi.

---

### 2.2 Parcours Utilisateur (User Journeys)

```mermaid
journey
    title Parcours Nominal d'une Prestation Lmaw9af
    section Recherche & Contact
      Client ouvre l'app et géolocalise ou choisit son quartier: 5: Client
      Client filtre par métier (ex: Plomberie) et distance: 5: Client
      Client consulte les profils vérifiés et portfolios: 5: Client
      Client crée une demande avec description et créneau: 4: Client
    section Négociation & Devis
      Artisan reçoit la notification et examine le besoin: 5: Artisan
      Échange par chat / clarification du besoin: 4: Client, Artisan
      Artisan soumet un devis (Travail + Déplacement): 5: Artisan
      Client accepte le devis figeant les conditions: 5: Client
      L'adresse exacte et coordonnées précises sont débloquées: 5: Client, Artisan
    section Exécution & Finition
      Artisan arrive et démarre (Statut 'En cours'): 4: Artisan
      Artisan termine le chantier (Statut 'Terminé par prestataire'): 5: Artisan
      Client contrôle le travail et clôture la mission: 5: Client
      Paiement direct en espèces de la main à la main: 5: Client, Artisan
      Client publie un avis et note le prestataire: 5: Client
```

---

### 2.3 User Stories & Critères d'Acceptation (Format Gherkin)

#### Épique 1 : Authentification & Profils

* **US-01 (Client/Artisan) : Inscription par numéro de téléphone marocain (+212)**
  * *En tant que* nouvel utilisateur, *je veux* m'inscrire via mon numéro de téléphone et un code OTP SMS *afin d'*accéder rapidement au service sans mot de passe complexe.
  * **Critères d'acceptation :**
    * *Étant donné* un numéro mobile valide marocain (06 ou 07), *quand* je demande le code, *alors* un OTP à 6 chiffres est envoyé sous 30 secondes.
    * *Étant donné* une saisie erronée de plus de 3 fois, *alors* le compte est temporairement bloqué pendant 15 minutes (sécurité anti-bruteforce).

* **US-02 (Artisan) : Soumission du dossier de validation**
  * *En tant qu'*artisan, *je veux* renseigner mes métiers, ma zone d'intervention, mes photos de réalisations et téléverser ma CIN *afin de* soumettre mon profil à validation.
  * **Critères d'acceptation :**
    * *Étant donné* un profil en statut `EN_ATTENTE`, *quand* une recherche publique est effectuée par un client, *alors* ce profil n'apparaît JAMAIS dans les résultats.
    * *Étant donné* la CIN téléversée, *alors* elle est stockée dans un espace sécurisé strictement restreint aux administrateurs.

* **US-03 (Admin) : Instruction et validation d'un profil artisan**
  * *En tant qu'*administrateur Lmaw9af, *je veux* examiner les pièces justificatives d'un artisan et statuer (`VALIDÉ`, `REFUSÉ`, `SUSPENDU`) *afin de* garantir la conformité de la communauté.
  * **Critères d'acceptation :**
    * *Étant donné* un profil `EN_ATTENTE`, *quand* l'admin clique sur `Valider`, *alors* le statut passe à `VALIDÉ`, le badge « Vérifié par Lmaw9af » est activé et l'artisan reçoit une notification.
    * *Étant donné* un refus, *alors* l'admin doit obligatoirement renseigner un motif notifié à l'artisan.

---

#### Épique 2 : Recherche Géolocalisée & Découverte

* **US-04 (Client) : Recherche par métier et proximité avec GPS activé**
  * *En tant que* client ayant consenti à la géolocalisation, *je veux* visualiser les artisans vérifiés ordonnés par distance *afin de* contacter un professionnel proche de chez moi.
  * **Critères d'acceptation :**
    * *Étant donné* ma position GPS, *quand* je filtre par « Électricien », *alors* la liste affiche les profils validés avec leur distance routière estimée, leur note moyenne et leurs tarifs indicatifs.
    * *Étant donné* la carte interactive, *alors* les prestataires sont repérés par des épingles approximatives (pas d'adresse résidentielle privée affichée).

* **US-05 (Client) : Recherche manuelle par Ville et Quartier (Fallback sans GPS)**
  * *En tant que* client ayant refusé le GPS ou sur un appareil imprécis, *je veux* sélectionner manuellement ma ville et mon quartier *afin d'*accéder aux artisans disponibles sans blocage.
  * **Critères d'acceptation :**
    * *Étant donné* le refus du consentement GPS, *quand* j'arrive sur la recherche, *alors* une modale claire m'invite à choisir ma ville (ex: Casablanca) et mon quartier (ex: Maârif).
    * *Étant donné* cette sélection, *alors* les résultats affichent les prestataires couvrant cette zone.

---

#### Épique 3 : Demandes, Devis & Modes de Déplacement

* **US-06 (Client) : Création d'une demande avec choix du mode de déplacement**
  * *En tant que* client, *je veux* formuler un besoin précis avec photos, créneau souhaité et choix du mode de déplacement *afin d'*initier une négociation structurée.
  * **Critères d'acceptation :**
    * Trois modes de déplacement sont proposés :
      1. **Mode A :** Le client se déplace au local/point de rencontre de l'artisan.
      2. **Mode B :** L'artisan se déplace chez le client.
      3. **Sans déplacement :** Tâche réalisable à distance.
    * L'adresse exacte du client n'est PAS transmise à l'artisan à cette étape (seul le quartier indicatif est visible).

* **US-07 (Artisan & Client) : Émission et acceptation du devis figeant les conditions**
  * *En tant qu'*artisan, *je veux* envoyer un devis décomposé (Prix Main d'Œuvre + Frais Déplacement + Matériel éventuel) et *en tant que* client, *je veux* valider formellement ce total avant le démarrage.
  * **Critères d'acceptation :**
    * *Étant donné* une demande en cours de discussion, *quand* l'artisan soumet une offre chiffrée, *alors* le détail apparaît clairement : `Total = Travail + Déplacement + Frais`.
    * *Étant donné* que le client clique sur `Accepter le devis`, *alors* le devis est verrouillé (versionné) et l'adresse précise du rendez-vous est alors débloquée pour les deux parties.
    * Aucune prestation ne peut débuter sans acceptation explicite de la même version du devis.

---

#### Épique 4 : Cycle de Vie, Clôture, Avis & Litiges

* **US-08 (Artisan) : Déclaration de fin de travail**
  * *En tant qu'*artisan, *je veux* marquer la prestation comme terminée lorsque j'ai achevé le travail *afin d'*inviter le client à contrôler et clôturer la mission.
  * **Critères d'acceptation :**
    * Le statut de la demande passe à `TERMINÉE_PAR_PRESTATAIRE`.
    * La demande n'est **JAMAIS** automatiquement clôturée : une action explicite du client est requise.

* **US-09 (Client) : Clôture de la prestation et dépôt d'avis**
  * *En tant que* client, *je veux* confirmer la fin de la prestation après vérification *afin de* finaliser la mission et laisser une note d'évaluation.
  * **Critères d'acceptation :**
    * *Étant donné* une demande `TERMINÉE_PAR_PRESTATAIRE`, *quand* le client confirme, *alors* la demande passe au statut `CLÔTURÉE`.
    * *Étant donné* la clôture, *alors* le formulaire de note (1 à 5 étoiles) et commentaire s'ouvre. Un seul avis est autorisé par demande clôturée.

* **US-10 (Client/Artisan) : Déclaration d'un litige / signalement**
  * *En tant qu'*utilisateur en désaccord (dégât, malfaçon, absence, tentative de surfacturation hors devis), *je veux* ouvrir un signalement d'incident *afin qu'*un administrateur Lmaw9af intervienne.
  * **Critères d'acceptation :**
    * Le statut de la demande passe à `EN_LITIGE`.
    * Les deux parties peuvent déposer des pièces justificatives (photos, messages).
    * Le dossier apparaît en priorité haute sur la console d'administration.

---

## 3. Périmètre MVP Strict, Hors-Périmètre & Évolutions

| Fonctionnalité | Inclus dans le MVP (Phase 1) | Hors Périmètre Immédiat (V1.5) | Évolution Future (V2.0+) | Justification / Raison |
| :--- | :---: | :---: | :---: | :--- |
| **Authentification par OTP SMS** | ✅ **OUI** | — | — | Standard indispensable pour artisans et clients au Maroc. |
| **Validation administrative des profils** | ✅ **OUI** | — | — | Clé de voûte de la sécurité et de la réputation de la plateforme. |
| **Recherche PostGIS + Fallback Quartier** | ✅ **OUI** | — | — | Garantit le fonctionnement même sans autorisation GPS. |
| **Portfolio photos de l'artisan** | ✅ **OUI** | — | — | Preuve concrète de savoir-faire pour emporter la décision. |
| **Messagerie interne (Chat par demande)** | ✅ **OUI** | — | — | Évite la dispersion immédiate sur WhatsApp avant accord sur le prix. |
| **Devis formel (Travail + Déplacement)** | ✅ **OUI** | — | — | Règle métier bloquante pour éliminer le marchandage sur place. |
| **Masquage d'adresse préalable** | ✅ **OUI** | — | — | Protection de la vie privée (loi 09-08 & bon sens sécuritaire). |
| **Paiement direct en Cash (main à la main)** | ✅ **OUI** | — | — | Zéro friction d'adoption ; les artisans au Maroc vivent du cash. |
| **Système d'avis & notation après clôture** | ✅ **OUI** | — | — | Rétroaction indispensable pour récompenser le sérieux. |
| **Console d'administration web** | ✅ **OUI** | — | — | Gestion des statuts, litiges, signalements et modération. |
| *Paiement en ligne intégré (CMI / Carte)* | ❌ Non | 🟡 À l'étude | 🚀 V2 | Exigences bancaires, commissions, complexité de remboursement. |
| *Suivi GPS en direct (Uber-like)* | ❌ Non | 🟡 Pilote | 🚀 V2 | Coûteux en batterie/API, non pertinent pour un plombier ou peintre. |
| *Portfolio Vidéos haute définition* | ❌ Non | 🟡 V1.5 | 🚀 V2 | Poids réseau et coûts de transcodage S3 ; photos prioritaires. |
| *Tarification dynamique algorithmique* | ❌ Non | ❌ Non | 🚀 V2 | L'artisan connaît ses coûts réels au Maroc ; pas de boîte noire. |
| *Abonnements payants & sponsoring* | ❌ Non | 🟡 V1.5 | 🚀 V2 | Monétisation après constitution de la base active de prestataires. |

---

## 4. Cahier des Charges Fonctionnel Détaillé & Règles Métier

### 4.1 Cycle de Vie d'un Profil Prestataire (Règles d'Agrément)

```
[ Inscription ] ---> Statut: PENDING (En attente)
                          |
             +------------+------------+
             |                         |
             v                         v
     (Admin approuve)          (Admin refuse)
             |                         |
             v                         v
      Statut: APPROVED           Statut: REJECTED
             |
             +---------> (Signalement abus / sanction)
                                       |
                                       v
                                Statut: SUSPENDED
```

* **Règle P-01 (Invisibilité stricte) :** Seul un profil au statut `APPROVED` est indexé dans les résultats de recherche ou accessible par URL publique. Les profils `PENDING`, `REJECTED` ou `SUSPENDED` renvoient une erreur 404/403 pour tout utilisateur non-administrateur.
* **Règle P-02 (Dossier d'agrément) :** L'artisan doit obligatoirement fournir :
  1. Nom et prénom officiels.
  2. Photo de profil nette de sa personne.
  3. Au moins un métier principal dans le référentiel des métiers validés.
  4. Zone géographique principale d'intervention (Ville / Arrondissement).
  5. Copie recto-verso de la CIN (usage réservé à l'audit admin, non diffusé publiquement).
* **Règle P-03 (Badge de confiance) :** Le badge affiché est strictement libellé : *« Profil vérifié par Lmaw9af »*. Un encart d'information rappelle que cette vérification atteste de la conformité des pièces déclarées et ne constitue pas une garantie contractuelle d'exécution.

---

### 4.2 Machine à États de la Demande de Prestation

Une demande (`ServiceRequest`) suit une machine à états stricte et déterministe :

```mermaid
stateDiagram-v2
    [*] --> DRAFT_SENT : Client formule son besoin
    DRAFT_SENT --> DISCUSSION : L'artisan ouvre la discussion
    DISCUSSION --> QUOTE_OFFERED : L'artisan soumet le devis chiffré
    QUOTE_OFFERED --> DISCUSSION : Devis rejeté / Contre-proposition
    QUOTE_OFFERED --> ACCEPTED : Client accepte le devis (Fige les conditions)
    ACCEPTED --> IN_PROGRESS : Heure d'intervention / Arrivée
    IN_PROGRESS --> COMPLETED_BY_PROVIDER : L'artisan termine le travail
    COMPLETED_BY_PROVIDER --> CLOSED_BY_CLIENT : Client valide la conformité
    CLOSED_BY_CLIENT --> [*]

    ACCEPTED --> CANCELLED : Annulation selon règles
    IN_PROGRESS --> DISPUTE : Incident déclaré
    COMPLETED_BY_PROVIDER --> DISPUTE : Travail non conforme
    DISPUTE --> CLOSED_BY_CLIENT : Résolution amiable / arbitrage
```

#### Définition des Règles de Transition

1. **`DRAFT_SENT` -> `DISCUSSION` :**
   * Déclencheur : L'artisan consulte la demande et envoie un premier message.
   * Données visibles : Description, photos du problème, quartier estimé du client. L'adresse exacte reste masquée.

2. **`DISCUSSION` -> `QUOTE_OFFERED` :**
   * Déclencheur : L'artisan émet une proposition chiffrée.
   * Données obligatoires :
     * `labor_price` : Montant de la main d'œuvre (MAD).
     * `travel_price` : Coût du déplacement (0 si Mode A ou sans déplacement, sinon barème convenu).
     * `material_cost` : Matériel éventuel fourni par l'artisan (MAD).
     * `estimated_duration` : Estimation de la durée en heures ou jours.
     * `total_price` : Somme arithmétique inviolable vérifiée par le serveur backend.

3. **`QUOTE_OFFERED` -> `ACCEPTED` :**
   * Déclencheur : Le client clique sur `Valider et accepter le devis`.
   * Effets métier :
     * Les conditions tarifaires et le mode de déplacement sont figés. Toute modification ultérieure impose l'émission d'un devis avenant.
     * **Révélation de l'adresse :** L'adresse exacte du lieu d'intervention et le numéro direct sont mutuellement affichés.

4. **`ACCEPTED` -> `IN_PROGRESS` :**
   * Déclencheur : Horodatage du début d'intervention consigné sur l'application.

5. **`IN_PROGRESS` -> `COMPLETED_BY_PROVIDER` :**
   * Déclencheur : Déclaration unilatérale de l'artisan indiquant que le travail est fait.
   * **Règle fondamentale :** Cela ne clôture JAMAIS automatiquement la prestation. Le client dispose de 48 heures pour vérifier le travail.

6. **`COMPLETED_BY_PROVIDER` -> `CLOSED_BY_CLIENT` :**
   * Déclencheur : Le client clique sur `Confirmer la fin des travaux`.
   * Effets métier :
     * Déblocage immédiat du formulaire d'évaluation et de notation (étoiles 1-5 + avis).
     * Règlement direct de la somme convenue au prestataire.

7. **Règles d'Annulation (`CANCELLED`) :**
   * **Avant `ACCEPTED` :** Annulation libre sans pénalité pour les deux parties.
   * **Après `ACCEPTED` :** L'annulation requiert un motif parmi une liste fermée (ex: *Imprévu de force majeure*, *Retard de plus de 2 heures*, *Artisan injoignable*). Tout abus répétitif entraîne un avertissement puis la suspension temporaire du compte.

8. **Règles de Litige (`DISPUTE`) :**
   * En cas de contestation (travail inachevé, casse, surfacturation réclamée en cash sur place), le bouton `Signaler un litige` fige la demande.
   * L'équipe support Lmaw9af reçoit une alerte immédiate avec accès à la chronologie complète des devis et messages.

---

### 4.3 Règles Métier Spécifiques aux Deux Modes de Déplacement

| Paramètre | Mode A : Le client se déplace | Mode B : Le prestataire se déplace |
| :--- | :--- | :--- |
| **Point de rencontre** | Atelier, boutique ou point de repère de l'artisan. | Domicile ou chantier indiqué par le client. |
| **Coût de déplacement** | `0 MAD` par défaut. | Calculé selon distance estimée (barème indicatif conseillé, ex: 30-70 MAD selon la zone urbaine). |
| **Moment de révélation de l'adresse** | L'adresse de l'artisan est transmise dès l'acceptation du devis. | L'adresse exacte du client n'est transmise à l'artisan qu'après l'acceptation formelle du devis. |
| **Responsabilité du retard** | En cas de retard client > 45 min sans prévenir, l'artisan peut libérer son créneau. | En cas de non-présentation de l'artisan > 1h sans préavis, le client peut annuler sans pénalité. |

---

## 5. Matrice de Traçabilité & Plan de Validation

Avant d'exécuter la modélisation technique (PostgreSQL/PostGIS), les APIs REST NestJS, l'interface Flutter/Web et le déploiement Docker, voici les **5 décisions d'architecture à valider impérativement** :

```mermaid
flowchart TD
    A["Étape 1 : Validation Métier & Cadrage (Livrables 1 à 4)"] --> B{"Décisions Clés Validées ?"}
    B -- Oui --> C["Étape 2 : Architecture Technique, BDD PostGIS & API (Livrables 5 à 10)"]
    C --> D["Étape 3 : UI/UX, Wireframes & Sécurité (Livrables 11 à 12)"]
    D --> E["Étape 4 : Découpage Sprints & Implémentation du Code MVP"]
    B -- Ajustements requis --> A
```

### Les 5 Questions Clés de Cadrage :
1. **Langues au lancement :** Confirmez-vous une interface bilingue **Français + Darija/Arabe (RTL)** dès le MVP ?
2. **Modèle de compte unique ou séparé :** Un même numéro peut-il basculer du mode `Client` au mode `Prestataire` via un simple commutateur dans l'app (recommandé), ou souhaitez-vous deux types de comptes hermétiques ?
3. **Fournisseur de cartographie au Maroc :** Préférez-vous l'intégration de **Mapbox** (très économique pour un démarrage, tuiles personnalisables) ou **Google Maps Platform** (données d'adresses marocaines très riches mais coûts API plus élevés) ?
4. **Stockage sécurisé des CIN :** Les documents de vérification d'identité seront-ils stockés sur un bucket S3 privé avec chiffrement AES-256 et URL signées temporaires à validité courte (recommandé pour conformité CNDP) ?
5. **Villes pilotes cibles :** Le lancement pilote se fera-t-il sur Casablanca en priorité (forte densité d'artisans et demande élevée) ou sur un binôme Casablanca/Rabat ?

