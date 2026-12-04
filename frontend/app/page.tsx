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
  Briefcase
} from 'lucide-react';
import { translations, Locale } from './i18n';

const API_BASE = 'http://localhost:4000/api/v1';

export default function Lmaw9afApp() {
  const [locale, setLocale] = useState<Locale>('fr');
  const t = translations[locale];
  const isRtl = locale === 'ar';

  // Session & Rôle
  const [currentUser, setCurrentUser] = useState<any>({
    id: 'usr_client_fatima',
    email: 'fatima.zahra@gmail.com',
    fullName: 'Fatima Zahra Benjelloun',
    role: 'CLIENT',
    token: ''
  });

  // Navigation tabs
  const [activeTab, setActiveTab] = useState<'search' | 'requests' | 'provider' | 'admin'>('search');

  // Filtres de recherche
  const [districts, setDistricts] = useState<any[]>([]);
  const [selectedDistrict, setSelectedDistrict] = useState<string>('');
  const [selectedTrade, setSelectedTrade] = useState<string>('');
  const [gpsActive, setGpsActive] = useState<boolean>(true);
  const [providers, setProviders] = useState<any[]>([]);
  const [selectedProvider, setSelectedProvider] = useState<any | null>(null);

  // État des demandes & devis
  const [requests, setRequests] = useState<any[]>([]);
  const [selectedRequest, setSelectedRequest] = useState<any | null>(null);
  const [messages, setMessages] = useState<any[]>([]);
  const [newMessage, setNewMessage] = useState<string>('');

  // Modal Nouvelle Demande
  const [showNewRequestModal, setShowNewRequestModal] = useState<boolean>(false);
  const [targetProviderForRequest, setTargetProviderForRequest] = useState<any | null>(null);
  const [requestForm, setRequestForm] = useState({
    title: '',
    description: '',
    serviceCategory: 'Plomberie',
    displacementMode: 'MODE_B_PROVIDER_MOVES',
    casablancaDistrict: 'Bourgogne',
    exactAddress: '14 Rue Taha Houceine, Résidence Al Manar 3ème étage, Casablanca',
    scheduledAt: '2026-10-30T10:00'
  });

  // Formulaire Émission Devis (Artisan)
  const [quoteForm, setQuoteForm] = useState({
    laborPrice: 150,
    travelPrice: 40,
    materialCost: 50,
    estimatedDuration: '1 heure',
    notes: 'Comprend la main d\'œuvre et les fournitures de base.'
  });

  // Formulaire Dossier CIN (Artisan)
  const [cinForm, setCinForm] = useState({
    cinNumber: 'BK998877',
    trades: 'Plomberie',
    district: 'Maârif',
    bio: 'Artisan qualifié et disponible dans tout le Grand Casablanca.',
    hourlyRate: 150
  });

  // Admin Data
  const [pendingVerifications, setPendingVerifications] = useState<any[]>([]);
  const [auditLogs, setAuditLogs] = useState<any[]>([]);

  // Notif message
  const [bannerAlert, setBannerAlert] = useState<string | null>(null);

  const showAlert = (msg: string) => {
    setBannerAlert(msg);
    setTimeout(() => setBannerAlert(null), 5000);
  };

  // Chargement initial
  useEffect(() => {
    loadDistricts();
    loadProviders();
  }, [selectedTrade, selectedDistrict, gpsActive]);

  useEffect(() => {
    if (activeTab === 'requests') loadRequests();
    if (activeTab === 'admin') loadAdminData();
  }, [activeTab, currentUser]);

  // Récupération des quartiers de Casablanca
  const loadDistricts = async () => {
    try {
      const res = await fetch(`${API_BASE}/geo/casablanca/districts`);
      const data = await res.json();
      setDistricts(data);
    } catch (e) {
      console.error(e);
    }
  };

  // Recherche prestataires validés
  const loadProviders = async () => {
    try {
      let url = `${API_BASE}/providers/search?`;
      if (selectedTrade) url += `trade=${encodeURIComponent(selectedTrade)}&`;
      if (selectedDistrict) url += `district=${encodeURIComponent(selectedDistrict)}&`;
      if (gpsActive) {
        // Coordonnées de Casablanca Centre (ex: Bourgogne / Maârif)
        url += `userLat=33.588&userLon=-7.638&`;
      }
      const res = await fetch(url);
      const data = await res.json();
      if (Array.isArray(data)) {
        setProviders(data);
      }
    } catch (e) {
      console.error(e);
    }
  };

  // Demandes
  const loadRequests = async () => {
    try {
      const res = await fetch(`${API_BASE}/requests`, {
        headers: { Authorization: `Bearer ${currentUser.token || 'demo-token'}` }
      });
      const data = await res.json();
      if (Array.isArray(data)) {
        setRequests(data);
        if (data.length > 0 && !selectedRequest) {
          loadRequestDetail(data[0].id);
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

  // Admin Data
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

  // Connexion rapide (Changement de rôle pour tests complets)
  const switchUser = async (userType: 'client' | 'provider' | 'admin') => {
    try {
      const res = await fetch(`${API_BASE}/auth/demo-login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ userType })
      });
      const data = await res.json();
      setCurrentUser({ ...data.user, token: data.token });
      if (userType === 'client') setActiveTab('search');
      if (userType === 'provider') setActiveTab('provider');
      if (userType === 'admin') setActiveTab('admin');
      showAlert(`Connecté avec succès en tant que ${data.user.fullName} (${data.user.role})`);
    } catch (e) {
      console.error(e);
    }
  };

  // Création de demande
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
      showAlert("Demande créée avec succès ! La négociation est ouverte avec l'artisan.");
      setActiveTab('requests');
      loadRequests();
    } catch (e) {
      console.error(e);
    }
  };

  // Soumission devis par l'artisan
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
      showAlert(`Devis émis avec succès (Total: ${quote.totalPrice} MAD). En attente de validation client.`);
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
      const result = await res.json();
      showAlert("Devis accepté ! Les conditions sont figées et l'adresse exacte est débloquée.");
      loadRequestDetail(selectedRequest.request.id);
    } catch (e) {
      console.error(e);
    }
  };

  // Transition d'état de prestation
  const handleStatusChange = async (newStatus: string) => {
    if (!selectedRequest) return;
    try {
      await fetch(`${API_BASE}/requests/${selectedRequest.request.id}/status`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${currentUser.token || 'demo-token'}`
        },
        body: JSON.stringify({ newStatus })
      });
      showAlert(`Statut mis à jour : ${newStatus}`);
      loadRequestDetail(selectedRequest.request.id);
    } catch (e) {
      console.error(e);
    }
  };

  // Envoi de message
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
      const msg = await res.json();
      setMessages([...messages, msg]);
      setNewMessage('');
    } catch (e) {
      console.error(e);
    }
  };

  // Décision Admin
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
          reason: decision === 'APPROVED' ? 'Dossier CIN conforme' : 'Document non lisible'
        })
      });
      showAlert(`Décision appliquée: ${decision}`);
      loadAdminData();
      loadProviders();
    } catch (e) {
      console.error(e);
    }
  };

  return (
    <div className={`min-h-screen flex flex-col ${isRtl ? 'rtl' : 'ltr'}`} dir={isRtl ? 'rtl' : 'ltr'}>
      {/* Barre d'alerte contextuelle */}
      {bannerAlert && (
        <div className="bg-emerald-600 text-white text-center py-2 px-4 font-medium text-sm flex items-center justify-center gap-2 shadow-md">
          <CheckCircle2 className="w-4 h-4" />
          <span>{bannerAlert}</span>
        </div>
      )}

      {/* Header Principal */}
      <header className="bg-white border-b border-slate-200 sticky top-0 z-40 shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="bg-emerald-600 text-white p-2 rounded-xl flex items-center justify-center font-black text-xl tracking-tighter">
              LW
            </div>
            <div>
              <span className="font-bold text-xl tracking-tight text-slate-900">{t.appName}</span>
              <span className="ml-2 inline-flex items-center px-2 py-0.5 rounded text-xs font-semibold bg-emerald-100 text-emerald-800">
                {t.cityBadge}
              </span>
            </div>
          </div>

          {/* Navigation Tabs */}
          <nav className="hidden md:flex items-center gap-1">
            <button
              onClick={() => setActiveTab('search')}
              className={`px-3 py-2 rounded-lg text-sm font-medium transition ${
                activeTab === 'search' ? 'bg-slate-100 text-emerald-700' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {t.nav.search}
            </button>
            <button
              onClick={() => setActiveTab('requests')}
              className={`px-3 py-2 rounded-lg text-sm font-medium transition ${
                activeTab === 'requests' ? 'bg-slate-100 text-emerald-700' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {t.nav.requests}
            </button>
            <button
              onClick={() => setActiveTab('provider')}
              className={`px-3 py-2 rounded-lg text-sm font-medium transition ${
                activeTab === 'provider' ? 'bg-slate-100 text-emerald-700' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {t.nav.providerSpace}
            </button>
            <Link
              href="/admin"
              className="px-3 py-2 rounded-lg text-sm font-semibold transition text-slate-700 hover:text-emerald-700 hover:bg-slate-100 flex items-center gap-1"
            >
              <ShieldCheck className="w-4 h-4 text-emerald-600" />
              <span>Console Admin Dédiée</span>
            </Link>
          </nav>

          {/* Actions : Changement Langue & Profil Démo */}
          <div className="flex items-center gap-3">
            {/* Langue */}
            <button
              onClick={() => setLocale(locale === 'fr' ? 'ar' : 'fr')}
              className="flex items-center gap-1 px-3 py-1.5 rounded-lg border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-50"
            >
              <Globe className="w-3.5 h-3.5 text-emerald-600" />
              <span>{locale === 'fr' ? 'العربية' : 'Français'}</span>
            </button>

            {/* Sélecteur de Persona pour tester tous les rôles */}
            <div className="flex items-center bg-slate-100 p-1 rounded-xl text-xs font-medium">
              <button
                onClick={() => switchUser('client')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.role === 'CLIENT' ? 'bg-white shadow text-emerald-700 font-bold' : 'text-slate-600'
                }`}
                title="Fatima Zahra - Client (Bourgogne)"
              >
                Fatima (Client)
              </button>
              <button
                onClick={() => switchUser('provider')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.role === 'PROVIDER' ? 'bg-white shadow text-emerald-700 font-bold' : 'text-slate-600'
                }`}
                title="Si Brahim - Artisan Plombier"
              >
                Si Brahim (Artisan)
              </button>
              <button
                onClick={() => switchUser('admin')}
                className={`px-2.5 py-1 rounded-lg transition ${
                  currentUser.role === 'ADMIN' ? 'bg-white shadow text-emerald-700 font-bold' : 'text-slate-600'
                }`}
                title="Superviseur Lmaw9af"
              >
                Admin
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* CONTENU PRINCIPAL SELON ONGLET */}
      <main className="flex-1 max-w-7xl w-full mx-auto p-4 sm:p-6 lg:p-8">
        
        {/* ================================================================= */}
        {/* ONGLET 1 : RECHERCHE D'ARTISANS (CLIENT) */}
        {/* ================================================================= */}
        {activeTab === 'search' && (
          <div className="space-y-6">
            {/* Bannière Hero */}
            <div className="bg-gradient-to-r from-emerald-800 to-teal-900 rounded-2xl p-6 sm:p-8 text-white shadow-xl relative overflow-hidden">
              <div className="relative z-10 max-w-2xl">
                <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-semibold bg-emerald-500/20 text-emerald-200 border border-emerald-400/30 mb-3">
                  <ShieldCheck className="w-4 h-4 text-emerald-400" />
                  {t.verificationBadge}
                </span>
                <h1 className="text-2xl sm:text-3xl font-extrabold tracking-tight mb-2">
                  {t.tagline}
                </h1>
                <p className="text-emerald-100 text-sm sm:text-base leading-relaxed">
                  {t.subtagline}
                </p>
              </div>
            </div>

            {/* Filtres : Quartier Casablanca + Métier */}
            <div className="bg-white p-4 rounded-xl border border-slate-200 shadow-sm flex flex-col md:flex-row gap-4 items-center justify-between">
              <div className="flex flex-wrap items-center gap-3 w-full md:w-auto">
                {/* Métiers */}
                <select
                  value={selectedTrade}
                  onChange={(e) => setSelectedTrade(e.target.value)}
                  className="px-3 py-2 bg-slate-50 border border-slate-300 rounded-lg text-sm font-medium focus:ring-2 focus:ring-emerald-500"
                >
                  <option value="">{t.trades.all}</option>
                  <option value="Plomberie">{t.trades.plumbing}</option>
                  <option value="Électricité">{t.trades.electricity}</option>
                  <option value="Ménage">{t.trades.cleaning}</option>
                  <option value="Menuiserie">{t.trades.carpentry}</option>
                </select>

                {/* Quartiers Casablanca (Fallback sans GPS) */}
                <select
                  value={selectedDistrict}
                  onChange={(e) => setSelectedDistrict(e.target.value)}
                  className="px-3 py-2 bg-slate-50 border border-slate-300 rounded-lg text-sm font-medium focus:ring-2 focus:ring-emerald-500"
                >
                  <option value="">{t.districts.all}</option>
                  {districts.map((d) => (
                    <option key={d.id} value={d.nameFr}>
                      {locale === 'ar' ? d.nameAr : d.nameFr} ({d.zone})
                    </option>
                  ))}
                </select>
              </div>

              {/* Bouton GPS Proximité */}
              <button
                onClick={() => setGpsActive(!gpsActive)}
                className={`flex items-center gap-2 px-4 py-2 rounded-lg text-sm font-semibold transition ${
                  gpsActive 
                    ? 'bg-emerald-50 text-emerald-700 border border-emerald-300' 
                    : 'bg-slate-100 text-slate-600 hover:bg-slate-200'
                }`}
              >
                <Navigation className={`w-4 h-4 ${gpsActive ? 'text-emerald-600 animate-pulse' : ''}`} />
                <span>{gpsActive ? t.districts.gpsActive : t.districts.proximityGps}</span>
              </button>
            </div>

            {/* Grille des résultats : Prestataires validés uniquement */}
            <div>
              <div className="flex items-center justify-between mb-4">
                <h2 className="text-lg font-bold text-slate-800">
                  {providers.length} artisans vérifiés disponibles à Casablanca
                </h2>
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                {providers.map((prov) => (
                  <div 
                    key={prov.id}
                    className="bg-white rounded-2xl border border-slate-200 shadow-sm hover:shadow-md transition overflow-hidden flex flex-col"
                  >
                    <div className="p-5 flex-1">
                      <div className="flex items-start gap-4">
                        <img 
                          src="https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=150&q=80" 
                          alt={prov.publicName}
                          className="w-16 h-16 rounded-xl object-cover border-2 border-emerald-100"
                        />
                        <div className="flex-1">
                          <div className="flex items-center gap-1.5">
                            <span className="font-bold text-slate-900 text-base">{prov.publicName}</span>
                          </div>
                          
                          {/* Badge Vérifié Lmaw9af */}
                          <div className="inline-flex items-center gap-1 text-xs font-semibold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-md mt-1">
                            <ShieldCheck className="w-3.5 h-3.5 text-emerald-600" />
                            <span>{t.verificationBadge}</span>
                          </div>

                          {/* Quartier & Distance */}
                          <div className="flex items-center gap-1 text-xs text-slate-500 mt-2">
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

                      {/* Bio */}
                      <p className="text-slate-600 text-xs mt-3 line-clamp-2 leading-relaxed">
                        {prov.bio}
                      </p>

                      {/* Métiers & Étoiles */}
                      <div className="flex flex-wrap gap-1.5 mt-3">
                        {prov.trades.map((tr: string, idx: number) => (
                          <span key={idx} className="bg-slate-100 text-slate-700 text-xs px-2 py-0.5 rounded-full font-medium">
                            {tr}
                          </span>
                        ))}
                      </div>

                      {/* Portfolio miniatures */}
                      {prov.portfolio && prov.portfolio.length > 0 && (
                        <div className="mt-4 flex gap-2 overflow-x-auto pb-1">
                          {prov.portfolio.map((item: any) => (
                            <img 
                              key={item.id} 
                              src={item.imageUrl} 
                              alt={item.title}
                              className="w-14 h-14 rounded-lg object-cover border border-slate-200"
                              title={item.title}
                            />
                          ))}
                        </div>
                      )}
                    </div>

                    {/* Footer carte avec Note et Bouton d'action */}
                    <div className="px-5 py-3 bg-slate-50 border-t border-slate-100 flex items-center justify-between">
                      <div className="flex items-center gap-1">
                        <Star className="w-4 h-4 text-amber-500 fill-amber-500" />
                        <span className="font-bold text-sm text-slate-800">{prov.averageRating}</span>
                        <span className="text-xs text-slate-500">({prov.reviewsCount} avis)</span>
                      </div>

                      <button
                        onClick={() => {
                          setTargetProviderForRequest(prov);
                          setShowNewRequestModal(true);
                        }}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold px-4 py-2 rounded-lg transition shadow-sm"
                      >
                        {t.actions.requestService}
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 2 : SUIVI DES DEMANDES, DEVIS & CHAT TEMPS RÉEL */}
        {/* ================================================================= */}
        {activeTab === 'requests' && (
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            {/* Colonne Gauche : Liste des demandes */}
            <div className="bg-white rounded-2xl border border-slate-200 p-4 shadow-sm h-fit">
              <h2 className="text-base font-bold text-slate-900 mb-3 flex items-center gap-2">
                <FileText className="w-4 h-4 text-emerald-600" />
                {t.nav.requests} ({requests.length})
              </h2>

              {requests.length === 0 ? (
                <p className="text-xs text-slate-500 py-6 text-center">Aucune demande en cours.</p>
              ) : (
                <div className="space-y-2">
                  {requests.map((r) => (
                    <button
                      key={r.id}
                      onClick={() => loadRequestDetail(r.id)}
                      className={`w-full text-left p-3 rounded-xl border transition ${
                        selectedRequest?.request?.id === r.id 
                          ? 'border-emerald-500 bg-emerald-50/50' 
                          : 'border-slate-200 hover:bg-slate-50'
                      }`}
                    >
                      <div className="flex items-center justify-between text-xs mb-1">
                        <span className="font-semibold text-slate-900">{r.serviceCategory}</span>
                        <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-slate-200 text-slate-800">
                          {r.status}
                        </span>
                      </div>
                      <p className="text-xs text-slate-700 font-medium line-clamp-1">{r.title}</p>
                      <div className="text-[11px] text-slate-500 mt-1 flex items-center gap-1">
                        <MapPin className="w-3 h-3" />
                        <span>{r.casablancaDistrict}</span>
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </div>

            {/* Colonne Droite : Détail, Devis Figé, et Discussion */}
            {selectedRequest && (
              <div className="lg:col-span-2 space-y-4">
                {/* En-tête demande */}
                <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                  <div className="flex flex-wrap items-start justify-between gap-2">
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="text-xs font-semibold uppercase px-2.5 py-0.5 rounded bg-emerald-100 text-emerald-800">
                          {selectedRequest.request.serviceCategory}
                        </span>
                        <span className="text-xs font-bold text-slate-500">ID: {selectedRequest.request.id}</span>
                      </div>
                      <h3 className="text-lg font-bold text-slate-900 mt-1">{selectedRequest.request.title}</h3>
                      <p className="text-xs text-slate-600 mt-1">{selectedRequest.request.description}</p>
                    </div>

                    {/* Badge Statut Courant */}
                    <div className="text-right">
                      <span className="text-xs text-slate-500 block">État de la prestation :</span>
                      <span className="text-sm font-black text-emerald-700">{selectedRequest.request.status}</span>
                    </div>
                  </div>

                  {/* Mode de Déplacement et Adresse */}
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 mt-4 pt-4 border-t border-slate-100 text-xs">
                    <div>
                      <span className="text-slate-500 block">Mode de déplacement :</span>
                      <span className="font-semibold text-slate-800">
                        {selectedRequest.request.displacementMode === 'MODE_B_PROVIDER_MOVES' 
                          ? "Mode B : L'artisan se déplace chez le client" 
                          : "Mode A : Le client se déplace chez l'artisan"}
                      </span>
                    </div>
                    <div>
                      <span className="text-slate-500 block">Adresse & Lieu d'intervention :</span>
                      <span className="font-semibold text-slate-800">
                        {selectedRequest.request.exactAddress}
                      </span>
                    </div>
                  </div>

                  {/* Alert vie privée si non encore accepté */}
                  {selectedRequest.request.status === 'QUOTE_OFFERED' && (
                    <div className="mt-3 p-2.5 bg-amber-50 rounded-lg border border-amber-200 text-amber-800 text-xs flex items-center gap-2">
                      <Info className="w-4 h-4 shrink-0 text-amber-600" />
                      <span>{t.privacyAlert}</span>
                    </div>
                  )}

                  {/* Boutons d'action selon le statut et le rôle */}
                  <div className="flex flex-wrap gap-2 mt-4 pt-4 border-t border-slate-100">
                    {/* Prestataire : Démarrer l'intervention */}
                    {currentUser.role === 'PROVIDER' && selectedRequest.request.status === 'ACCEPTED' && (
                      <button
                        onClick={() => handleStatusChange('IN_PROGRESS')}
                        className="bg-blue-600 hover:bg-blue-700 text-white text-xs font-semibold px-4 py-2 rounded-lg"
                      >
                        {t.actions.markStarted}
                      </button>
                    )}

                    {/* Prestataire : Déclarer la fin */}
                    {currentUser.role === 'PROVIDER' && selectedRequest.request.status === 'IN_PROGRESS' && (
                      <button
                        onClick={() => handleStatusChange('COMPLETED_BY_PROVIDER')}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold px-4 py-2 rounded-lg"
                      >
                        {t.actions.markFinished}
                      </button>
                    )}

                    {/* Client : Confirmer la clôture */}
                    {currentUser.role === 'CLIENT' && selectedRequest.request.status === 'COMPLETED_BY_PROVIDER' && (
                      <button
                        onClick={() => handleStatusChange('CLOSED_BY_CLIENT')}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold px-4 py-2 rounded-lg shadow"
                      >
                        {t.actions.confirmClosure}
                      </button>
                    )}

                    {/* Litige */}
                    <button
                      onClick={() => handleStatusChange('DISPUTE')}
                      className="bg-rose-50 text-rose-700 border border-rose-200 hover:bg-rose-100 text-xs font-semibold px-3 py-2 rounded-lg"
                    >
                      {t.actions.dispute}
                    </button>
                  </div>
                </div>

                {/* CARTE DU DEVIS PRÉALABLE (Règle d'or de transparence) */}
                {selectedRequest.latestQuote && (
                  <div className="bg-white rounded-2xl border-2 border-emerald-500/40 p-5 shadow-sm">
                    <div className="flex items-center justify-between mb-3">
                      <h4 className="text-sm font-bold text-slate-900 flex items-center gap-2">
                        <DollarSign className="w-4 h-4 text-emerald-600" />
                        {t.quoteBreakdown.title} (v{selectedRequest.latestQuote.version})
                      </h4>
                      <span className="text-xs font-bold text-emerald-700 bg-emerald-50 px-2.5 py-1 rounded-full">
                        Statut : {selectedRequest.latestQuote.status}
                      </span>
                    </div>

                    <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 bg-slate-50 p-3 rounded-xl text-xs mb-3">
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
                      <div className="bg-emerald-100/60 p-1.5 rounded-lg border border-emerald-200">
                        <span className="text-emerald-900 font-bold block">{t.quoteBreakdown.total}</span>
                        <span className="font-black text-emerald-800 text-base">{selectedRequest.latestQuote.totalPrice} {t.currency}</span>
                      </div>
                    </div>

                    <p className="text-xs text-slate-600 mb-3 italic">
                      Note de l'artisan : "{selectedRequest.latestQuote.notes}" • Durée estimée : {selectedRequest.latestQuote.estimatedDuration}
                    </p>

                    {/* Bouton d'acceptation Client */}
                    {currentUser.role === 'CLIENT' && selectedRequest.latestQuote.status === 'OFFERED' && (
                      <button
                        onClick={handleAcceptQuote}
                        className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 px-4 rounded-xl text-xs shadow-md transition flex items-center justify-center gap-2"
                      >
                        <CheckCircle2 className="w-4 h-4" />
                        <span>{t.actions.acceptQuote}</span>
                      </button>
                    )}
                  </div>
                )}

                {/* Si Prestataire : Formulaire d'émission de Devis */}
                {currentUser.role === 'PROVIDER' && selectedRequest.request.status !== 'CLOSED_BY_CLIENT' && (
                  <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm">
                    <h4 className="text-sm font-bold text-slate-900 mb-3 flex items-center gap-2">
                      <Wrench className="w-4 h-4 text-emerald-600" />
                      Émettre ou Ajuster le Devis pour ce client
                    </h4>

                    <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 text-xs mb-3">
                      <div>
                        <label className="block text-slate-600 font-semibold mb-1">Prix Main d'Œuvre (MAD)</label>
                        <input
                          type="number"
                          value={quoteForm.laborPrice}
                          onChange={(e) => setQuoteForm({ ...quoteForm, laborPrice: Number(e.target.value) })}
                          className="w-full p-2 border border-slate-300 rounded-lg"
                        />
                      </div>
                      <div>
                        <label className="block text-slate-600 font-semibold mb-1">Coût Déplacement (MAD)</label>
                        <input
                          type="number"
                          value={quoteForm.travelPrice}
                          onChange={(e) => setQuoteForm({ ...quoteForm, travelPrice: Number(e.target.value) })}
                          className="w-full p-2 border border-slate-300 rounded-lg"
                        />
                      </div>
                      <div>
                        <label className="block text-slate-600 font-semibold mb-1">Fournitures / Pièces (MAD)</label>
                        <input
                          type="number"
                          value={quoteForm.materialCost}
                          onChange={(e) => setQuoteForm({ ...quoteForm, materialCost: Number(e.target.value) })}
                          className="w-full p-2 border border-slate-300 rounded-lg"
                        />
                      </div>
                    </div>

                    <div className="flex items-center justify-between pt-2">
                      <div className="text-xs">
                        <span className="text-slate-500">Total calculé : </span>
                        <span className="font-extrabold text-sm text-emerald-700">
                          {quoteForm.laborPrice + quoteForm.travelPrice + quoteForm.materialCost} MAD
                        </span>
                      </div>
                      <button
                        onClick={handleSendQuote}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold px-4 py-2 rounded-lg"
                      >
                        Soumettre ce devis au client
                      </button>
                    </div>
                  </div>
                )}

                {/* MESSAGERIE TEMPS RÉEL */}
                <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-sm flex flex-col h-[350px]">
                  <h4 className="text-xs font-bold text-slate-800 uppercase tracking-wider mb-2 flex items-center gap-1.5">
                    <MessageSquare className="w-3.5 h-3.5 text-emerald-600" />
                    Discussion en direct & Historique
                  </h4>

                  <div className="flex-1 overflow-y-auto space-y-2.5 p-2 bg-slate-50 rounded-xl mb-3">
                    {messages.map((m) => {
                      const isMe = m.senderId === currentUser.id;
                      return (
                        <div key={m.id} className={`flex flex-col ${isMe ? 'items-end' : 'items-start'}`}>
                          <span className="text-[10px] text-slate-500 mb-0.5 px-1 font-medium">{m.senderName}</span>
                          <div className={`p-2.5 rounded-2xl max-w-sm text-xs ${
                            isMe ? 'bg-emerald-600 text-white rounded-br-none' : 'bg-white border border-slate-200 text-slate-800 rounded-bl-none shadow-sm'
                          }`}>
                            {m.content}
                          </div>
                        </div>
                      );
                    })}
                  </div>

                  <form onSubmit={handleSendMessage} className="flex gap-2">
                    <input
                      type="text"
                      value={newMessage}
                      onChange={(e) => setNewMessage(e.target.value)}
                      placeholder="Écrivez un message (conditions, heure d'arrivée, détails)..."
                      className="flex-1 p-2 text-xs border border-slate-300 rounded-lg focus:ring-2 focus:ring-emerald-500"
                    />
                    <button
                      type="submit"
                      className="bg-emerald-600 hover:bg-emerald-700 text-white px-4 py-2 rounded-lg text-xs font-semibold flex items-center gap-1"
                    >
                      <Send className="w-3.5 h-3.5" />
                    </button>
                  </form>
                </div>
              </div>
            )}
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 3 : ESPACE ARTISAN (VÉRIFICATION CIN & PORTFOLIO) */}
        {/* ================================================================= */}
        {activeTab === 'provider' && (
          <div className="max-w-3xl mx-auto space-y-6">
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <div className="flex items-center justify-between pb-4 border-b border-slate-100">
                <div>
                  <h2 className="text-lg font-bold text-slate-900">Espace Professionnel Artisan</h2>
                  <p className="text-xs text-slate-500">Statut de conformité légale et agrément de la plateforme</p>
                </div>
                <div className="inline-flex items-center gap-1 px-3 py-1 rounded-full text-xs font-bold bg-emerald-50 text-emerald-700 border border-emerald-200">
                  <ShieldCheck className="w-4 h-4 text-emerald-600" />
                  <span>Profil Agréé Lmaw9af</span>
                </div>
              </div>

              {/* Formulaire Dossier de Vérification */}
              <div className="mt-6 space-y-4">
                <h3 className="text-sm font-bold text-slate-800 flex items-center gap-2">
                  <Upload className="w-4 h-4 text-emerald-600" />
                  Dossier de Vérification Administrative (CIN / Identité CNDP)
                </h3>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
                  <div>
                    <label className="block text-slate-600 font-semibold mb-1">Numéro de CIN Officiel</label>
                    <input
                      type="text"
                      value={cinForm.cinNumber}
                      onChange={(e) => setCinForm({ ...cinForm, cinNumber: e.target.value })}
                      className="w-full p-2 border border-slate-300 rounded-lg"
                    />
                  </div>
                  <div>
                    <label className="block text-slate-600 font-semibold mb-1">Quartier d'attache à Casablanca</label>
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
                    rows={3}
                    value={cinForm.bio}
                    onChange={(e) => setCinForm({ ...cinForm, bio: e.target.value })}
                    className="w-full p-2 border border-slate-300 rounded-lg"
                  />
                </div>

                {/* Simulation Téléversement S3 sécurisé */}
                <div className="p-4 bg-slate-50 rounded-xl border border-dashed border-slate-300 text-center">
                  <Upload className="w-6 h-6 mx-auto text-slate-400 mb-1" />
                  <span className="text-xs font-semibold text-slate-700 block">
                    Copie Recto/Verso de la CIN (Stockage S3 chiffré AES-256)
                  </span>
                  <span className="text-[11px] text-slate-500 block mt-0.5">
                    Conforme loi marocaine 09-08 (CNDP). Accès strictement restreint à l'audit administratif.
                  </span>
                </div>

                <button
                  onClick={() => showAlert("Dossier CIN transmis pour vérification administrative sous 24h.")}
                  className="w-full bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2.5 rounded-xl text-xs shadow-sm transition"
                >
                  {t.actions.submitDossier}
                </button>
              </div>
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* ONGLET 4 : CONSOLE D'ADMINISTRATION LMAW9AF */}
        {/* ================================================================= */}
        {activeTab === 'admin' && (
          <div className="space-y-6">
            <div className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm">
              <div className="flex items-center justify-between mb-4">
                <div>
                  <h2 className="text-lg font-bold text-slate-900">Console d'Audit & Validation Casablanca</h2>
                  <p className="text-xs text-slate-500">Seuls les profils validés apparaissent dans la recherche publique</p>
                </div>
                <span className="px-3 py-1 bg-amber-100 text-amber-900 rounded-full text-xs font-bold">
                  {pendingVerifications.length} dossiers en attente
                </span>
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
                          <span className="text-xs text-slate-500">CIN: {prov.cinNumber || 'Non renseignée'}</span>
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
                    <span className="text-[11px] text-slate-400">{log.createdAt}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}
      </main>

      {/* ================================================================= */}
      {/* MODAL : CRÉATION DE DEMANDE PAR LE CLIENT */}
      {/* ================================================================= */}
      {showNewRequestModal && targetProviderForRequest && (
        <div className="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-lg w-full p-6 shadow-2xl space-y-4">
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
                <label className="block text-slate-700 font-semibold mb-1">Titre du besoin</label>
                <input
                  type="text"
                  required
                  placeholder="ex: Réparation fuite évier cuisine"
                  value={requestForm.title}
                  onChange={(e) => setRequestForm({ ...requestForm, title: e.target.value })}
                  className="w-full p-2 border border-slate-300 rounded-lg"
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
                  className="w-full p-2 border border-slate-300 rounded-lg"
                />
              </div>

              {/* Mode de déplacement */}
              <div>
                <label className="block text-slate-700 font-semibold mb-1">{t.modes.title}</label>
                <select
                  value={requestForm.displacementMode}
                  onChange={(e) => setRequestForm({ ...requestForm, displacementMode: e.target.value })}
                  className="w-full p-2 border border-slate-300 rounded-lg"
                >
                  <option value="MODE_B_PROVIDER_MOVES">{t.modes.modeB}</option>
                  <option value="MODE_A_CLIENT_MOVES">{t.modes.modeA}</option>
                  <option value="NO_TRAVEL">{t.modes.noTravel}</option>
                </select>
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="block text-slate-700 font-semibold mb-1">Quartier (Casablanca)</label>
                  <select
                    value={requestForm.casablancaDistrict}
                    onChange={(e) => setRequestForm({ ...requestForm, casablancaDistrict: e.target.value })}
                    className="w-full p-2 border border-slate-300 rounded-lg"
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
                    className="w-full p-2 border border-slate-300 rounded-lg"
                  />
                </div>
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Adresse exacte (Restée masquée avant accord)</label>
                <input
                  type="text"
                  value={requestForm.exactAddress}
                  onChange={(e) => setRequestForm({ ...requestForm, exactAddress: e.target.value })}
                  className="w-full p-2 border border-slate-300 rounded-lg"
                />
              </div>

              <div className="p-2.5 bg-emerald-50 text-emerald-800 rounded-xl text-[11px] leading-relaxed">
                ℹ️ Le prestataire vous répondra avec un devis chiffré (Main d'œuvre + Déplacement). L'adresse ne lui sera communiquée qu'une fois ce devis accepté.
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowNewRequestModal(false)}
                  className="px-4 py-2 text-slate-600 hover:bg-slate-100 rounded-lg text-xs"
                >
                  Annuler
                </button>
                <button
                  type="submit"
                  className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold px-4 py-2 rounded-lg text-xs shadow"
                >
                  Envoyer la demande
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

