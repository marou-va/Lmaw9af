'use client';

import React, { useState, useEffect } from 'react';
import Link from 'next/link';
import { 
  ShieldCheck, 
  MapPin, 
  Star, 
  Wrench, 
  Navigation, 
  Clock, 
  CheckCircle2, 
  AlertTriangle, 
  Send, 
  UserCheck, 
  FileText, 
  MessageSquare, 
  Info, 
  ChevronRight,
  Upload,
  Globe,
  DollarSign,
  Briefcase,
  Plus,
  X,
  Car,
  Calculator,
  Filter,
  Check,
  ThumbsUp,
  Award,
  Sparkles,
  Phone,
  Eye,
  RefreshCw,
  Zap,
  Hammer,
  Paintbrush,
  Key,
  Layers,
  Cpu,
  Flame,
  Activity,
  Radar,
  BarChart3
} from 'lucide-react';
import { translations, Locale } from './i18n';

const API_BASE = 'http://localhost:4000/api/v1';

export default function Lmaw9afApp() {
  const [locale, setLocale] = useState<Locale>('fr');
  const t = translations[locale];
  const isRtl = locale === 'ar';

  // Session & Rôle actif
  const [currentUser, setCurrentUser] = useState<any>({
    id: 'usr_client_fatima',
    email: 'fatima.zahra@gmail.com',
    fullName: 'Fatima Zahra Benjelloun',
    role: 'CLIENT',
    avatarUrl: 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=200&q=80',
    token: ''
  });

  // Profil artisan connecté (si rôle = PROVIDER)
  const [currentProviderProfile, setCurrentProviderProfile] = useState<any | null>(null);

  // Navigation tabs principales
  const [activeTab, setActiveTab] = useState<'search' | 'requests' | 'provider' | 'admin' | 'sedona'>('search');

  // États Apache Sedona (Streaming spatial Spark & Batch Analytics)
  const [sedonaStatus, setSedonaStatus] = useState<any>(null);
  const [sedonaHeatmap, setSedonaHeatmap] = useState<any>(null);
  const [sedonaMatrix, setSedonaMatrix] = useState<any>(null);
  const [sedonaClusters, setSedonaClusters] = useState<any>(null);
  const [sedonaKnn, setSedonaKnn] = useState<any>(null);
  const [sedonaLoading, setSedonaLoading] = useState<boolean>(false);
  const [sedonaSelectedK, setSedonaSelectedK] = useState<number>(3);
  const [sedonaSelectedTrade, setSedonaSelectedTrade] = useState<string>('');
  const [sedonaMatrixFrom, setSedonaMatrixFrom] = useState<string>('maarif');
  const [sedonaMatrixTo, setSedonaMatrixTo] = useState<string>('sidi_maarouf');

  // Données dynamiques de la base de données
  const [categories, setCategories] = useState<any[]>([]);
  const [districts, setDistricts] = useState<any[]>([]);
  const [selectedDistrict, setSelectedDistrict] = useState<string>('');
  const [selectedZone, setSelectedZone] = useState<string>('');
  const [selectedTrade, setSelectedTrade] = useState<string>('');
  const [gpsActive, setGpsActive] = useState<boolean>(true);
  const [providers, setProviders] = useState<any[]>([]);
  
  // Modals & Écrans détaillés
  const [providerDetailModal, setProviderDetailModal] = useState<any | null>(null);
  const [providerReviews, setProviderReviews] = useState<any[]>([]);
  const [showNewRequestModal, setShowNewRequestModal] = useState<boolean>(false);
  const [targetProviderForRequest, setTargetProviderForRequest] = useState<any | null>(null);
  const [showReviewModal, setShowReviewModal] = useState<boolean>(false);
  const [showTripEstimatorModal, setShowTripEstimatorModal] = useState<boolean>(false);
  const [showRegisterModal, setShowRegisterModal] = useState<boolean>(false);
  const [showAddPortfolioModal, setShowAddPortfolioModal] = useState<boolean>(false);
  const [showRejectQuoteModal, setShowRejectQuoteModal] = useState<boolean>(false);

  // État des demandes & devis
  const [requests, setRequests] = useState<any[]>([]);
  const [selectedRequest, setSelectedRequest] = useState<any | null>(null);
  const [messages, setMessages] = useState<any[]>([]);
  const [newMessage, setNewMessage] = useState<string>('');
  const [rejectReason, setRejectReason] = useState<string>('');

  // Formulaire Nouvelle Demande
  const [requestForm, setRequestForm] = useState({
    title: '',
    description: '',
    serviceCategory: 'Plomberie',
    displacementMode: 'MODE_B_PROVIDER_MOVES',
    casablancaDistrict: 'Bourgogne',
    exactAddress: '14 Rue Taha Houceine, Résidence Al Manar 3ème étage, Casablanca',
    scheduledAt: '2026-10-30T10:00'
  });

  // Formulaire Devis (Artisan)
  const [quoteForm, setQuoteForm] = useState({
    laborPrice: 150,
    travelPrice: 40,
    materialCost: 50,
    estimatedDuration: '1 heure',
    notes: 'Comprend la main d\'œuvre qualifiée et le matériel de remplacement certifié.'
  });

  // Formulaire Dossier CIN (Artisan)
  const [cinForm, setCinForm] = useState({
    cinNumber: '',
    trades: 'Plomberie',
    district: 'Maârif',
    bio: '',
    hourlyRate: 150
  });

  // Formulaire Notation / Avis
  const [reviewForm, setReviewForm] = useState({
    rating: 5,
    comment: 'Intervention claire, artisan ponctuel et travail très propre. Devis respecté au dirham près.'
  });

  // Formulaire Simulateur de Trajet Casablanca
  const [tripForm, setTripForm] = useState({
    originDistrict: 'derb_sultan',
    destDistrict: 'bourgogne'
  });
  const [tripResult, setTripResult] = useState<any | null>(null);
  const [isCalculatingTrip, setIsCalculatingTrip] = useState<boolean>(false);

  // Formulaire Inscription Nouveau Membre
  const [registerForm, setRegisterForm] = useState({
    fullName: '',
    email: '',
    phone: '+212 6',
    role: 'CLIENT' as 'CLIENT' | 'PROVIDER',
    district: 'Maârif'
  });

  // Formulaire Ajout Réalisation Portfolio
  const [portfolioForm, setPortfolioForm] = useState({
    title: '',
    description: '',
    serviceCategory: 'Plomberie',
    imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80'
  });

  // Données Admin
  const [pendingVerifications, setPendingVerifications] = useState<any[]>([]);
  const [auditLogs, setAuditLogs] = useState<any[]>([]);

  // Alertes / Toasts
  const [bannerAlert, setBannerAlert] = useState<string | null>(null);

  const showAlert = (msg: string) => {
    setBannerAlert(msg);
    setTimeout(() => setBannerAlert(null), 5000);
  };

  // 1. Initialisation automatique de session et chargement BDD
  useEffect(() => {
    switchUser('client');
    loadDistricts();
    loadCategories();
  }, []);

  // 2. Rechargement des prestataires lors du changement de filtres
  useEffect(() => {
    loadProviders();
  }, [selectedTrade, selectedDistrict, selectedZone, gpsActive]);

  // 3. Rechargement des demandes ou données admin selon l'onglet
  useEffect(() => {
    if (activeTab === 'requests') loadRequests();
    if (activeTab === 'provider') loadProviderProfile();
    if (activeTab === 'admin') loadAdminData();
    if (activeTab === 'sedona') {
      loadSedonaData();
      runSedonaKnn(sedonaSelectedK, sedonaSelectedTrade);
    }
  }, [activeTab, currentUser]);

  // Chargement des analyses géospatiales Apache Sedona
  const loadSedonaData = async () => {
    setSedonaLoading(true);
    try {
      const [statusRes, heatmapRes, matrixRes, clustersRes] = await Promise.all([
        fetch(`${API_BASE}/sedona/status`).then(r => r.json()).catch(() => null),
        fetch(`${API_BASE}/sedona/demand-heatmap`).then(r => r.json()).catch(() => null),
        fetch(`${API_BASE}/sedona/travel-matrix`).then(r => r.json()).catch(() => null),
        fetch(`${API_BASE}/sedona/provider-clusters`).then(r => r.json()).catch(() => null),
      ]);
      if (statusRes) setSedonaStatus(statusRes);
      if (heatmapRes) setSedonaHeatmap(heatmapRes);
      if (matrixRes) setSedonaMatrix(matrixRes);
      if (clustersRes) setSedonaClusters(clustersRes);
    } catch (e) {
      console.error("Erreur chargement données Sedona:", e);
    } finally {
      setSedonaLoading(false);
    }
  };

  // Exécution d'une requête spatiale KNN Sedona
  const runSedonaKnn = async (kVal: number = 3, tradeVal: string = '') => {
    try {
      let url = `${API_BASE}/sedona/knn-analysis?lat=33.588&lon=-7.638&k=${kVal}`;
      if (tradeVal) url += `&trade=${encodeURIComponent(tradeVal)}`;
      const res = await fetch(url);
      const data = await res.json();
      setSedonaKnn(data);
    } catch (e) {
      console.error("Erreur simulation KNN Sedona:", e);
    }
  };

  // Chargement des catégories de métiers depuis la BDD
  const loadCategories = async () => {
    try {
      const res = await fetch(`${API_BASE}/categories`);
      const data = await res.json();
      if (Array.isArray(data)) setCategories(data);
    } catch (e) {
      console.error("Erreur chargement catégories:", e);
    }
  };

  // Chargement des 16 arrondissements de Casablanca depuis la BDD
  const loadDistricts = async () => {
    try {
      const res = await fetch(`${API_BASE}/geo/casablanca/districts`);
      const data = await res.json();
      setDistricts(data);
    } catch (e) {
      console.error("Erreur chargement quartiers:", e);
    }
  };

  // Chargement des prestataires validés depuis la BDD
  const loadProviders = async () => {
    try {
      let url = `${API_BASE}/providers/search?`;
      if (selectedTrade) url += `trade=${encodeURIComponent(selectedTrade)}&`;
      if (selectedDistrict) url += `district=${encodeURIComponent(selectedDistrict)}&`;
      if (gpsActive) {
        url += `userLat=33.588&userLon=-7.638&`;
      }
      const res = await fetch(url);
      const data = await res.json();
      if (Array.isArray(data)) {
        if (selectedZone) {
          const matchingDistrictNames = districts.filter(d => d.zone.toLowerCase() === selectedZone.toLowerCase()).map(d => d.nameFr.toLowerCase());
          setProviders(data.filter(p => matchingDistrictNames.includes(p.casablancaDistrict.toLowerCase())));
        } else {
          setProviders(data);
        }
      }
    } catch (e) {
      console.error(e);
    }
  };

  // Chargement du profil artisan de la BDD
  const loadProviderProfile = async () => {
    if (!currentUser.token) return;
    try {
      const res = await fetch(`${API_BASE}/auth/me`, {
        headers: { Authorization: `Bearer ${currentUser.token}` }
      });
      const data = await res.json();
      if (data.providerProfile) {
        setCurrentProviderProfile(data.providerProfile);
        setCinForm({
          cinNumber: data.providerProfile.cinNumber || '',
          trades: data.providerProfile.trades[0] || 'Plomberie',
          district: data.providerProfile.casablancaDistrict || 'Maârif',
          bio: data.providerProfile.bio || '',
          hourlyRate: data.providerProfile.indicativeHourlyRate || 150
        });
      }
      loadRequests();
    } catch (e) {
      console.error(e);
    }
  };

  // Chargement des demandes pour l'utilisateur connecté depuis la BDD
  const loadRequests = async () => {
    try {
      const res = await fetch(`${API_BASE}/requests`, {
        headers: { Authorization: `Bearer ${currentUser.token || 'demo-token'}` }
      });
      const data = await res.json();
      if (Array.isArray(data)) {
        setRequests(data);
        if (data.length > 0) {
          const currentId = selectedRequest?.request?.id || data[0].id;
          loadRequestDetail(currentId);
        }
      }
    } catch (e) {
      console.error(e);
    }
  };

  const loadRequestDetail = async (id: string) => {
    try {
      const res = await fetch(`${API_BASE}/requests/${id}`, {
        headers: { Authorization: `Bearer ${currentUser.token || 'demo-token'}` }
      });
      const data = await res.json();
      setSelectedRequest(data);
      if (data.messages) setMessages(data.messages);
    } catch (e) {
      console.error(e);
    }
  };

  // Chargement profil détaillé artisan depuis la BDD
  const openProviderDetail = async (provider: any) => {
    setProviderDetailModal(provider);
    try {
      const res = await fetch(`${API_BASE}/providers/${provider.id}`);
      const data = await res.json();
      if (data.reviews) setProviderReviews(data.reviews);
      if (data.provider) setProviderDetailModal(data.provider);
    } catch (e) {
      console.error(e);
    }
  };

  // Chargement des données administratives depuis la BDD
  const loadAdminData = async () => {
    try {
      const resVerif = await fetch(`${API_BASE}/admin/verifications`, {
        headers: { Authorization: `Bearer ${currentUser.token || 'demo-token'}` }
      });
      const dataVerif = await resVerif.json();
      if (Array.isArray(dataVerif)) setPendingVerifications(dataVerif);

      const resLogs = await fetch(`${API_BASE}/admin/audit-logs`, {
        headers: { Authorization: `Bearer ${currentUser.token || 'demo-token'}` }
      });
      const dataLogs = await resLogs.json();
      if (Array.isArray(dataLogs)) setAuditLogs(dataLogs);
    } catch (e) {
      console.error(e);
    }
  };

  // Bascule rapide entre comptes démo
  const switchUser = async (userType: 'client' | 'provider' | 'provider_pending' | 'admin') => {
    try {
      const res = await fetch(`${API_BASE}/auth/demo-login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ userType })
      });
      const data = await res.json();
      setCurrentUser({ ...data.user, token: data.token });
      if (data.providerProfile) {
        setCurrentProviderProfile(data.providerProfile);
        setCinForm({
          cinNumber: data.providerProfile.cinNumber || '',
          trades: data.providerProfile.trades[0] || 'Plomberie',
          district: data.providerProfile.casablancaDistrict || 'Maârif',
          bio: data.providerProfile.bio || '',
          hourlyRate: data.providerProfile.indicativeHourlyRate || 150
        });
      } else {
        setCurrentProviderProfile(null);
      }

      if (userType === 'client') setActiveTab('search');
      if (userType === 'provider' || userType === 'provider_pending') setActiveTab('provider');
      if (userType === 'admin') setActiveTab('admin');
      showAlert(`Connecté en tant que ${data.user.fullName} (${data.user.role})`);
    } catch (e) {
      console.error(e);
    }
  };

  // Inscription d'un nouveau membre dans la BDD
  const handleRegister = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const res = await fetch(`${API_BASE}/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(registerForm)
      });
      const data = await res.json();
      if (res.ok) {
        setCurrentUser({ ...data.user, token: data.token });
        setShowRegisterModal(false);
        showAlert(`Bienvenue sur Lmaw9af, ${data.user.fullName} !`);
        if (data.user.role === 'PROVIDER') {
          setActiveTab('provider');
          loadProviderProfile();
        } else {
          setActiveTab('search');
        }
        loadProviders();
      } else {
        showAlert(data.error || "Erreur d'inscription.");
      }
    } catch (e) {
      console.error(e);
    }
  };

  // Création d'une nouvelle demande
  const handleCreateRequest = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!targetProviderForRequest) return;

    try {
      const res = await fetch(`${API_BASE}/requests`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({
          providerId: targetProviderForRequest.id,
          ...requestForm
        })
      });
      const data = await res.json();
      setShowNewRequestModal(false);
      showAlert("Demande créée avec succès ! La discussion et la négociation sont ouvertes.");
      setActiveTab('requests');
      loadRequests();
    } catch (e) {
      console.error(e);
    }
  };

  // Émission / Révision de devis par l'artisan
  const handleSendQuote = async () => {
    if (!selectedRequest) return;
    try {
      const res = await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/quotes`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify(quoteForm)
      });
      const quote = await res.json();
      showAlert(`Devis émis avec succès (Total: ${quote.totalPrice} MAD). En attente d'acceptation du client.`);
      loadRequestDetail(selectedRequest.request.id);
    } catch (e) {
      console.error(e);
    }
  };

  // Acceptation du devis par le client
  const handleAcceptQuote = async () => {
    if (!selectedRequest) return;
    try {
      const res = await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/quotes/accept`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        }
      });
      const data = await res.json();
      showAlert("Devis accepté ! Conditions figées et adresse exacte débloquée.");
      loadRequestDetail(selectedRequest.request.id);
    } catch (e) {
      console.error(e);
    }
  };

  // Rejet ou demande de révision du devis
  const handleRejectQuote = async () => {
    if (!selectedRequest) return;
    try {
      const res = await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/quotes/reject`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({ reason: rejectReason })
      });
      setShowRejectQuoteModal(false);
      setRejectReason('');
      showAlert("Devis refusé. Vous pouvez proposer de nouveaux termes dans le chat.");
      loadRequestDetail(selectedRequest.request.id);
    } catch (e) {
      console.error(e);
    }
  };

  // Transition d'état de la demande (Machine d'états)
  const handleStatusChange = async (newStatus: string) => {
    if (!selectedRequest) return;
    try {
      const res = await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/status`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({
          newStatus,
          disputeReason: newStatus === 'DISPUTE' ? 'Litige signalé par l\'utilisateur' : undefined
        })
      });
      showAlert(`Statut mis à jour : ${newStatus}`);
      loadRequestDetail(selectedRequest.request.id);

      if (newStatus === 'CLOSED_BY_CLIENT' && currentUser.role === 'CLIENT') {
        setShowReviewModal(true);
      }
    } catch (e) {
      console.error(e);
    }
  };

  // Envoi d'un message de discussion
  const handleSendMessage = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newMessage.trim() || !selectedRequest) return;

    try {
      const res = await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/messages`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({ content: newMessage })
      });
      setNewMessage('');
      loadRequestDetail(selectedRequest.request.id);
    } catch (e) {
      console.error(e);
    }
  };

  // Soumission d'un avis client
  const handleSubmitReview = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedRequest) return;

    try {
      const res = await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/reviews`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify(reviewForm)
      });
      setShowReviewModal(false);
      showAlert("Merci pour votre avis ! Il a été publié et mis à jour sur le profil de l'artisan.");
      loadProviders();
    } catch (e) {
      console.error(e);
    }
  };

  // Soumission du dossier de vérification CIN par l'artisan
  const handleSubmitCinVerification = async () => {
    try {
      const res = await fetch(`${API_BASE}/providers/verification`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({
          cinNumber: cinForm.cinNumber,
          casablancaDistrict: cinForm.district,
          trades: [cinForm.trades],
          bio: cinForm.bio,
          hourlyRate: cinForm.hourlyRate
        })
      });
      const data = await res.json();
      if (data.profile) {
        setCurrentProviderProfile(data.profile);
      }
      showAlert("Dossier CIN transmis avec succès ! Examen administratif sous 24h.");
      loadAdminData();
    } catch (e) {
      console.error(e);
    }
  };

  // Ajout d'une réalisation dans le portfolio
  const handleAddPortfolio = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const res = await fetch(`${API_BASE}/providers/portfolio`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify(portfolioForm)
      });
      if (res.ok) {
        const newItem = await res.json();
        setCurrentProviderProfile((prev: any) => prev ? {
          ...prev,
          portfolio: [newItem, ...(prev.portfolio || [])]
        } : null);
        setShowAddPortfolioModal(false);
        showAlert("Nouvelle réalisation ajoutée et enregistrée en base de données !");
        loadProviders();
      }
    } catch (e) {
      console.error(e);
    }
  };

  // Bascule de disponibilité artisan
  const handleToggleAvailability = async (isAvailable: boolean) => {
    try {
      await fetch(`${API_BASE}/providers/me/availability`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({ isAvailable })
      });
      setCurrentProviderProfile((prev: any) => prev ? { ...prev, isAvailable } : null);
      showAlert(`Statut de disponibilité mis à jour : ${isAvailable ? 'Disponible' : 'Occupé'}`);
    } catch (e) {
      console.error(e);
    }
  };

  // Calcul d'itinéraire & estimation tarifaire Casablanca
  const handleCalculateTrip = async () => {
    const origin = districts.find(d => d.id === tripForm.originDistrict);
    const dest = districts.find(d => d.id === tripForm.destDistrict);
    if (!origin || !dest) return;

    setIsCalculatingTrip(true);
    try {
      const res = await fetch(`${API_BASE}/geo/estimate-trip`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          fromLat: origin.latitude,
          fromLon: origin.longitude,
          toLat: dest.latitude,
          toLon: dest.longitude
        })
      });
      const data = await res.json();
      setTripResult({
        originName: origin.nameFr,
        destName: dest.nameFr,
        ...data
      });
    } catch (e) {
      console.error(e);
    } finally {
      setIsCalculatingTrip(false);
    }
  };

  // Décision administrative
  const handleAdminDecision = async (providerId: string, decision: 'APPROVED' | 'REJECTED') => {
    try {
      await fetch(`${API_BASE}/admin/verifications/${providerId}/decision`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({
          decision,
          reason: decision === 'APPROVED' ? 'Dossier CIN conforme et vérifié' : 'Document non lisible'
        })
      });
      showAlert(`Décision appliquée: ${decision}`);
      loadAdminData();
      loadProviders();
    } catch (e) {
      console.error(e);
    }
  };

  // Calcul dynamique des zones du Grand Casablanca depuis les districts de la base
  const availableZones = Array.from(new Set(districts.map(d => d.zone)));

  return (
    <div className={`min-h-screen flex flex-col bg-slate-50 text-slate-900 ${isRtl ? 'rtl' : 'ltr'}`} dir={isRtl ? 'rtl' : 'ltr'}>
      
      {/* Barre d'alerte contextuelle */}
      {bannerAlert && (
        <div className="bg-emerald-600 text-white text-center py-2.5 px-4 font-semibold text-sm flex items-center justify-center gap-2 shadow-md sticky top-0 z-50">
          <CheckCircle2 className="w-4 h-4 text-emerald-200" />
          <span>{bannerAlert}</span>
        </div>
      )}

      {/* Header Principal */}
      <header className="bg-white border-b border-slate-200 sticky top-0 z-40 shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="bg-emerald-600 text-white w-10 h-10 rounded-xl flex items-center justify-center font-black text-xl tracking-tighter shadow-sm">
              LW
            </div>
            <div>
              <span className="font-extrabold text-xl tracking-tight text-slate-900">{t.appName}</span>
              <span className="ml-2 inline-flex items-center px-2 py-0.5 rounded text-[11px] font-bold bg-emerald-100 text-emerald-800">
                {t.cityBadge}
              </span>
            </div>
          </div>

          {/* Navigation Tabs */}
          <nav className="hidden md:flex items-center gap-1">
            <button
              onClick={() => setActiveTab('search')}
              className={`px-3.5 py-2 rounded-xl text-sm font-semibold transition ${
                activeTab === 'search' ? 'bg-emerald-50 text-emerald-700 border border-emerald-200' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {t.nav.search}
            </button>
            <button
              onClick={() => setActiveTab('requests')}
              className={`px-3.5 py-2 rounded-xl text-sm font-semibold transition relative ${
                activeTab === 'requests' ? 'bg-emerald-50 text-emerald-700 border border-emerald-200' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {t.nav.requests}
              {requests.length > 0 && (
                <span className="ml-1.5 px-1.5 py-0.2 bg-emerald-600 text-white rounded-full text-[10px] font-bold">
                  {requests.length}
                </span>
              )}
            </button>
            <button
              onClick={() => setActiveTab('provider')}
              className={`px-3.5 py-2 rounded-xl text-sm font-semibold transition ${
                activeTab === 'provider' ? 'bg-emerald-50 text-emerald-700 border border-emerald-200' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {t.nav.providerSpace}
            </button>
            <Link
              href="/admin"
              className="px-3 py-2 rounded-xl text-xs font-bold transition text-slate-700 hover:text-emerald-700 hover:bg-slate-100 flex items-center gap-1 border border-slate-200"
            >
              <ShieldCheck className="w-3.5 h-3.5 text-emerald-600" />
              <span>Console Admin</span>
            </Link>
            <button
              onClick={() => setActiveTab('sedona')}
              className={`px-3 py-2 rounded-xl text-xs font-bold transition flex items-center gap-1.5 border ${
                activeTab === 'sedona'
                  ? 'bg-purple-50 text-purple-700 border-purple-300 shadow-sm'
                  : 'text-slate-700 hover:text-purple-700 hover:bg-slate-100 border-slate-200'
              }`}
            >
              <Cpu className="w-3.5 h-3.5 text-purple-600" />
              <span>{t.sedonaTab || 'Analyse Sedona'}</span>
              <span className="px-1.5 py-0.5 text-[9px] font-black uppercase tracking-wider bg-purple-100 text-purple-800 rounded-md">
                Spark
              </span>
            </button>
          </nav>

          {/* Actions : Outils & Session */}
          <div className="flex items-center gap-2 sm:gap-3">
            {/* Bouton Simulateur de Déplacement */}
            <button
              onClick={() => setShowTripEstimatorModal(true)}
              className="hidden lg:flex items-center gap-1 px-3 py-1.5 rounded-lg border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-50 transition"
              title="Estimer les frais de déplacement Casablanca"
            >
              <Calculator className="w-3.5 h-3.5 text-emerald-600" />
              <span>Calculateur Trajet</span>
            </button>

            {/* Langue FR / AR */}
            <button
              onClick={() => setLocale(locale === 'fr' ? 'ar' : 'fr')}
              className="flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-50"
            >
              <Globe className="w-3.5 h-3.5 text-emerald-600" />
              <span>{locale === 'fr' ? 'العربية' : 'Français'}</span>
            </button>

            {/* Sélecteur de Persona pour tests rapides */}
            <div className="flex items-center bg-slate-100 p-1 rounded-xl text-xs font-medium">
              <button
                onClick={() => switchUser('client')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.role === 'CLIENT' ? 'bg-white shadow text-emerald-700 font-bold' : 'text-slate-600'
                }`}
                title="Fatima Zahra (Client Bourgogne)"
              >
                Fatima (Client)
              </button>
              <button
                onClick={() => switchUser('provider')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.id === 'usr_artisan_brahim' ? 'bg-white shadow text-emerald-700 font-bold' : 'text-slate-600'
                }`}
                title="Si Brahim (Artisan Validé)"
              >
                Si Brahim (Artisan)
              </button>
              <button
                onClick={() => switchUser('provider_pending')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.id === 'usr_artisan_youssef' ? 'bg-white shadow text-amber-700 font-bold' : 'text-slate-600'
                }`}
                title="Youssef (Artisan en attente de vérification)"
              >
                Youssef (En attente)
              </button>
              <button
                onClick={() => switchUser('admin')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.role === 'ADMIN' ? 'bg-white shadow text-emerald-700 font-bold' : 'text-slate-600'
                }`}
                title="Admin Modérateur"
              >
                Admin
              </button>
            </div>

            {/* Bouton Nouveau Compte */}
            <button
              onClick={() => setShowRegisterModal(true)}
              className="hidden sm:inline-flex items-center gap-1 bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-3 py-1.5 rounded-lg transition shadow-sm"
            >
              <Plus className="w-3.5 h-3.5" />
              <span>Inscription</span>
            </button>
          </div>
        </div>
      </header>

      {/* CONTENU PRINCIPAL */}
      <main className="flex-1 max-w-7xl w-full mx-auto p-4 sm:p-6 lg:p-8">
        
        {/* ================================================================= */}
        {/* ONGLET 1 : RECHERCHE D'ARTISANS (DONNÉES DYNAMIQUES DE LA BDD) */}
        {/* ================================================================= */}
        {activeTab === 'search' && (
          <div className="space-y-6">
            {/* Hero Bannière */}
            <div className="bg-gradient-to-r from-emerald-900 via-teal-900 to-slate-900 rounded-3xl p-6 sm:p-8 text-white shadow-xl relative overflow-hidden">
              <div className="relative z-10 max-w-3xl">
                <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold bg-emerald-500/20 text-emerald-200 border border-emerald-400/30 mb-3">
                  <ShieldCheck className="w-4 h-4 text-emerald-400" />
                  {t.verificationBadge}
                </span>
                <h1 className="text-2xl sm:text-4xl font-black tracking-tight mb-2 leading-tight">
                  {t.tagline}
                </h1>
                <p className="text-emerald-100 text-sm sm:text-base leading-relaxed">
                  {t.subtagline}
                </p>

                {/* KPI badges de confiance dynamiques */}
                <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 mt-6 pt-6 border-t border-emerald-800/60 text-xs">
                  <div>
                    <span className="text-emerald-300 font-bold text-lg block">{districts.length} / 16</span>
                    <span className="text-emerald-100">Arrondissements en BDD</span>
                  </div>
                  <div>
                    <span className="text-emerald-300 font-bold text-lg block">{categories.length}</span>
                    <span className="text-emerald-100">Métiers référencés</span>
                  </div>
                  <div>
                    <span className="text-emerald-300 font-bold text-lg block">{providers.length}</span>
                    <span className="text-emerald-100">Artisans homologués</span>
                  </div>
                  <div>
                    <span className="text-emerald-300 font-bold text-lg block">PostGIS 15</span>
                    <span className="text-emerald-100">Index spatial WGS84</span>
                  </div>
                </div>
              </div>
            </div>

            {/* Explorateur Géographique par Zones (Calculé dynamiquement) */}
            <div className="bg-white rounded-2xl border border-slate-200 p-4 shadow-sm">
              <div className="flex items-center justify-between mb-3">
                <span className="text-xs font-bold uppercase tracking-wider text-slate-500 flex items-center gap-1.5">
                  <MapPin className="w-3.5 h-3.5 text-emerald-600" />
                  Zones du Grand Casablanca (Extraction dynamique de la BDD)
                </span>
                {selectedZone && (
                  <button 
                    onClick={() => setSelectedZone('')} 
                    className="text-xs text-emerald-600 font-semibold hover:underline"
                  >
                    Réinitialiser zone
                  </button>
                )}
              </div>
              <div className="grid grid-cols-2 sm:grid-cols-5 gap-2">
                {availableZones.map((zoneName) => {
                  const zoneDistrictNames = districts.filter(d => d.zone === zoneName).map(d => d.nameFr.toLowerCase());
                  const countInZone = providers.filter(p => zoneDistrictNames.includes(p.casablancaDistrict.toLowerCase())).length;
                  return (
                    <button
                      key={zoneName}
                      onClick={() => setSelectedZone(selectedZone === zoneName ? '' : zoneName)}
                      className={`p-2.5 rounded-xl border text-left transition ${
                        selectedZone === zoneName 
                          ? 'border-emerald-600 bg-emerald-50 text-emerald-900 font-bold shadow-sm' 
                          : 'border-slate-200 hover:bg-slate-50 text-slate-700'
                      }`}
                    >
                      <span className="font-bold text-xs block">{zoneName} ({countInZone} artisans)</span>
                      <span className="text-[11px] text-slate-500 line-clamp-1">
                        {districts.filter(d => d.zone === zoneName).map(d => d.nameFr).slice(0, 3).join(', ')}
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Filtres de recherche : Catégorie BDD + Arrondissement BDD + GPS */}
            <div className="bg-white p-4 rounded-2xl border border-slate-200 shadow-sm flex flex-col md:flex-row gap-4 items-center justify-between">
              <div className="flex flex-wrap items-center gap-3 w-full md:w-auto">
                {/* Catégories de métiers dynamiques de la BDD */}
                <select
                  value={selectedTrade}
                  onChange={(e) => setSelectedTrade(e.target.value)}
                  className="px-3.5 py-2 bg-slate-50 border border-slate-300 rounded-xl text-sm font-medium focus:ring-2 focus:ring-emerald-500"
                >
                  <option value="">{t.trades.all} ({categories.length} catégories)</option>
                  {categories.map((c) => (
                    <option key={c.id} value={c.nameFr}>
                      {locale === 'ar' ? c.nameAr : c.nameFr}
                    </option>
                  ))}
                </select>

                {/* Arrondissements Casablanca dynamiques de la BDD */}
                <select
                  value={selectedDistrict}
                  onChange={(e) => setSelectedDistrict(e.target.value)}
                  className="px-3.5 py-2 bg-slate-50 border border-slate-300 rounded-xl text-sm font-medium focus:ring-2 focus:ring-emerald-500"
                >
                  <option value="">{t.districts.all} ({districts.length} quartiers)</option>
                  {districts.map((d) => (
                    <option key={d.id} value={d.nameFr}>
                      {locale === 'ar' ? d.nameAr : d.nameFr} ({d.zone})
                    </option>
                  ))}
                </select>
              </div>

              {/* Bouton GPS Proximité KNN */}
              <button
                onClick={() => setGpsActive(!gpsActive)}
                className={`flex items-center gap-2 px-4 py-2 rounded-xl text-sm font-semibold transition ${
                  gpsActive 
                    ? 'bg-emerald-50 text-emerald-700 border border-emerald-300 shadow-sm' 
                    : 'bg-slate-100 text-slate-600 hover:bg-slate-200'
                }`}
                title="Tri automatique des K plus proches voisins (K=3) via PostGIS ST_DistanceSphere"
              >
                <Navigation className={`w-4 h-4 ${gpsActive ? 'text-emerald-600 animate-pulse' : ''}`} />
                <span>{gpsActive ? t.districts.gpsActive : t.districts.proximityGps}</span>
              </button>
            </div>

            {/* Grille des résultats : Prestataires validés issus de la BDD */}
            <div>
              <div className="flex items-center justify-between mb-4">
                <h2 className="text-base font-bold text-slate-800">
                  {providers.length} artisans vérifiés et homologués en base de données
                </h2>
                <span className="text-xs text-slate-500">
                  Zone active : {selectedZone || 'Grand Casablanca'}
                </span>
              </div>

              {providers.length === 0 ? (
                <div className="bg-white rounded-2xl p-10 text-center border border-slate-200 text-slate-500 text-sm">
                  Aucun artisan correspondant à ces critères n'a été trouvé. Essayez de réinitialiser vos filtres.
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                  {providers.map((prov) => (
                    <div 
                      key={prov.id}
                      className="bg-white rounded-2xl border border-slate-200 shadow-sm hover:shadow-md transition overflow-hidden flex flex-col group"
                    >
                      <div className="p-5 flex-1">
                        <div className="flex items-start gap-3">
                          <img 
                            src={prov.avatarUrl || `https://api.dicebear.com/7.x/initials/svg?seed=${encodeURIComponent(prov.publicName)}`} 
                            alt={prov.publicName}
                            className="w-14 h-14 rounded-2xl object-cover border border-slate-200 bg-slate-100"
                          />
                          <div className="flex-1">
                            <h3 className="font-bold text-slate-900 text-base leading-snug">
                              {prov.publicName}
                            </h3>
                            
                            {/* Badge Vérifié Lmaw9af */}
                            <div className="inline-flex items-center gap-1 text-[11px] font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-md mt-1">
                              <ShieldCheck className="w-3.5 h-3.5 text-emerald-600" />
                              <span>{t.verificationBadge}</span>
                            </div>

                            {/* Arrondissement & Distance dynamique */}
                            <div className="flex items-center gap-1 text-xs text-slate-500 mt-1.5">
                              <MapPin className="w-3.5 h-3.5 text-slate-400" />
                              <span>Casablanca, {prov.casablancaDistrict}</span>
                              {prov.distanceKm !== null && (
                                <span className="font-semibold text-slate-700 ml-1">
                                  (~{prov.distanceKm} km {prov.drivingEstimate ? `• ${prov.drivingEstimate.durationMinutes} min` : ''})
                                </span>
                              )}
                            </div>
                          </div>
                        </div>

                        {/* Bio dynamique */}
                        <p className="text-slate-600 text-xs mt-3 line-clamp-2 leading-relaxed">
                          {prov.bio}
                        </p>

                        {/* Métiers tags dynamiques */}
                        <div className="flex flex-wrap gap-1 mt-3">
                          {prov.trades.map((tr: string, idx: number) => (
                            <span key={idx} className="bg-slate-100 text-slate-700 text-[11px] px-2 py-0.5 rounded-md font-medium">
                              {tr}
                            </span>
                          ))}
                        </div>

                        {/* Portfolio dynamique issu de la BDD */}
                        {prov.portfolio && prov.portfolio.length > 0 && (
                          <div className="mt-3 flex gap-2 overflow-x-auto pb-1">
                            {prov.portfolio.map((item: any) => (
                              <img 
                                key={item.id} 
                                src={item.imageUrl} 
                                alt={item.title}
                                className="w-14 h-14 rounded-xl object-cover border border-slate-200 hover:opacity-90 cursor-pointer"
                                title={item.title}
                                onClick={() => openProviderDetail(prov)}
                              />
                            ))}
                          </div>
                        )}
                      </div>

                      {/* Footer carte avec Note BDD et Actions */}
                      <div className="px-5 py-3 bg-slate-50 border-t border-slate-100 flex items-center justify-between">
                        <div className="flex items-center gap-1">
                          <Star className="w-4 h-4 text-amber-500 fill-amber-500" />
                          <span className="font-bold text-sm text-slate-800">{prov.averageRating}</span>
                          <span className="text-xs text-slate-500">({prov.reviewsCount} avis)</span>
                        </div>

                        <div className="flex items-center gap-2">
                          <button
                            onClick={() => openProviderDetail(prov)}
                            className="p-2 text-slate-600 hover:text-emerald-700 hover:bg-slate-200/60 rounded-lg transition text-xs font-semibold"
                            title="Voir la fiche complète"
                          >
                            <Eye className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => {
                              setTargetProviderForRequest(prov);
                              setShowNewRequestModal(true);
                            }}
                            className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-3 py-1.5 rounded-xl transition shadow-sm"
                          >
                            {t.actions.requestService}
                          </button>
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 2 : SUIVI DES DEMANDES, DEVIS FIGÉ & DISCUSSION KAFKA */}
        {/* ================================================================= */}
        {activeTab === 'requests' && (
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            
            {/* Colonne Gauche : Liste des demandes */}
            <div className="bg-white rounded-2xl border border-slate-200 p-4 shadow-sm h-fit">
              <div className="flex items-center justify-between mb-3 pb-2 border-b border-slate-100">
                <h2 className="text-sm font-bold text-slate-900 flex items-center gap-2">
                  <FileText className="w-4 h-4 text-emerald-600" />
                  {t.nav.requests} ({requests.length})
                </h2>
                <button 
                  onClick={loadRequests} 
                  className="p-1 rounded hover:bg-slate-100 text-slate-500" 
                  title="Actualiser les demandes"
                >
                  <RefreshCw className="w-3.5 h-3.5" />
                </button>
              </div>

              {requests.length === 0 ? (
                <div className="py-8 text-center text-xs text-slate-500">
                  <p>Aucune demande active.</p>
                  <button
                    onClick={() => setActiveTab('search')}
                    className="mt-2 text-emerald-600 font-bold hover:underline"
                  >
                    Trouver un artisan à Casablanca
                  </button>
                </div>
              ) : (
                <div className="space-y-2">
                  {requests.map((r) => (
                    <button
                      key={r.id}
                      onClick={() => loadRequestDetail(r.id)}
                      className={`w-full text-left p-3 rounded-xl border transition ${
                        selectedRequest?.request?.id === r.id 
                          ? 'border-emerald-500 bg-emerald-50/60 shadow-sm' 
                          : 'border-slate-200 hover:bg-slate-50'
                      }`}
                    >
                      <div className="flex items-center justify-between text-xs mb-1">
                        <span className="font-bold text-slate-900">{r.serviceCategory}</span>
                        <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-slate-200 text-slate-800">
                          {r.status}
                        </span>
                      </div>
                      <p className="text-xs text-slate-700 font-medium line-clamp-1">{r.title}</p>
                      <div className="text-[11px] text-slate-500 mt-1 flex items-center gap-1">
                        <MapPin className="w-3 h-3 text-slate-400" />
                        <span>{r.casablancaDistrict}</span>
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </div>

            {/* Colonne Droite : Machine d'états, Devis et Chat en direct */}
            {selectedRequest ? (
              <div className="lg:col-span-2 space-y-4">
                
                {/* 1. Carte En-tête & Pipeline visuel (Stepper) */}
                <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                  <div className="flex flex-wrap items-start justify-between gap-2">
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="text-xs font-bold uppercase px-2 py-0.5 rounded bg-emerald-100 text-emerald-800">
                          {selectedRequest.request.serviceCategory}
                        </span>
                        <span className="text-xs font-mono text-slate-400">ID: {selectedRequest.request.id}</span>
                      </div>
                      <h3 className="text-lg font-bold text-slate-900 mt-1.5">{selectedRequest.request.title}</h3>
                      <p className="text-xs text-slate-600 mt-1 leading-relaxed">{selectedRequest.request.description}</p>
                    </div>

                    <div className="text-right">
                      <span className="text-[11px] text-slate-400 block font-semibold uppercase">Statut actuel</span>
                      <span className="text-xs font-black text-emerald-700 bg-emerald-50 px-2.5 py-1 rounded-lg border border-emerald-200">
                        {selectedRequest.request.status}
                      </span>
                    </div>
                  </div>

                  {/* Stepper visuel du cycle de vie */}
                  <div className="mt-4 pt-4 border-t border-slate-100">
                    <span className="text-[11px] font-bold uppercase tracking-wider text-slate-400 block mb-2">
                      Avancement de la prestation
                    </span>
                    <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 text-center text-[11px]">
                      <div className={`p-2 rounded-xl border ${
                        ['DRAFT_SENT', 'DISCUSSION', 'QUOTE_OFFERED', 'ACCEPTED', 'IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'].includes(selectedRequest.request.status)
                          ? 'border-emerald-500 bg-emerald-50 font-bold text-emerald-800'
                          : 'border-slate-200 text-slate-400'
                      }`}>
                        1. Devis & Accord
                      </div>
                      <div className={`p-2 rounded-xl border ${
                        ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'].includes(selectedRequest.request.status)
                          ? 'border-emerald-500 bg-emerald-50 font-bold text-emerald-800'
                          : 'border-slate-200 text-slate-400'
                      }`}>
                        2. Adresse débloquée
                      </div>
                      <div className={`p-2 rounded-xl border ${
                        ['IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'].includes(selectedRequest.request.status)
                          ? 'border-emerald-500 bg-emerald-50 font-bold text-emerald-800'
                          : 'border-slate-200 text-slate-400'
                      }`}>
                        3. En cours
                      </div>
                      <div className={`p-2 rounded-xl border ${
                        selectedRequest.request.status === 'CLOSED_BY_CLIENT'
                          ? 'border-emerald-600 bg-emerald-600 text-white font-bold'
                          : 'border-slate-200 text-slate-400'
                      }`}>
                        4. Clôturé & Évalué
                      </div>
                    </div>
                  </div>

                  {/* Mode de Déplacement et Adresse (Loi CNDP 09-08) */}
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 mt-4 pt-4 border-t border-slate-100 text-xs">
                    <div>
                      <span className="text-slate-500 block font-semibold">Mode de déplacement :</span>
                      <span className="font-bold text-slate-800">
                        {selectedRequest.request.displacementMode === 'MODE_B_PROVIDER_MOVES' 
                          ? "Mode B : L'artisan se déplace chez le client" 
                          : "Mode A : Le client se déplace chez l'artisan"}
                      </span>
                    </div>
                    <div>
                      <span className="text-slate-500 block font-semibold">Lieu & Adresse d'intervention :</span>
                      <span className="font-bold text-slate-800">
                        {selectedRequest.request.exactAddress}
                      </span>
                    </div>
                  </div>

                  {/* Alerte protection de la vie privée si devis non accepté */}
                  {!['ACCEPTED', 'IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'].includes(selectedRequest.request.status) && (
                    <div className="mt-3 p-3 bg-amber-50 rounded-xl border border-amber-200 text-amber-800 text-xs flex items-center gap-2">
                      <Info className="w-4 h-4 shrink-0 text-amber-600" />
                      <span>{t.privacyAlert}</span>
                    </div>
                  )}

                  {/* Actions du cycle de vie */}
                  <div className="flex flex-wrap gap-2 mt-4 pt-4 border-t border-slate-100">
                    {currentUser.role === 'PROVIDER' && selectedRequest.request.status === 'ACCEPTED' && (
                      <button
                        onClick={() => handleStatusChange('IN_PROGRESS')}
                        className="bg-blue-600 hover:bg-blue-700 text-white text-xs font-bold px-4 py-2 rounded-xl shadow-sm"
                      >
                        {t.actions.markStarted}
                      </button>
                    )}

                    {currentUser.role === 'PROVIDER' && selectedRequest.request.status === 'IN_PROGRESS' && (
                      <button
                        onClick={() => handleStatusChange('COMPLETED_BY_PROVIDER')}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-4 py-2 rounded-xl shadow-sm"
                      >
                        {t.actions.markFinished}
                      </button>
                    )}

                    {currentUser.role === 'CLIENT' && selectedRequest.request.status === 'COMPLETED_BY_PROVIDER' && (
                      <button
                        onClick={() => handleStatusChange('CLOSED_BY_CLIENT')}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-4 py-2 rounded-xl shadow-sm"
                      >
                        {t.actions.confirmClosure}
                      </button>
                    )}

                    {currentUser.role === 'CLIENT' && selectedRequest.request.status === 'CLOSED_BY_CLIENT' && (
                      <button
                        onClick={() => setShowReviewModal(true)}
                        className="bg-amber-500 hover:bg-amber-600 text-white text-xs font-bold px-4 py-2 rounded-xl shadow-sm flex items-center gap-1.5"
                      >
                        <Star className="w-3.5 h-3.5 fill-white" />
                        <span>Laisser un avis vérifié</span>
                      </button>
                    )}

                    {/* Litige */}
                    <button
                      onClick={() => handleStatusChange('DISPUTE')}
                      className="bg-rose-50 text-rose-700 border border-rose-200 hover:bg-rose-100 text-xs font-semibold px-3 py-2 rounded-xl"
                    >
                      {t.actions.dispute}
                    </button>
                  </div>
                </div>

                {/* 2. CARTE DU DEVIS PRÉALABLE (RÈGLE D'OR DE TRANSPARENCE TARIFAIRE) */}
                {selectedRequest.latestQuote ? (
                  <div className="bg-white rounded-2xl border-2 border-emerald-500/40 p-5 shadow-sm">
                    <div className="flex items-center justify-between mb-3">
                      <h4 className="text-sm font-bold text-slate-900 flex items-center gap-2">
                        <DollarSign className="w-4 h-4 text-emerald-600" />
                        {t.quoteBreakdown.title} (Version v{selectedRequest.latestQuote.version})
                      </h4>
                      <span className={`text-xs font-bold px-2.5 py-1 rounded-full ${
                        selectedRequest.latestQuote.status === 'ACCEPTED' ? 'bg-emerald-100 text-emerald-800' :
                        selectedRequest.latestQuote.status === 'REJECTED' ? 'bg-rose-100 text-rose-800' :
                        'bg-amber-100 text-amber-800'
                      }`}>
                        Statut : {selectedRequest.latestQuote.status}
                      </span>
                    </div>

                    <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 bg-slate-50 p-3.5 rounded-xl text-xs mb-3">
                      <div>
                        <span className="text-slate-500 block">{t.quoteBreakdown.labor}</span>
                        <span className="font-bold text-slate-800 text-sm">{selectedRequest.latestQuote.laborPrice} {t.currency}</span>
                      </div>
                      <div>
                        <span className="text-slate-500 block">{t.quoteBreakdown.travel}</span>
                        <span className="font-bold text-slate-800 text-sm">{selectedRequest.latestQuote.travelPrice} {t.currency}</span>
                      </div>
                      <div>
                        <span className="text-slate-500 block">{t.quoteBreakdown.materials}</span>
                        <span className="font-bold text-slate-800 text-sm">{selectedRequest.latestQuote.materialCost} {t.currency}</span>
                      </div>
                      <div className="bg-emerald-100/70 p-2 rounded-lg border border-emerald-300">
                        <span className="text-emerald-900 font-bold block">{t.quoteBreakdown.total}</span>
                        <span className="font-black text-emerald-800 text-base">{selectedRequest.latestQuote.totalPrice} {t.currency}</span>
                      </div>
                    </div>

                    <p className="text-xs text-slate-600 mb-3 italic">
                      Note de l'artisan : "{selectedRequest.latestQuote.notes}" • Durée estimée : {selectedRequest.latestQuote.estimatedDuration}
                    </p>

                    {/* Actions sur le devis */}
                    {currentUser.role === 'CLIENT' && selectedRequest.latestQuote.status === 'OFFERED' && (
                      <div className="flex gap-2">
                        <button
                          onClick={handleAcceptQuote}
                          className="flex-1 bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 px-4 rounded-xl text-xs shadow-sm transition flex items-center justify-center gap-2"
                        >
                          <CheckCircle2 className="w-4 h-4" />
                          <span>{t.actions.acceptQuote}</span>
                        </button>
                        <button
                          onClick={() => setShowRejectQuoteModal(true)}
                          className="bg-slate-100 hover:bg-slate-200 text-slate-700 font-semibold py-2.5 px-4 rounded-xl text-xs transition"
                        >
                          {t.actions.rejectQuote}
                        </button>
                      </div>
                    )}
                  </div>
                ) : (
                  currentUser.role === 'PROVIDER' && (
                    <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                      <h4 className="text-sm font-bold text-slate-900 mb-2">Aucun devis émis pour le moment</h4>
                      <p className="text-xs text-slate-500 mb-4">Formulez une proposition tarifaire détaillée pour ce client.</p>
                      
                      <div className="grid grid-cols-3 gap-3 text-xs mb-3">
                        <div>
                          <label className="block text-slate-600 font-semibold mb-1">Main d'œuvre</label>
                          <input
                            type="number"
                            value={quoteForm.laborPrice}
                            onChange={(e) => setQuoteForm({ ...quoteForm, laborPrice: Number(e.target.value) })}
                            className="w-full p-2 border border-slate-300 rounded-lg"
                          />
                        </div>
                        <div>
                          <label className="block text-slate-600 font-semibold mb-1">Déplacement</label>
                          <input
                            type="number"
                            value={quoteForm.travelPrice}
                            onChange={(e) => setQuoteForm({ ...quoteForm, travelPrice: Number(e.target.value) })}
                            className="w-full p-2 border border-slate-300 rounded-lg"
                          />
                        </div>
                        <div>
                          <label className="block text-slate-600 font-semibold mb-1">Matériel</label>
                          <input
                            type="number"
                            value={quoteForm.materialCost}
                            onChange={(e) => setQuoteForm({ ...quoteForm, materialCost: Number(e.target.value) })}
                            className="w-full p-2 border border-slate-300 rounded-lg"
                          />
                        </div>
                      </div>

                      <button
                        onClick={handleSendQuote}
                        className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 rounded-xl text-xs shadow-sm transition"
                      >
                        Transmettre le devis (Total: {quoteForm.laborPrice + quoteForm.travelPrice + quoteForm.materialCost} MAD)
                      </button>
                    </div>
                  )
                )}

                {/* 3. MESSAGERIE / CHAT DIRECT TEMPS RÉEL (KAFKA STREAMING) */}
                <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm flex flex-col h-[400px]">
                  <div className="flex items-center justify-between pb-3 border-b border-slate-100">
                    <h4 className="text-xs font-bold uppercase tracking-wider text-slate-700 flex items-center gap-2">
                      <MessageSquare className="w-3.5 h-3.5 text-emerald-600" />
                      Discussion en Direct & Négociation (Apache Kafka)
                    </h4>
                    <span className="inline-flex items-center gap-1 text-[11px] font-semibold text-emerald-700">
                      <span className="w-2 h-2 rounded-full bg-emerald-500 animate-ping"></span>
                      Canal Sécurisé
                    </span>
                  </div>

                  {/* Messages list */}
                  <div className="flex-1 overflow-y-auto py-3 space-y-3">
                    {messages.length === 0 ? (
                      <p className="text-xs text-slate-400 text-center py-10">Aucun message pour l'instant. Démarrez la discussion avec l'artisan.</p>
                    ) : (
                      messages.map((m) => {
                        const isMe = m.senderId === currentUser.id;
                        return (
                          <div key={m.id} className={`flex flex-col ${isMe ? 'items-end' : 'items-start'}`}>
                            <div className="flex items-center gap-1.5 mb-0.5">
                              <span className="text-[10px] font-bold text-slate-500">{m.senderName}</span>
                              <span className="text-[9px] text-slate-400">{m.senderRole}</span>
                            </div>
                            <div className={`p-3 rounded-2xl max-w-sm text-xs leading-relaxed ${
                              isMe ? 'bg-emerald-600 text-white rounded-br-none shadow-sm' : 'bg-slate-100 text-slate-800 rounded-bl-none'
                            }`}>
                              {m.content}
                            </div>
                            <span className="text-[9px] text-slate-400 mt-0.5">{new Date(m.createdAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</span>
                          </div>
                        );
                      })
                    )}
                  </div>

                  {/* Saisie message */}
                  <form onSubmit={handleSendMessage} className="pt-3 border-t border-slate-100 flex gap-2">
                    <input
                      type="text"
                      placeholder="Posez une question, demandez des précisions..."
                      value={newMessage}
                      onChange={(e) => setNewMessage(e.target.value)}
                      className="flex-1 px-3 py-2 border border-slate-300 rounded-xl text-xs focus:ring-2 focus:ring-emerald-500"
                    />
                    <button
                      type="submit"
                      className="bg-emerald-600 hover:bg-emerald-700 text-white p-2 rounded-xl transition shadow-sm"
                    >
                      <Send className="w-4 h-4" />
                    </button>
                  </form>
                </div>
              </div>
            ) : (
              <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 p-10 text-center text-slate-500 text-sm">
                Sélectionnez une demande dans la liste pour voir les détails, le devis et la discussion.
              </div>
            )}
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 3 : ESPACE ARTISAN (DONNÉES DU PROFIL CONNECTÉ DEPUIS LA BDD) */}
        {/* ================================================================= */}
        {activeTab === 'provider' && (
          <div className="max-w-4xl mx-auto space-y-6">
            
            {/* Statut d'homologation & Agrément issu de la BDD */}
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between pb-4 border-b border-slate-100 gap-3">
                <div className="flex items-center gap-3">
                  <img
                    src={currentProviderProfile?.avatarUrl || currentUser.avatarUrl}
                    alt={currentUser.fullName}
                    className="w-14 h-14 rounded-2xl object-cover border border-slate-200 bg-slate-100"
                  />
                  <div>
                    <h2 className="text-lg font-bold text-slate-900">{currentProviderProfile?.publicName || currentUser.fullName}</h2>
                    <p className="text-xs text-slate-500">
                      Arrondissement : {currentProviderProfile?.casablancaDistrict || 'Casablanca'} • Métiers : {currentProviderProfile?.trades?.join(', ') || 'Artisanat'}
                    </p>
                  </div>
                </div>

                <div className="flex items-center gap-3">
                  {currentProviderProfile?.verificationStatus === 'APPROVED' ? (
                    <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold bg-emerald-50 text-emerald-700 border border-emerald-200">
                      <ShieldCheck className="w-4 h-4 text-emerald-600" />
                      <span>Profil Agréé Casablanca</span>
                    </div>
                  ) : currentProviderProfile?.verificationStatus === 'PENDING' ? (
                    <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold bg-amber-50 text-amber-700 border border-amber-200">
                      <Clock className="w-4 h-4 text-amber-600" />
                      <span>Dossier en Cours d'Audit</span>
                    </div>
                  ) : (
                    <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold bg-rose-50 text-rose-700 border border-rose-200">
                      <AlertTriangle className="w-4 h-4 text-rose-600" />
                      <span>Dossier Rejeté / Incomplet</span>
                    </div>
                  )}

                  <button
                    onClick={() => handleToggleAvailability(!currentProviderProfile?.isAvailable)}
                    className={`text-xs font-bold px-3 py-1.5 rounded-xl transition ${
                      currentProviderProfile?.isAvailable 
                        ? 'bg-emerald-100 text-emerald-800 border border-emerald-300' 
                        : 'bg-slate-200 text-slate-700'
                    }`}
                  >
                    {currentProviderProfile?.isAvailable ? '● Disponible' : '○ Occupé'}
                  </button>
                </div>
              </div>

              {/* Formulaire Dossier de Vérification CIN */}
              <div className="mt-6 space-y-4">
                <h3 className="text-sm font-bold text-slate-800 flex items-center gap-2">
                  <Upload className="w-4 h-4 text-emerald-600" />
                  Mise à jour du Dossier CIN & Pièces Officielles (Loi 09-08)
                </h3>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
                  <div>
                    <label className="block text-slate-600 font-semibold mb-1">Numéro de CIN Officiel</label>
                    <input
                      type="text"
                      value={cinForm.cinNumber}
                      onChange={(e) => setCinForm({ ...cinForm, cinNumber: e.target.value })}
                      placeholder="ex: BK123456"
                      className="w-full p-2 border border-slate-300 rounded-lg font-mono font-bold"
                    />
                  </div>
                  <div>
                    <label className="block text-slate-600 font-semibold mb-1">Arrondissement d'intervention</label>
                    <select
                      value={cinForm.district}
                      onChange={(e) => setCinForm({ ...cinForm, district: e.target.value })}
                      className="w-full p-2 border border-slate-300 rounded-lg"
                    >
                      {districts.map(d => (
                        <option key={d.id} value={d.nameFr}>{d.nameFr}</option>
                      ))}
                    </select>
                  </div>
                </div>

                <div className="text-xs">
                  <label className="block text-slate-600 font-semibold mb-1">Bio / Présentation de vos compétences</label>
                  <textarea
                    rows={2}
                    value={cinForm.bio}
                    onChange={(e) => setCinForm({ ...cinForm, bio: e.target.value })}
                    className="w-full p-2 border border-slate-300 rounded-lg"
                  />
                </div>

                {/* Simulation Téléversement S3 sécurisé */}
                <div className="p-4 bg-slate-50 rounded-xl border border-dashed border-slate-300 text-center">
                  <Upload className="w-6 h-6 mx-auto text-slate-400 mb-1" />
                  <span className="text-xs font-semibold text-slate-700 block">
                    Copie Recto/Verso de la CIN (Chiffrement côté serveur AES-256)
                  </span>
                  <span className="text-[11px] text-slate-500 block mt-0.5">
                    Conforme loi marocaine 09-08 (CNDP). Stockage S3 privé avec URLs signées temporaires.
                  </span>
                </div>

                <button
                  onClick={handleSubmitCinVerification}
                  className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 rounded-xl text-xs shadow-sm transition"
                >
                  {t.actions.submitDossier}
                </button>
              </div>
            </div>

            {/* Demandes reçues pour cet artisan depuis la BDD */}
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <div className="flex items-center justify-between pb-3 border-b border-slate-100">
                <h3 className="text-base font-bold text-slate-900">Demandes d'Intervention Reçues ({requests.length})</h3>
                <span className="text-xs text-slate-500">Flux de la base de données</span>
              </div>
              
              {requests.length === 0 ? (
                <p className="text-xs text-slate-400 py-6 text-center">Aucune demande assignée à votre profil pour le moment.</p>
              ) : (
                <div className="space-y-2 mt-4">
                  {requests.map(req => (
                    <div key={req.id} className="p-3 bg-slate-50 rounded-xl border border-slate-200 flex items-center justify-between">
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="font-bold text-xs text-slate-800">{req.title}</span>
                          <span className="text-[10px] font-bold px-2 py-0.5 bg-slate-200 rounded text-slate-800">{req.status}</span>
                        </div>
                        <p className="text-[11px] text-slate-500 mt-0.5">
                          Quartier: {req.casablancaDistrict} • Mode: {req.displacementMode === 'MODE_B_PROVIDER_MOVES' ? "À domicile" : "En atelier"}
                        </p>
                      </div>
                      <button
                        onClick={() => {
                          setSelectedRequest({ request: req });
                          setActiveTab('requests');
                          loadRequestDetail(req.id);
                        }}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-3 py-1.5 rounded-xl transition"
                      >
                        Ouvrir & Chiffrer
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* Gestionnaire du Portfolio dynamique issu de la BDD */}
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <div className="flex items-center justify-between pb-4 border-b border-slate-100">
                <div>
                  <h3 className="text-base font-bold text-slate-900">{t.portfolio.title} ({currentProviderProfile?.portfolio?.length || 0})</h3>
                  <p className="text-xs text-slate-500">Chantiers enregistrés en base de données pour votre vitrine</p>
                </div>
                <button
                  onClick={() => setShowAddPortfolioModal(true)}
                  className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-3 py-1.5 rounded-xl transition flex items-center gap-1.5 shadow-sm"
                >
                  <Plus className="w-3.5 h-3.5" />
                  <span>{t.actions.addPortfolio}</span>
                </button>
              </div>

              {/* Grille des réalisations dynamiques */}
              {(!currentProviderProfile?.portfolio || currentProviderProfile.portfolio.length === 0) ? (
                <div className="py-8 text-center text-xs text-slate-400">
                  Votre portfolio est vide. Cliquez sur "+ Ajouter une réalisation" pour enrichir votre vitrine.
                </div>
              ) : (
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 mt-4">
                  {currentProviderProfile.portfolio.map((item: any) => (
                    <div key={item.id} className="border border-slate-200 rounded-xl overflow-hidden flex flex-col bg-slate-50">
                      <img src={item.imageUrl} alt={item.title} className="h-36 w-full object-cover" />
                      <div className="p-3">
                        <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-700 bg-emerald-100 px-2 py-0.5 rounded">
                          {item.serviceCategory}
                        </span>
                        <h4 className="font-bold text-xs text-slate-900 mt-1">{item.title}</h4>
                        <p className="text-[11px] text-slate-600 mt-0.5 line-clamp-2">{item.description}</p>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 4 : CONSOLE D'ADMINISTRATION & AUDIT LOGS */}
        {/* ================================================================= */}
        {activeTab === 'admin' && (
          <div className="space-y-6">
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <div className="flex items-center justify-between mb-4">
                <div>
                  <h2 className="text-lg font-bold text-slate-900">Console d'Audit & Validation Casablanca</h2>
                  <p className="text-xs text-slate-500">Seuls les profils validés apparaissent dans la recherche publique</p>
                </div>
                <div className="flex items-center gap-2">
                  <span className="px-3 py-1 bg-amber-100 text-amber-900 rounded-full text-xs font-bold">
                    {pendingVerifications.length} dossiers en attente
                  </span>
                  <Link
                    href="/admin"
                    className="bg-slate-900 text-white text-xs font-bold px-3 py-1.5 rounded-xl hover:bg-slate-800 transition"
                  >
                    Console Complète →
                  </Link>
                </div>
              </div>

              {pendingVerifications.length === 0 ? (
                <div className="p-6 bg-slate-50 rounded-xl text-center text-xs text-slate-500">
                  Tous les dossiers d'artisans sont à jour. Aucun profil en attente.
                </div>
              ) : (
                <div className="space-y-3">
                  {pendingVerifications.map((prov) => (
                    <div key={prov.id} className="p-4 bg-slate-50 rounded-xl border border-slate-200 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="font-bold text-sm text-slate-900">{prov.publicName}</span>
                          <span className="text-xs font-mono text-slate-500">CIN: {prov.cinNumber || 'Non renseignée'}</span>
                        </div>
                        <p className="text-xs text-slate-600 mt-0.5">
                          Quartier: {prov.casablancaDistrict} • Métiers: {prov.trades.join(', ')}
                        </p>
                      </div>

                      <div className="flex gap-2">
                        <button
                          onClick={() => handleAdminDecision(prov.id, 'APPROVED')}
                          className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold px-3 py-1.5 rounded-lg"
                        >
                          {t.actions.approve}
                        </button>
                        <button
                          onClick={() => handleAdminDecision(prov.id, 'REJECTED')}
                          className="bg-rose-600 hover:bg-rose-700 text-white text-xs font-semibold px-3 py-1.5 rounded-lg"
                        >
                          {t.actions.reject}
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* Journal d'audit immuable */}
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <h3 className="text-sm font-bold text-slate-900 mb-3">Journal d'Audit des Actions Administratives</h3>
              <div className="space-y-2 max-h-60 overflow-y-auto">
                {auditLogs.map((log) => (
                  <div key={log.id} className="p-2.5 bg-slate-50 rounded-lg text-xs flex items-center justify-between">
                    <div>
                      <span className="font-semibold text-slate-800">{log.action}</span>
                      <span className="text-slate-500 ml-2">par {log.adminName}</span>
                    </div>
                    <span className="text-[11px] text-slate-400 font-mono">{log.createdAt}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 5 : ANALYSE SPATIALE AVANCÉE APACHE SEDONA & SPARK */}
        {/* ================================================================= */}
        {activeTab === 'sedona' && (
          <div className="space-y-8">
            
            {/* Bannière Header Sedona */}
            <div className="bg-gradient-to-r from-purple-950 via-indigo-950 to-slate-900 rounded-3xl p-6 sm:p-8 text-white shadow-xl relative overflow-hidden border border-purple-800/40">
              <div className="absolute top-0 right-0 w-96 h-96 bg-purple-600/10 rounded-full blur-3xl pointer-events-none" />
              <div className="relative z-10 space-y-4">
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <div className="flex items-center gap-2">
                    <span className="px-3 py-1 bg-purple-500/20 text-purple-300 border border-purple-400/30 rounded-full text-xs font-bold flex items-center gap-1.5">
                      <Cpu className="w-3.5 h-3.5 text-purple-400" />
                      Apache Sedona 1.6.0 + Spark 3.5.0
                    </span>
                    <span className="px-3 py-1 bg-emerald-500/20 text-emerald-300 border border-emerald-400/30 rounded-full text-xs font-bold flex items-center gap-1.5">
                      <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
                      Kafka Streaming Actif
                    </span>
                  </div>

                  <button
                    onClick={() => {
                      loadSedonaData();
                      runSedonaKnn(sedonaSelectedK, sedonaSelectedTrade);
                    }}
                    disabled={sedonaLoading}
                    className="flex items-center gap-1.5 px-3 py-1.5 bg-white/10 hover:bg-white/20 text-white rounded-xl text-xs font-bold transition border border-white/15"
                  >
                    <RefreshCw className={`w-3.5 h-3.5 ${sedonaLoading ? 'animate-spin' : ''}`} />
                    <span>Rafraîchir les calculs</span>
                  </button>
                </div>

                <div>
                  <h1 className="text-2xl sm:text-3xl font-black tracking-tight text-white flex items-center gap-2">
                    <span>{t.sedonaTitle}</span>
                  </h1>
                  <p className="text-purple-200/80 text-xs sm:text-sm mt-1 max-w-2xl leading-relaxed">
                    {t.sedonaSubtitle}. Pipeline de streaming distribué consommant les événements Kafka en temps réel et appliquant les algorithmes spatiaux PostGIS / Sedona (KNN, ST_Contains, ST_DistanceSphere, DBSCAN).
                  </p>
                </div>

                {/* Topics Kafka & Specs */}
                <div className="pt-2 flex flex-wrap items-center gap-2 text-[11px] text-purple-300">
                  <span className="text-purple-400 font-semibold">Topics Kafka surveillés :</span>
                  {(sedonaStatus?.kafkaTopicsMonitored || ['lmaw9af.requests.created', 'lmaw9af.quotes.accepted', 'lmaw9af.requests.closed']).map((topic: string) => (
                    <code key={topic} className="px-2 py-0.5 bg-black/40 rounded text-purple-200 border border-purple-500/20">
                      {topic}
                    </code>
                  ))}
                </div>
              </div>
            </div>

            {/* 4 KPIs Spatiaux Clés */}
            <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
              <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-xs font-bold text-slate-500">Points Chauds (Hotspots)</span>
                  <div className="p-2 bg-rose-50 text-rose-600 rounded-xl">
                    <Flame className="w-4 h-4" />
                  </div>
                </div>
                <div className="text-2xl font-black text-rose-600">
                  {sedonaHeatmap?.features ? sedonaHeatmap.features.filter((f: any) => f.properties.isHotspot).length : 3}
                </div>
                <p className="text-[11px] text-slate-500 mt-1">Arrondissements en forte tension de demande</p>
              </div>

              <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-xs font-bold text-slate-500">Arrondissements Modélisés</span>
                  <div className="p-2 bg-purple-50 text-purple-600 rounded-xl">
                    <Layers className="w-4 h-4" />
                  </div>
                </div>
                <div className="text-2xl font-black text-purple-700">
                  {sedonaHeatmap?.features ? sedonaHeatmap.features.length : 16}
                </div>
                <p className="text-[11px] text-slate-500 mt-1">Polygones WKT ~500m (SRID: 4326)</p>
              </div>

              <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-xs font-bold text-slate-500">Clusters Spatiaux DBSCAN</span>
                  <div className="p-2 bg-indigo-50 text-indigo-600 rounded-xl">
                    <Activity className="w-4 h-4" />
                  </div>
                </div>
                <div className="text-2xl font-black text-indigo-700">
                  {sedonaClusters?.totalClusters || 3}
                </div>
                <p className="text-[11px] text-slate-500 mt-1">Pôles d'artisans (Rayon ε = 2 km)</p>
              </div>

              <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-xs font-bold text-slate-500">Micro-batch Streaming</span>
                  <div className="p-2 bg-emerald-50 text-emerald-600 rounded-xl">
                    <Clock className="w-4 h-4" />
                  </div>
                </div>
                <div className="text-2xl font-black text-emerald-700">
                  30s
                </div>
                <p className="text-[11px] text-slate-500 mt-1">Fenêtre glissante Spark Structured</p>
              </div>
            </div>

            {/* SECTION 1 : CARTE THERMIQUE DE LA DEMANDE & HOTSPOTS SPATIAUX */}
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-2 pb-3 border-b border-slate-100">
                <div>
                  <h2 className="text-base font-bold text-slate-900 flex items-center gap-2">
                    <Flame className="w-4 h-4 text-rose-500" />
                    <span>{t.sedonaHeatmapTitle}</span>
                  </h2>
                  <p className="text-xs text-slate-500">
                    Calculé en continu par Apache Sedona via <code className="bg-slate-100 px-1 py-0.5 rounded text-purple-700">ST_Contains(district_polygon, request_point)</code>
                  </p>
                </div>
                <span className="text-[11px] text-slate-400 font-mono">
                  Méthode : Densité par polygone WKT
                </span>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-3">
                {(sedonaHeatmap?.features || []).map((feat: any) => {
                  const p = feat.properties;
                  const isHot = p.isHotspot;
                  return (
                    <div
                      key={p.districtId}
                      className={`p-4 rounded-xl border transition ${
                        isHot
                          ? 'border-rose-300 bg-rose-50/50 shadow-sm'
                          : 'border-slate-200 bg-slate-50/40 hover:bg-slate-50'
                      }`}
                    >
                      <div className="flex items-start justify-between gap-1 mb-2">
                        <div>
                          <h4 className="font-bold text-slate-900 text-sm">{p.nameFr}</h4>
                          <span className="text-[11px] text-slate-500 font-arabic">{p.nameAr}</span>
                        </div>
                        {isHot ? (
                          <span className="px-2 py-0.5 bg-rose-600 text-white rounded-full text-[10px] font-bold flex items-center gap-1 shadow-sm">
                            <Flame className="w-3 h-3" />
                            {t.sedonaHotspot}
                          </span>
                        ) : (
                          <span className="px-2 py-0.5 bg-slate-100 text-slate-600 rounded-full text-[10px] font-bold">
                            {t.sedonaNormal}
                          </span>
                        )}
                      </div>

                      <div className="mt-3 grid grid-cols-2 gap-2 text-xs">
                        <div className="p-2 bg-white rounded-lg border border-slate-100">
                          <span className="text-[10px] text-slate-400 block font-medium">Demandes</span>
                          <span className="text-base font-black text-slate-800">{p.requestCount}</span>
                        </div>
                        <div className="p-2 bg-white rounded-lg border border-slate-100">
                          <span className="text-[10px] text-slate-400 block font-medium">Artisans</span>
                          <span className="text-base font-black text-emerald-700">{p.providerCount}</span>
                        </div>
                      </div>

                      <div className="mt-3 flex items-center justify-between text-[11px] text-slate-500 pt-2 border-t border-slate-100">
                        <span className="font-medium text-slate-600">Zone {p.zone}</span>
                        <span className={`font-bold ${isHot ? 'text-rose-600' : 'text-slate-500'}`}>
                          {p.demandIntensity === 'HIGH' ? t.sedonaHighDemand : p.demandIntensity === 'MEDIUM' ? t.sedonaMediumDemand : t.sedonaLowDemand}
                        </span>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            {/* SECTION 2 : SIMULATEUR DE REQUÊTE SPATIALE KNN (K-NEAREST NEIGHBORS) */}
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-2 pb-3 border-b border-slate-100">
                <div>
                  <h2 className="text-base font-bold text-slate-900 flex items-center gap-2">
                    <Navigation className="w-4 h-4 text-purple-600" />
                    <span>{t.sedonaKnnTitle} (K-Nearest Neighbors)</span>
                  </h2>
                  <p className="text-xs text-slate-500">
                    Trouve les K artisans les plus proches par calcul géodésique précis via l'opérateur spatial Sedona
                  </p>
                </div>
                <span className="px-2.5 py-1 bg-purple-50 text-purple-700 rounded-lg text-xs font-bold">
                  K sélectionné = {sedonaSelectedK}
                </span>
              </div>

              {/* Contrôles du simulateur KNN */}
              <div className="flex flex-wrap items-center gap-3 p-4 bg-slate-50 rounded-xl border border-slate-200 text-xs">
                <div className="flex items-center gap-2">
                  <label className="font-bold text-slate-700">Corps de métier :</label>
                  <select
                    value={sedonaSelectedTrade}
                    onChange={(e) => {
                      setSedonaSelectedTrade(e.target.value);
                      runSedonaKnn(sedonaSelectedK, e.target.value);
                    }}
                    className="p-2 border border-slate-300 rounded-lg bg-white font-medium"
                  >
                    <option value="">Tous les métiers</option>
                    {categories.map((c: any) => (
                      <option key={c.id} value={c.nameFr}>{c.nameFr}</option>
                    ))}
                  </select>
                </div>

                <div className="flex items-center gap-2">
                  <label className="font-bold text-slate-700">Nombre K de voisins :</label>
                  <div className="flex items-center gap-1">
                    {[1, 3, 5, 10].map((kVal) => (
                      <button
                        key={kVal}
                        onClick={() => {
                          setSedonaSelectedK(kVal);
                          runSedonaKnn(kVal, sedonaSelectedTrade);
                        }}
                        className={`px-3 py-1.5 rounded-lg font-bold text-xs transition ${
                          sedonaSelectedK === kVal
                            ? 'bg-purple-600 text-white shadow-sm'
                            : 'bg-white text-slate-700 border border-slate-200 hover:bg-slate-100'
                        }`}
                      >
                        K = {kVal}
                      </button>
                    ))}
                  </div>
                </div>

                <button
                  onClick={() => runSedonaKnn(sedonaSelectedK, sedonaSelectedTrade)}
                  className="ml-auto px-4 py-2 bg-purple-600 hover:bg-purple-700 text-white font-bold rounded-lg transition"
                >
                  Exécuter KNN
                </button>
              </div>

              {/* Requête SQL Sedona Exécutée */}
              <div className="p-3 bg-slate-900 rounded-xl text-purple-300 font-mono text-[11px] overflow-x-auto border border-slate-800">
                <span className="text-slate-400 select-none">-- Requête Apache Sedona Spatial SQL exécutée :</span>
                <p className="mt-1 text-emerald-400">
                  {sedonaKnn?.sedonaQuery || `SELECT p.*, ST_Distance(ST_Point(p.lon, p.lat)::geography, ST_Point(-7.638, 33.588)::geography) AS distance FROM providers p ORDER BY distance LIMIT ${sedonaSelectedK};`}
                </p>
              </div>

              {/* Résultats KNN */}
              <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-3">
                {(sedonaKnn?.results || []).map((prov: any, idx: number) => (
                  <div key={prov.id} className="p-4 rounded-xl border border-slate-200 bg-white shadow-sm space-y-2">
                    <div className="flex items-center gap-3">
                      <div className="w-8 h-8 rounded-full bg-purple-100 text-purple-700 flex items-center justify-center font-black text-xs">
                        #{idx + 1}
                      </div>
                      <div>
                        <h4 className="font-bold text-slate-900 text-xs sm:text-sm">{prov.publicName}</h4>
                        <span className="text-[11px] text-slate-500">{prov.casablancaDistrict}</span>
                      </div>
                    </div>

                    <div className="flex items-center justify-between text-xs pt-2 border-t border-slate-100">
                      <span className="text-slate-500 font-medium">Distance géodésique</span>
                      <span className="font-bold text-purple-700">{prov.distanceKm} km</span>
                    </div>

                    <div className="flex items-center justify-between text-xs">
                      <span className="text-slate-500 font-medium">Temps trajet estimé</span>
                      <span className="font-bold text-slate-800">{prov.drivingEstimate?.durationMinutes || 12} min</span>
                    </div>

                    <div className="flex flex-wrap gap-1 pt-1">
                      {prov.trades.map((t: string) => (
                        <span key={t} className="px-2 py-0.5 bg-slate-100 text-slate-700 rounded text-[10px] font-medium">
                          {t}
                        </span>
                      ))}
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* SECTION 3 & 4 : CLUSTERS DBSCAN & MATRICE DES DISTANCES */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
              
              {/* Clusters Spatiaux DBSCAN */}
              <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-4">
                <div className="pb-3 border-b border-slate-100">
                  <h2 className="text-base font-bold text-slate-900 flex items-center gap-2">
                    <Activity className="w-4 h-4 text-indigo-600" />
                    <span>{t.sedonaClusters} (DBSCAN)</span>
                  </h2>
                  <p className="text-xs text-slate-500">
                    Partitionnement spatial automatique des artisans avec <code className="bg-slate-100 px-1 py-0.5 rounded text-indigo-700">ST_ClusterDBSCAN(eps := 2000m)</code>
                  </p>
                </div>

                <div className="space-y-3">
                  {(sedonaClusters?.clusters || []).map((cluster: any) => (
                    <div key={cluster.clusterId} className="p-4 rounded-xl border border-indigo-100 bg-indigo-50/30 space-y-2">
                      <div className="flex items-center justify-between">
                        <span className="font-bold text-slate-900 text-xs sm:text-sm">
                          Cluster #{cluster.clusterId} — {cluster.name}
                        </span>
                        <span className="px-2 py-0.5 bg-indigo-600 text-white rounded-full text-[10px] font-bold">
                          {cluster.providerCount} artisans
                        </span>
                      </div>

                      <div className="text-[11px] text-slate-600 flex items-center justify-between">
                        <span>Centroïde spatial :</span>
                        <code className="text-slate-700 bg-white px-1.5 py-0.5 rounded border border-indigo-100">
                          {cluster.centroid.lat.toFixed(4)}, {cluster.centroid.lon.toFixed(4)}
                        </code>
                      </div>

                      <div className="flex flex-wrap gap-1 pt-1">
                        {cluster.trades.map((tr: string) => (
                          <span key={tr} className="px-2 py-0.5 bg-white text-indigo-800 rounded text-[10px] font-semibold border border-indigo-200">
                            {tr}
                          </span>
                        ))}
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              {/* Matrice des Distances Inter-Quartiers */}
              <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-4">
                <div className="pb-3 border-b border-slate-100">
                  <h2 className="text-base font-bold text-slate-900 flex items-center gap-2">
                    <Radar className="w-4 h-4 text-purple-600" />
                    <span>{t.sedonaTravelMatrix}</span>
                  </h2>
                  <p className="text-xs text-slate-500">
                    Calcul géodésique 16×16 via <code className="bg-slate-100 px-1 py-0.5 rounded text-purple-700">ST_DistanceSphere</code>
                  </p>
                </div>

                {/* Sélecteur de Paire de Quartiers */}
                <div className="grid grid-cols-2 gap-3 p-3 bg-slate-50 rounded-xl border border-slate-200 text-xs">
                  <div>
                    <label className="block text-slate-600 font-bold mb-1">Arrondissement Départ :</label>
                    <select
                      value={sedonaMatrixFrom}
                      onChange={(e) => setSedonaMatrixFrom(e.target.value)}
                      className="w-full p-2 border border-slate-300 rounded-lg bg-white font-medium"
                    >
                      {districts.map((d: any) => (
                        <option key={d.id} value={d.id}>{d.nameFr}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="block text-slate-600 font-bold mb-1">Arrondissement Destination :</label>
                    <select
                      value={sedonaMatrixTo}
                      onChange={(e) => setSedonaMatrixTo(e.target.value)}
                      className="w-full p-2 border border-slate-300 rounded-lg bg-white font-medium"
                    >
                      {districts.map((d: any) => (
                        <option key={d.id} value={d.id}>{d.nameFr}</option>
                      ))}
                    </select>
                  </div>
                </div>

                {/* Résultat Calculé par Sedona */}
                {sedonaMatrix?.matrix && (
                  <div className="p-4 bg-purple-50 rounded-xl border border-purple-200 space-y-3">
                    <div className="flex items-center justify-between text-xs">
                      <span className="text-purple-900 font-bold">Distance géodésique Sedona :</span>
                      <span className="text-lg font-black text-purple-900">
                        {sedonaMatrix.matrix[sedonaMatrixFrom]?.[sedonaMatrixTo] ?? 0} km
                      </span>
                    </div>

                    <div className="grid grid-cols-2 gap-2 text-xs pt-2 border-t border-purple-200/60">
                      <div>
                        <span className="text-[10px] text-purple-700 block font-medium">Temps moyen voiture :</span>
                        <span className="font-bold text-slate-800">
                          {Math.max(8, Math.round(((sedonaMatrix.matrix[sedonaMatrixFrom]?.[sedonaMatrixTo] || 1) * 1.32 / 24) * 60))} min
                        </span>
                      </div>
                      <div>
                        <span className="text-[10px] text-purple-700 block font-medium">Frais déplacement barème :</span>
                        <span className="font-bold text-emerald-700">
                          {(sedonaMatrix.matrix[sedonaMatrixFrom]?.[sedonaMatrixTo] || 0) <= 3 ? 30 : (sedonaMatrix.matrix[sedonaMatrixFrom]?.[sedonaMatrixTo] || 0) <= 8 ? 50 : 70} MAD
                        </span>
                      </div>
                    </div>
                  </div>
                )}
              </div>

            </div>

          </div>
        )}

      </main>

      {/* ================================================================= */}
      {/* MODAL 1 : CRÉATION DE DEMANDE PAR LE CLIENT */}
      {/* ================================================================= */}
      {showNewRequestModal && targetProviderForRequest && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-lg w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <h3 className="text-base font-bold text-slate-900">
                Demander une prestation à {targetProviderForRequest.publicName}
              </h3>
              <button 
                onClick={() => setShowNewRequestModal(false)}
                className="text-slate-400 hover:text-slate-600 text-sm font-bold"
              >
                ✕
              </button>
            </div>

            <form onSubmit={handleCreateRequest} className="space-y-3 text-xs">
              <div>
                <label className="block text-slate-700 font-semibold mb-1">Catégorie du besoin (BDD)</label>
                <select
                  value={requestForm.serviceCategory}
                  onChange={(e) => setRequestForm({ ...requestForm, serviceCategory: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                >
                  {categories.map(c => (
                    <option key={c.id} value={c.nameFr}>{locale === 'ar' ? c.nameAr : c.nameFr}</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Titre du besoin</label>
                <input
                  type="text"
                  required
                  placeholder="ex: Réparation fuite évier cuisine"
                  value={requestForm.title}
                  onChange={(e) => setRequestForm({ ...requestForm, title: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Description détaillée</label>
                <textarea
                  required
                  rows={2}
                  placeholder="Décrivez les symptômes, l'urgence et le matériel en place..."
                  value={requestForm.description}
                  onChange={(e) => setRequestForm({ ...requestForm, description: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">{t.modes.title}</label>
                <select
                  value={requestForm.displacementMode}
                  onChange={(e) => setRequestForm({ ...requestForm, displacementMode: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                >
                  <option value="MODE_B_PROVIDER_MOVES">{t.modes.modeB}</option>
                  <option value="MODE_A_CLIENT_MOVES">{t.modes.modeA}</option>
                  <option value="NO_TRAVEL">{t.modes.noTravel}</option>
                </select>
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="block text-slate-700 font-semibold mb-1">Arrondissement (Casablanca)</label>
                  <select
                    value={requestForm.casablancaDistrict}
                    onChange={(e) => setRequestForm({ ...requestForm, casablancaDistrict: e.target.value })}
                    className="w-full p-2.5 border border-slate-300 rounded-xl"
                  >
                    {districts.map(d => (
                      <option key={d.id} value={d.nameFr}>{d.nameFr}</option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="block text-slate-700 font-semibold mb-1">Créneau souhaité</label>
                  <input
                    type="datetime-local"
                    value={requestForm.scheduledAt}
                    onChange={(e) => setRequestForm({ ...requestForm, scheduledAt: e.target.value })}
                    className="w-full p-2.5 border border-slate-300 rounded-xl"
                  />
                </div>
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Adresse exacte (Masquée avant validation du devis)</label>
                <input
                  type="text"
                  value={requestForm.exactAddress}
                  onChange={(e) => setRequestForm({ ...requestForm, exactAddress: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div className="p-3 bg-emerald-50 text-emerald-800 rounded-xl text-[11px] leading-relaxed">
                ℹ️ L'artisan vous répondra avec un devis chiffré (Main d'œuvre + Déplacement). L'adresse ne lui sera communiquée qu'une fois ce devis accepté.
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowNewRequestModal(false)}
                  className="px-4 py-2 text-slate-600 hover:bg-slate-100 rounded-xl text-xs font-semibold"
                >
                  Annuler
                </button>
                <button
                  type="submit"
                  className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold px-4 py-2 rounded-xl text-xs shadow-sm"
                >
                  Envoyer la demande
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================================================================= */}
      {/* MODAL 2 : PROFIL DÉTAILLÉ DE L'ARTISAN & PORTFOLIO */}
      {/* ================================================================= */}
      {providerDetailModal && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-2xl w-full p-6 shadow-2xl max-h-[90vh] overflow-y-auto space-y-4">
            <div className="flex items-start justify-between pb-4 border-b border-slate-100">
              <div className="flex items-center gap-3">
                <img 
                  src={providerDetailModal.avatarUrl || `https://api.dicebear.com/7.x/initials/svg?seed=${encodeURIComponent(providerDetailModal.publicName)}`} 
                  alt={providerDetailModal.publicName}
                  className="w-16 h-16 rounded-2xl object-cover border border-slate-200 bg-slate-100"
                />
                <div>
                  <h3 className="text-lg font-bold text-slate-900">{providerDetailModal.publicName}</h3>
                  <div className="flex items-center gap-2 mt-1">
                    <span className="inline-flex items-center gap-1 text-xs font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-md">
                      <ShieldCheck className="w-3.5 h-3.5 text-emerald-600" />
                      Vérifié CNDP
                    </span>
                    <span className="text-xs text-slate-500">• {providerDetailModal.casablancaDistrict}</span>
                  </div>
                </div>
              </div>
              <button onClick={() => setProviderDetailModal(null)} className="text-slate-400 hover:text-slate-600 text-sm font-bold">
                ✕
              </button>
            </div>

            <div className="space-y-4 text-xs">
              <div>
                <h4 className="font-bold text-slate-900 mb-1">Présentation & Spécialités</h4>
                <p className="text-slate-600 leading-relaxed">{providerDetailModal.bio}</p>
              </div>

              {/* Réalisations */}
              {providerDetailModal.portfolio && providerDetailModal.portfolio.length > 0 && (
                <div>
                  <h4 className="font-bold text-slate-900 mb-2">Portfolio de Chantiers</h4>
                  <div className="grid grid-cols-2 gap-3">
                    {providerDetailModal.portfolio.map((p: any) => (
                      <div key={p.id} className="border border-slate-200 rounded-xl overflow-hidden bg-slate-50">
                        <img src={p.imageUrl} alt={p.title} className="h-32 w-full object-cover" />
                        <div className="p-2.5">
                          <h5 className="font-bold text-slate-900">{p.title}</h5>
                          <p className="text-slate-500 text-[11px] line-clamp-2 mt-0.5">{p.description}</p>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {/* Avis Clients */}
              <div>
                <h4 className="font-bold text-slate-900 mb-2">Avis des Clients Vérifiés ({providerReviews.length})</h4>
                {providerReviews.length === 0 ? (
                  <p className="text-slate-400 italic">Aucun avis encore déposé.</p>
                ) : (
                  <div className="space-y-2">
                    {providerReviews.map((rev) => (
                      <div key={rev.id} className="p-3 bg-slate-50 rounded-xl border border-slate-200">
                        <div className="flex items-center justify-between mb-1">
                          <span className="font-bold text-slate-800">{rev.clientName}</span>
                          <div className="flex items-center gap-0.5">
                            {[...Array(5)].map((_, i) => (
                              <Star 
                                key={i} 
                                className={`w-3 h-3 ${i < rev.rating ? 'text-amber-500 fill-amber-500' : 'text-slate-300'}`} 
                              />
                            ))}
                          </div>
                        </div>
                        <p className="text-slate-600">{rev.comment}</p>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>

            <div className="pt-3 border-t border-slate-100 flex justify-end gap-2">
              <button
                onClick={() => setProviderDetailModal(null)}
                className="px-4 py-2 text-slate-600 hover:bg-slate-100 rounded-xl text-xs font-semibold"
              >
                Fermer
              </button>
              <button
                onClick={() => {
                  const p = providerDetailModal;
                  setProviderDetailModal(null);
                  setTargetProviderForRequest(p);
                  setShowNewRequestModal(true);
                }}
                className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold px-4 py-2 rounded-xl text-xs shadow-sm"
              >
                Demander une prestation
              </button>
            </div>
          </div>
        </div>
      )}

      {/* ================================================================= */}
      {/* MODAL 3 : NOTATION & AVIS CLIENT */}
      {/* ================================================================= */}
      {showReviewModal && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <h3 className="text-base font-bold text-slate-900">{t.reviews.title}</h3>
              <button onClick={() => setShowReviewModal(false)} className="text-slate-400 hover:text-slate-600 text-sm font-bold">
                ✕
              </button>
            </div>

            <p className="text-xs text-slate-500">{t.reviews.subtitle}</p>

            <form onSubmit={handleSubmitReview} className="space-y-4 text-xs">
              <div>
                <label className="block text-slate-700 font-bold mb-2">{t.reviews.ratingLabel}</label>
                <div className="flex items-center gap-2">
                  {[1, 2, 3, 4, 5].map((star) => (
                    <button
                      key={star}
                      type="button"
                      onClick={() => setReviewForm({ ...reviewForm, rating: star })}
                      className="p-1 hover:scale-110 transition"
                    >
                      <Star className={`w-6 h-6 ${star <= reviewForm.rating ? 'text-amber-500 fill-amber-500' : 'text-slate-300'}`} />
                    </button>
                  ))}
                  <span className="font-bold text-sm text-slate-800 ml-2">{reviewForm.rating} / 5</span>
                </div>
              </div>

              <div>
                <label className="block text-slate-700 font-bold mb-1">{t.reviews.commentLabel}</label>
                <textarea
                  rows={3}
                  required
                  value={reviewForm.comment}
                  onChange={(e) => setReviewForm({ ...reviewForm, comment: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                  placeholder="Partagez votre expérience sur la ponctualité, la qualité du travail et le respect du devis..."
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowReviewModal(false)}
                  className="px-4 py-2 text-slate-600 hover:bg-slate-100 rounded-xl text-xs font-semibold"
                >
                  Plus tard
                </button>
                <button
                  type="submit"
                  className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold px-4 py-2 rounded-xl text-xs shadow-sm"
                >
                  {t.reviews.submit}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================================================================= */}
      {/* MODAL 4 : CALCULATEUR D'ITINÉRAIRE URBAIN CASABLANCA */}
      {/* ================================================================= */}
      {showTripEstimatorModal && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <h3 className="text-base font-bold text-slate-900 flex items-center gap-2">
                <Calculator className="w-4 h-4 text-emerald-600" />
                {t.tripEstimator.title}
              </h3>
              <button onClick={() => setShowTripEstimatorModal(false)} className="text-slate-400 hover:text-slate-600 text-sm font-bold">
                ✕
              </button>
            </div>

            <div className="space-y-3 text-xs">
              <div>
                <label className="block text-slate-600 font-semibold mb-1">{t.tripEstimator.origin}</label>
                <select
                  value={tripForm.originDistrict}
                  onChange={(e) => setTripForm({ ...tripForm, originDistrict: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                >
                  {districts.map(d => (
                    <option key={d.id} value={d.id}>{d.nameFr} ({d.zone})</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-slate-600 font-semibold mb-1">{t.tripEstimator.destination}</label>
                <select
                  value={tripForm.destDistrict}
                  onChange={(e) => setTripForm({ ...tripForm, destDistrict: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                >
                  {districts.map(d => (
                    <option key={d.id} value={d.id}>{d.nameFr} ({d.zone})</option>
                  ))}
                </select>
              </div>

              <button
                onClick={handleCalculateTrip}
                disabled={isCalculatingTrip}
                className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 rounded-xl transition shadow-sm"
              >
                {isCalculatingTrip ? 'Calcul en cours...' : t.tripEstimator.calculate}
              </button>

              {tripResult && (
                <div className="p-4 bg-emerald-50 rounded-2xl border border-emerald-200 mt-3 space-y-2">
                  <div className="flex justify-between">
                    <span className="text-slate-600">{t.tripEstimator.crowDistance}</span>
                    <span className="font-bold text-slate-900">{tripResult.crowDistanceKm} km</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="text-slate-600">{t.tripEstimator.drivingDistance}</span>
                    <span className="font-bold text-slate-900">{tripResult.drivingDistanceKm} km</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="text-slate-600">{t.tripEstimator.drivingDuration}</span>
                    <span className="font-bold text-slate-900">{tripResult.durationMinutes} minutes</span>
                  </div>
                  <div className="flex justify-between pt-2 border-t border-emerald-200 text-sm">
                    <span className="font-bold text-emerald-900">{t.tripEstimator.suggestedCost}</span>
                    <span className="font-black text-emerald-800 text-base">{tripResult.suggestedTravelCostMad} MAD</span>
                  </div>
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {/* ================================================================= */}
      {/* MODAL 5 : INSCRIPTION RAPIDE (NOUVEAU MEMBRE) */}
      {/* ================================================================= */}
      {showRegisterModal && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <h3 className="text-base font-bold text-slate-900">Inscription — Rejoindre Lmaw9af</h3>
              <button onClick={() => setShowRegisterModal(false)} className="text-slate-400 hover:text-slate-600 text-sm font-bold">
                ✕
              </button>
            </div>

            <form onSubmit={handleRegister} className="space-y-3 text-xs">
              <div>
                <label className="block text-slate-700 font-semibold mb-1">Nom complet</label>
                <input
                  type="text"
                  required
                  placeholder="ex: Youssef El Amrani"
                  value={registerForm.fullName}
                  onChange={(e) => setRegisterForm({ ...registerForm, fullName: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Adresse Email</label>
                <input
                  type="email"
                  required
                  placeholder="youssef@example.com"
                  value={registerForm.email}
                  onChange={(e) => setRegisterForm({ ...registerForm, email: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Numéro Mobile Maroc (+212)</label>
                <input
                  type="tel"
                  required
                  value={registerForm.phone}
                  onChange={(e) => setRegisterForm({ ...registerForm, phone: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl font-mono"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Choix du Rôle (Immuable)</label>
                <div className="grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={() => setRegisterForm({ ...registerForm, role: 'CLIENT' })}
                    className={`p-2.5 rounded-xl border text-center font-bold ${
                      registerForm.role === 'CLIENT' ? 'border-emerald-600 bg-emerald-50 text-emerald-800' : 'border-slate-200 text-slate-600'
                    }`}
                  >
                    Client
                  </button>
                  <button
                    type="button"
                    onClick={() => setRegisterForm({ ...registerForm, role: 'PROVIDER' })}
                    className={`p-2.5 rounded-xl border text-center font-bold ${
                      registerForm.role === 'PROVIDER' ? 'border-emerald-600 bg-emerald-50 text-emerald-800' : 'border-slate-200 text-slate-600'
                    }`}
                  >
                    Artisan / Prestataire
                  </button>
                </div>
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Quartier d'attache (Casablanca)</label>
                <select
                  value={registerForm.district}
                  onChange={(e) => setRegisterForm({ ...registerForm, district: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                >
                  {districts.map(d => (
                    <option key={d.id} value={d.nameFr}>{d.nameFr}</option>
                  ))}
                </select>
              </div>

              <button
                type="submit"
                className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 rounded-xl text-xs shadow-sm transition"
              >
                Créer mon compte
              </button>
            </form>
          </div>
        </div>
      )}

      {/* ================================================================= */}
      {/* MODAL 6 : AJOUT PROJET PORTFOLIO (ENREGISTRÉ DANS LA BDD) */}
      {/* ================================================================= */}
      {showAddPortfolioModal && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <h3 className="text-base font-bold text-slate-900">{t.portfolio.addTitle}</h3>
              <button onClick={() => setShowAddPortfolioModal(false)} className="text-slate-400 hover:text-slate-600 text-sm font-bold">
                ✕
              </button>
            </div>

            <form onSubmit={handleAddPortfolio} className="space-y-3 text-xs">
              <div>
                <label className="block text-slate-700 font-semibold mb-1">{t.portfolio.projectTitle}</label>
                <input
                  type="text"
                  required
                  placeholder="ex: Remplacement chauffe-eau Bourgogne"
                  value={portfolioForm.title}
                  onChange={(e) => setPortfolioForm({ ...portfolioForm, title: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Catégorie du chantier</label>
                <select
                  value={portfolioForm.serviceCategory}
                  onChange={(e) => setPortfolioForm({ ...portfolioForm, serviceCategory: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                >
                  {categories.map(c => (
                    <option key={c.id} value={c.nameFr}>{locale === 'ar' ? c.nameAr : c.nameFr}</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">{t.portfolio.description}</label>
                <textarea
                  rows={2}
                  value={portfolioForm.description}
                  onChange={(e) => setPortfolioForm({ ...portfolioForm, description: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">{t.portfolio.imageUrl}</label>
                <input
                  type="url"
                  value={portfolioForm.imageUrl}
                  onChange={(e) => setPortfolioForm({ ...portfolioForm, imageUrl: e.target.value })}
                  className="w-full p-2.5 border border-slate-300 rounded-xl"
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddPortfolioModal(false)}
                  className="px-4 py-2 text-slate-600 hover:bg-slate-100 rounded-xl text-xs font-semibold"
                >
                  Annuler
                </button>
                <button
                  type="submit"
                  className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold px-4 py-2 rounded-xl text-xs shadow-sm"
                >
                  {t.portfolio.save}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================================================================= */}
      {/* MODAL 7 : REFUS / DEMANDE DE RÉVISION DE DEVIS */}
      {/* ================================================================= */}
      {showRejectQuoteModal && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <h3 className="text-base font-bold text-slate-900">Refuser le devis ou demander une révision</h3>
              <button onClick={() => setShowRejectQuoteModal(false)} className="text-slate-400 hover:text-slate-600 text-sm font-bold">
                ✕
              </button>
            </div>

            <p className="text-xs text-slate-500">
              Expliquez à l'artisan ce que vous souhaitez ajuster (prix de la main d'œuvre, matériel ou date d'intervention).
            </p>

            <textarea
              rows={3}
              value={rejectReason}
              onChange={(e) => setRejectReason(e.target.value)}
              placeholder="ex: Le montant du déplacement me semble élevé par rapport au quartier Bourgogne..."
              className="w-full p-2.5 border border-slate-300 rounded-xl text-xs"
            />

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setShowRejectQuoteModal(false)}
                className="px-4 py-2 text-slate-600 hover:bg-slate-100 rounded-xl text-xs font-semibold"
              >
                Annuler
              </button>
              <button
                type="button"
                onClick={handleRejectQuote}
                className="bg-rose-600 hover:bg-rose-700 text-white font-bold px-4 py-2 rounded-xl text-xs shadow-sm"
              >
                Confirmer le refus
              </button>
            </div>
          </div>
        </div>
      )}

    </div>
  );
}
