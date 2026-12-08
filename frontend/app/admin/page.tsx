'use client';

import React, { useState } from 'react';
import { 
  ShieldCheck, 
  AlertTriangle, 
  Users, 
  FileText, 
  CheckCircle2, 
  XCircle, 
  Clock, 
  DollarSign, 
  MapPin, 
  RefreshCw, 
  Eye, 
  Lock, 
  Check, 
  X, 
  Star,
  Activity,
  Layers,
  Search
} from 'lucide-react';

const API_BASE = 'http://localhost:4000/api/v1';

export default function AdminConsolePage() {
  const [token, setToken] = useState<string>('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [authError, setAuthError] = useState<string | null>(null);
  const [activeSubTab, setActiveSubTab] = useState<'kpis' | 'verifications' | 'providers' | 'disputes' | 'reviews' | 'audit'>('kpis');
  
  // Données de l'API BDD
  const [stats, setStats] = useState<any>(null);
  const [pendingVerifications, setPendingVerifications] = useState<any[]>([]);
  const [allProviders, setAllProviders] = useState<any[]>([]);
  const [disputes, setDisputes] = useState<any[]>([]);
  const [reviews, setReviews] = useState<any[]>([]);
  const [auditLogs, setAuditLogs] = useState<any[]>([]);
  
  // États de filtres et d'action
  const [selectedProviderForAudit, setSelectedProviderForAudit] = useState<any | null>(null);
  const [rejectReason, setRejectReason] = useState<string>('');
  const [searchQuery, setSearchQuery] = useState<string>('');
  const [providerFilter, setProviderFilter] = useState<string>('ALL');
  const [isLoading, setIsLoading] = useState<boolean>(false);
  const [notification, setNotification] = useState<string | null>(null);

  const notify = (msg: string) => {
    setNotification(msg);
    setTimeout(() => setNotification(null), 4000);
  };

  const signInAsAdmin = async (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    setIsLoading(true);
    setAuthError(null);
    try {
      const authRes = await fetch(`${API_BASE}/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: email.trim(), password })
      });
      const authData = await authRes.json();
      if (!authRes.ok) {
        throw new Error(authData.error || 'Échec de la connexion. Vérifiez vos identifiants.');
      }
      if (authData.user?.role !== 'ADMIN') {
        throw new Error('Cette console est réservée aux comptes administrateur.');
      }

      setToken(authData.token);
      setPassword('');
      await fetchAllData(authData.token);
    } catch (error) {
      setAuthError(error instanceof Error ? error.message : 'Connexion impossible.');
    } finally {
      setIsLoading(false);
    }
  };

  const fetchAllData = async (authToken: string) => {
    const headers = { Authorization: `Bearer ${authToken}` };

    try {
      // 1. Statistiques & KPIs
      const statsRes = await fetch(`${API_BASE}/admin/stats`, { headers });
      const statsData = await statsRes.json();
      setStats(statsData);

      // 2. Dossiers en attente de vérification
      const verifRes = await fetch(`${API_BASE}/admin/verifications`, { headers });
      const verifData = await verifRes.json();
      setPendingVerifications(verifData);

      // 3. Tous les prestataires
      const provRes = await fetch(`${API_BASE}/admin/providers`, { headers });
      const provData = await provRes.json();
      setAllProviders(provData);

      // 4. Litiges
      const dispRes = await fetch(`${API_BASE}/admin/disputes`, { headers });
      const dispData = await dispRes.json();
      setDisputes(dispData);

      // 5. Avis clients
      const revRes = await fetch(`${API_BASE}/admin/reviews`, { headers });
      const revData = await revRes.json();
      setReviews(revData);

      // 6. Logs d'audit
      const logsRes = await fetch(`${API_BASE}/admin/audit-logs`, { headers });
      const logsData = await logsRes.json();
      setAuditLogs(logsData);
    } catch (err) {
      console.error("Erreur lors de la récupération des données admin :", err);
    }
  };

  // Décision d'approbation ou de rejet d'artisan
  const handleDecision = async (providerId: string, decision: 'APPROVED' | 'REJECTED') => {
    try {
      const res = await fetch(`${API_BASE}/admin/verifications/${providerId}/decision`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({
          decision,
          reason: decision === 'APPROVED' ? 'Dossier CIN conforme et vérifié' : (rejectReason || 'Pièce CIN non lisible')
        })
      });
      const data = await res.json();
      notify(`Dossier ${decision === 'APPROVED' ? 'approuvé avec attribution du badge' : 'refusé'}.`);
      setSelectedProviderForAudit(null);
      setRejectReason('');
      fetchAllData(token);
    } catch (e) {
      console.error(e);
    }
  };

  // Suspension ou Réactivation de profil
  const handleStatusChange = async (providerId: string, status: 'APPROVED' | 'SUSPENDED') => {
    try {
      await fetch(`${API_BASE}/admin/providers/${providerId}/status`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({
          status,
          reason: status === 'SUSPENDED' ? 'Suspension administrative suite à signalement' : 'Réactivation après examen'
        })
      });
      notify(`Statut de l'artisan mis à jour : ${status}`);
      fetchAllData(token);
    } catch (e) {
      console.error(e);
    }
  };

  // Résolution d'un litige
  const handleResolveDispute = async (requestId: string, resolutionAction: string) => {
    try {
      await fetch(`${API_BASE}/admin/disputes/${requestId}/resolve`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({
          resolutionAction,
          notes: 'Arbitrage validé par l\'administration Lmaw9af Casablanca'
        })
      });
      notify(`Litige résolu avec action : ${resolutionAction}`);
      fetchAllData(token);
    } catch (e) {
      console.error(e);
    }
  };

  // Modération d'un avis
  const handleModerateReview = async (reviewId: string, moderationStatus: 'APPROVED' | 'FLAGGED') => {
    try {
      await fetch(`${API_BASE}/admin/reviews/${reviewId}/moderate`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({ moderationStatus })
      });
      notify(`Avis ${moderationStatus === 'APPROVED' ? 'validé et publié' : 'masqué pour non-conformité'}`);
      fetchAllData(token);
    } catch (e) {
      console.error(e);
    }
  };

  if (!token) {
    return (
      <main className="min-h-screen bg-slate-100 flex items-center justify-center p-4">
        <section className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-7 shadow-xl">
          <div className="mb-6 flex items-center gap-3">
            <div className="rounded-xl bg-emerald-600 p-3 text-white">
              <ShieldCheck className="h-6 w-6" />
            </div>
            <div>
              <h1 className="text-xl font-bold text-slate-900">Administration Lmaw9af</h1>
              <p className="text-sm text-slate-500">Connectez-vous avec un compte administrateur.</p>
            </div>
          </div>
          <form onSubmit={signInAsAdmin} className="space-y-4">
            <div>
              <label htmlFor="admin-email" className="mb-1 block text-sm font-medium text-slate-700">Adresse e-mail</label>
              <input
                id="admin-email"
                type="email"
                autoComplete="username"
                required
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                className="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-sm outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
              />
            </div>
            <div>
              <label htmlFor="admin-password" className="mb-1 block text-sm font-medium text-slate-700">Mot de passe</label>
              <input
                id="admin-password"
                type="password"
                autoComplete="current-password"
                required
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                className="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-sm outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
              />
            </div>
            {authError && <p role="alert" className="rounded-lg bg-rose-50 p-3 text-sm text-rose-700">{authError}</p>}
            <button
              type="submit"
              disabled={isLoading}
              className="flex w-full items-center justify-center gap-2 rounded-lg bg-emerald-700 px-4 py-3 text-sm font-semibold text-white hover:bg-emerald-800 disabled:cursor-wait disabled:opacity-60"
            >
              <Lock className="h-4 w-4" />
              {isLoading ? 'Connexion…' : 'Se connecter'}
            </button>
          </form>
        </section>
      </main>
    );
  }

  return (
    <div className="min-h-screen bg-slate-100 text-slate-900 flex flex-col font-sans">
      
      {/* Toast Notification */}
      {notification && (
        <div className="fixed top-4 right-4 z-50 bg-emerald-700 text-white px-4 py-3 rounded-xl shadow-lg flex items-center gap-2 border border-emerald-500 animate-slide-in">
          <CheckCircle2 className="w-5 h-5 text-emerald-200" />
          <span className="text-sm font-semibold">{notification}</span>
        </div>
      )}

      {/* Header Administration */}
      <header className="bg-slate-900 text-white border-b border-slate-800 sticky top-0 z-40">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="bg-emerald-600 text-white font-black text-sm px-2 py-1 rounded-lg">
              ADMIN
            </div>
            <div>
              <h1 className="font-bold text-base tracking-tight text-white flex items-center gap-2">
                Lmaw9af Casablanca — Console d'Administration
              </h1>
              <p className="text-[11px] text-emerald-400 font-mono">
                Connecté à PostgreSQL 15 + PostGIS (Port 4000)
              </p>
            </div>
          </div>

          <div className="flex items-center gap-3">
            <button
              onClick={() => {
                setToken('');
                setStats(null);
                setPendingVerifications([]);
                setAllProviders([]);
                setDisputes([]);
                setReviews([]);
                setAuditLogs([]);
              }}
              className="rounded-lg bg-slate-800 px-3 py-1.5 text-xs font-semibold text-slate-200 transition hover:bg-slate-700"
            >
              Se déconnecter
            </button>
            <button
              onClick={() => fetchAllData(token)}
              disabled={isLoading}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-xs font-semibold text-slate-200 transition"
            >
              <RefreshCw className={`w-3.5 h-3.5 ${isLoading ? 'animate-spin text-emerald-400' : ''}`} />
              <span>Actualiser</span>
            </button>

            <div className="hidden sm:flex items-center gap-2 px-3 py-1 rounded-lg bg-slate-800 text-xs text-slate-300">
              <ShieldCheck className="w-4 h-4 text-emerald-400" />
              <span>Superviseur CNDP</span>
            </div>
          </div>
        </div>

        {/* Navigation Onglets Admin */}
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 flex space-x-1 sm:space-x-4 border-t border-slate-800 overflow-x-auto text-xs">
          <button
            onClick={() => setActiveSubTab('kpis')}
            className={`py-3 px-3 font-semibold border-b-2 transition whitespace-nowrap ${
              activeSubTab === 'kpis' ? 'border-emerald-500 text-emerald-400' : 'border-transparent text-slate-400 hover:text-white'
            }`}
          >
            Vue d'Ensemble & KPIs
          </button>
          <button
            onClick={() => setActiveSubTab('verifications')}
            className={`py-3 px-3 font-semibold border-b-2 transition flex items-center gap-1.5 whitespace-nowrap ${
              activeSubTab === 'verifications' ? 'border-emerald-500 text-emerald-400' : 'border-transparent text-slate-400 hover:text-white'
            }`}
          >
            <span>File de Vérification CIN</span>
            {pendingVerifications.length > 0 && (
              <span className="bg-amber-500 text-slate-900 font-bold px-1.5 py-0.2 rounded-full text-[10px]">
                {pendingVerifications.length}
              </span>
            )}
          </button>
          <button
            onClick={() => setActiveSubTab('providers')}
            className={`py-3 px-3 font-semibold border-b-2 transition whitespace-nowrap ${
              activeSubTab === 'providers' ? 'border-emerald-500 text-emerald-400' : 'border-transparent text-slate-400 hover:text-white'
            }`}
          >
            Annuaire des Artisans ({allProviders.length})
          </button>
          <button
            onClick={() => setActiveSubTab('disputes')}
            className={`py-3 px-3 font-semibold border-b-2 transition flex items-center gap-1.5 whitespace-nowrap ${
              activeSubTab === 'disputes' ? 'border-emerald-500 text-emerald-400' : 'border-transparent text-slate-400 hover:text-white'
            }`}
          >
            <span>Litiges & Arbitrage</span>
            {disputes.length > 0 && (
              <span className="bg-rose-500 text-white font-bold px-1.5 py-0.2 rounded-full text-[10px]">
                {disputes.length}
              </span>
            )}
          </button>
          <button
            onClick={() => setActiveSubTab('reviews')}
            className={`py-3 px-3 font-semibold border-b-2 transition whitespace-nowrap ${
              activeSubTab === 'reviews' ? 'border-emerald-500 text-emerald-400' : 'border-transparent text-slate-400 hover:text-white'
            }`}
          >
            Modération des Avis ({reviews.length})
          </button>
          <button
            onClick={() => setActiveSubTab('audit')}
            className={`py-3 px-3 font-semibold border-b-2 transition whitespace-nowrap ${
              activeSubTab === 'audit' ? 'border-emerald-500 text-emerald-400' : 'border-transparent text-slate-400 hover:text-white'
            }`}
          >
            Journal d'Audit Immuable
          </button>
        </div>
      </header>

      {/* Contenu Principal */}
      <main className="max-w-7xl w-full mx-auto p-4 sm:p-6 lg:p-8 flex-1">

        {/* ----------------------------------------------------------------- */}
        {/* ONGLET 1 : KPIS & ANALYTIQUES DU GRAND CASABLANCA */}
        {/* ----------------------------------------------------------------- */}
        {activeSubTab === 'kpis' && stats && (
          <div className="space-y-6">
            {/* Grille des 4 cartes métriques */}
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
              <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm">
                <div className="flex items-center justify-between text-slate-500 text-xs font-semibold mb-2">
                  <span>Artisans Agréés (Casablanca)</span>
                  <div className="p-2 bg-emerald-50 rounded-xl text-emerald-600">
                    <ShieldCheck className="w-5 h-5" />
                  </div>
                </div>
                <div className="text-3xl font-black text-slate-900">
                  {stats.kpis.totalApprovedProviders}
                </div>
                <div className="text-xs text-emerald-600 mt-1 font-medium">
                  Visibles dans la recherche publique
                </div>
              </div>

              <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm">
                <div className="flex items-center justify-between text-slate-500 text-xs font-semibold mb-2">
                  <span>Dossiers CIN en Attente</span>
                  <div className="p-2 bg-amber-50 rounded-xl text-amber-600">
                    <Clock className="w-5 h-5" />
                  </div>
                </div>
                <div className="text-3xl font-black text-slate-900">
                  {stats.kpis.totalPendingProviders}
                </div>
                <div className="text-xs text-amber-700 mt-1 font-medium">
                  À instruire sous 24h ouvrées
                </div>
              </div>

              <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm">
                <div className="flex items-center justify-between text-slate-500 text-xs font-semibold mb-2">
                  <span>Litiges Actifs Ouverts</span>
                  <div className="p-2 bg-rose-50 rounded-xl text-rose-600">
                    <AlertTriangle className="w-5 h-5" />
                  </div>
                </div>
                <div className="text-3xl font-black text-slate-900">
                  {stats.kpis.activeDisputesCount}
                </div>
                <div className="text-xs text-rose-600 mt-1 font-medium">
                  En attente d'arbitrage admin
                </div>
              </div>

              <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm">
                <div className="flex items-center justify-between text-slate-500 text-xs font-semibold mb-2">
                  <span>Volume d'Affaires Devis Figés</span>
                  <div className="p-2 bg-blue-50 rounded-xl text-blue-600">
                    <DollarSign className="w-5 h-5" />
                  </div>
                </div>
                <div className="text-3xl font-black text-slate-900">
                  {stats.kpis.totalVolumeMad} <span className="text-sm font-semibold text-slate-500">MAD</span>
                </div>
                <div className="text-xs text-blue-600 mt-1 font-medium">
                  Règlements cash convenus
                </div>
              </div>
            </div>

            {/* Répartition par Quartier de Casablanca & Métiers */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
              {/* Quartiers */}
              <div className="bg-white p-6 rounded-2xl border border-slate-200 shadow-sm">
                <h3 className="font-bold text-sm text-slate-900 mb-4 flex items-center gap-2">
                  <MapPin className="w-4 h-4 text-emerald-600" />
                  Activité par Quartier de Casablanca
                </h3>
                <div className="space-y-3">
                  {Object.entries(stats.districtBreakdown).map(([dist, count]: any) => (
                    <div key={dist} className="flex items-center justify-between text-xs">
                      <span className="font-semibold text-slate-700">{dist}</span>
                      <div className="flex items-center gap-3">
                        <div className="w-32 bg-slate-100 rounded-full h-2 overflow-hidden">
                          <div 
                            className="bg-emerald-500 h-full rounded-full" 
                            style={{ width: `${Math.min(100, count * 50)}%` }}
                          />
                        </div>
                        <span className="font-bold text-slate-900 w-6 text-right">{count}</span>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              {/* Métiers */}
              <div className="bg-white p-6 rounded-2xl border border-slate-200 shadow-sm">
                <h3 className="font-bold text-sm text-slate-900 mb-4 flex items-center gap-2">
                  <Layers className="w-4 h-4 text-emerald-600" />
                  Répartition des Métiers Agréés
                </h3>
                <div className="flex flex-wrap gap-2">
                  {Object.entries(stats.tradeBreakdown).map(([tr, count]: any) => (
                    <div key={tr} className="bg-slate-50 border border-slate-200 px-3 py-2 rounded-xl text-xs flex items-center gap-2">
                      <span className="font-semibold text-slate-800">{tr}</span>
                      <span className="bg-emerald-100 text-emerald-800 font-bold px-2 py-0.5 rounded-full text-[10px]">
                        {count}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          </div>
        )}

        {/* ----------------------------------------------------------------- */}
        {/* ONGLET 2 : FILE D'ATTENTE DE VÉRIFICATION ADMINISTRATIVE (CIN) */}
        {/* ----------------------------------------------------------------- */}
        {activeSubTab === 'verifications' && (
          <div className="space-y-4">
            <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm flex items-center justify-between">
              <div>
                <h2 className="text-base font-bold text-slate-900">
                  File d'Audit des Dossiers d'Agrément
                </h2>
                <p className="text-xs text-slate-500">
                  Conformité CNDP : vérification de la CIN marocaine avant toute apparition publique
                </p>
              </div>
              <span className="px-3 py-1 bg-amber-100 text-amber-900 rounded-full text-xs font-bold">
                {pendingVerifications.length} dossiers à traiter
              </span>
            </div>

            {pendingVerifications.length === 0 ? (
              <div className="bg-white p-12 rounded-2xl border border-slate-200 text-center">
                <CheckCircle2 className="w-12 h-12 text-emerald-500 mx-auto mb-3" />
                <h3 className="text-sm font-bold text-slate-900">Aucun dossier en attente</h3>
                <p className="text-xs text-slate-500 mt-1">Tous les artisans inscrits à Casablanca sont vérifiés.</p>
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {pendingVerifications.map((p) => (
                  <div key={p.id} className="bg-white p-5 rounded-2xl border-2 border-amber-200 shadow-sm flex flex-col justify-between">
                    <div>
                      <div className="flex items-start justify-between">
                        <div>
                          <span className="text-xs font-semibold uppercase text-amber-700 bg-amber-50 px-2.5 py-0.5 rounded">
                            En Attente d'Audit
                          </span>
                          <h3 className="font-bold text-base text-slate-900 mt-2">{p.publicName}</h3>
                          <p className="text-xs text-slate-500">ID: {p.id}</p>
                        </div>
                        <div className="text-right text-xs">
                          <span className="text-slate-500 block">N° CIN déclaré :</span>
                          <span className="font-mono font-bold text-slate-900 bg-slate-100 px-2 py-0.5 rounded">
                            {p.cinNumber || 'Non renseigné'}
                          </span>
                        </div>
                      </div>

                      <div className="mt-3 space-y-1 text-xs text-slate-600">
                        <p>📍 <strong>Quartier d'attache :</strong> Casablanca, {p.casablancaDistrict}</p>
                        <p>🔧 <strong>Métiers :</strong> {p.trades.join(', ')}</p>
                        <p>💰 <strong>Tarif horaire indicatif :</strong> {p.indicativeHourlyRate} MAD/h</p>
                        <p className="italic text-slate-500 mt-1">"{p.bio}"</p>
                      </div>

                      {/* Visionneuse CIN */}
                      <div className="mt-4 p-3 bg-slate-50 rounded-xl border border-slate-200 flex items-center justify-between text-xs">
                        <div className="flex items-center gap-2">
                          <Lock className="w-4 h-4 text-emerald-600" />
                          <span className="font-semibold text-slate-700">Pièces d'Identité Stockées (Chiffrement S3)</span>
                        </div>
                        <button
                          onClick={() => setSelectedProviderForAudit(p)}
                          className="bg-slate-200 hover:bg-slate-300 text-slate-800 px-2.5 py-1 rounded text-xs font-semibold flex items-center gap-1"
                        >
                          <Eye className="w-3.5 h-3.5" />
                          <span>Inspecter</span>
                        </button>
                      </div>
                    </div>

                    {/* Actions de décision */}
                    <div className="flex gap-2 mt-5 pt-3 border-t border-slate-100">
                      <button
                        onClick={() => handleDecision(p.id, 'APPROVED')}
                        className="flex-1 bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2 px-3 rounded-xl text-xs flex items-center justify-center gap-1 shadow-sm"
                      >
                        <Check className="w-4 h-4" />
                        <span>Valider & Agréer</span>
                      </button>
                      <button
                        onClick={() => {
                          setSelectedProviderForAudit(p);
                        }}
                        className="flex-1 bg-rose-50 hover:bg-rose-100 text-rose-700 border border-rose-200 font-bold py-2 px-3 rounded-xl text-xs flex items-center justify-center gap-1"
                      >
                        <X className="w-4 h-4" />
                        <span>Refuser avec motif</span>
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {/* ----------------------------------------------------------------- */}
        {/* ONGLET 3 : ANNUAIRE DES ARTISANS & GESTION DES STATUTS */}
        {/* ----------------------------------------------------------------- */}
        {activeSubTab === 'providers' && (
          <div className="space-y-4">
            <div className="bg-white p-4 rounded-2xl border border-slate-200 shadow-sm flex flex-col sm:flex-row gap-3 items-center justify-between">
              <div className="relative w-full sm:w-72">
                <Search className="w-4 h-4 absolute left-3 top-2.5 text-slate-400" />
                <input
                  type="text"
                  placeholder="Rechercher par nom, quartier..."
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  className="w-full pl-9 pr-3 py-1.5 text-xs bg-slate-50 border border-slate-200 rounded-lg focus:ring-2 focus:ring-emerald-500"
                />
              </div>

              <div className="flex items-center gap-2 text-xs w-full sm:w-auto">
                <span className="text-slate-500">Filtrer par statut :</span>
                <select
                  value={providerFilter}
                  onChange={(e) => setProviderFilter(e.target.value)}
                  className="px-2.5 py-1.5 bg-slate-50 border border-slate-200 rounded-lg text-xs font-semibold"
                >
                  <option value="ALL">Tous les statuts</option>
                  <option value="APPROVED">Validés (Visibles)</option>
                  <option value="PENDING">En Attente</option>
                  <option value="SUSPENDED">Suspendus</option>
                </select>
              </div>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200 shadow-sm overflow-hidden">
              <table className="min-w-full divide-y divide-slate-200 text-xs">
                <thead className="bg-slate-50 text-slate-500 font-semibold uppercase">
                  <tr>
                    <th className="px-4 py-3 text-left">Artisan</th>
                    <th className="px-4 py-3 text-left">Quartier Casablanca</th>
                    <th className="px-4 py-3 text-left">Métiers</th>
                    <th className="px-4 py-3 text-left">Étoiles & Avis</th>
                    <th className="px-4 py-3 text-left">Statut</th>
                    <th className="px-4 py-3 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-200">
                  {allProviders
                    .filter(p => providerFilter === 'ALL' || p.verificationStatus === providerFilter)
                    .filter(p => !searchQuery || p.publicName.toLowerCase().includes(searchQuery.toLowerCase()) || p.casablancaDistrict.toLowerCase().includes(searchQuery.toLowerCase()))
                    .map((p) => (
                      <tr key={p.id} className="hover:bg-slate-50">
                        <td className="px-4 py-3 font-bold text-slate-900">{p.publicName}</td>
                        <td className="px-4 py-3 text-slate-600">{p.casablancaDistrict}</td>
                        <td className="px-4 py-3 text-slate-600">{p.trades.join(', ')}</td>
                        <td className="px-4 py-3">
                          <div className="flex items-center gap-1 font-semibold text-slate-800">
                            <Star className="w-3.5 h-3.5 text-amber-500 fill-amber-500" />
                            <span>{p.averageRating}</span>
                            <span className="text-slate-400 font-normal">({p.reviewsCount})</span>
                          </div>
                        </td>
                        <td className="px-4 py-3">
                          <span className={`px-2 py-0.5 rounded font-bold text-[10px] ${
                            p.verificationStatus === 'APPROVED' ? 'bg-emerald-100 text-emerald-800' :
                            p.verificationStatus === 'PENDING' ? 'bg-amber-100 text-amber-800' :
                            'bg-rose-100 text-rose-800'
                          }`}>
                            {p.verificationStatus}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-right">
                          {p.verificationStatus === 'APPROVED' ? (
                            <button
                              onClick={() => handleStatusChange(p.id, 'SUSPENDED')}
                              className="text-rose-600 hover:text-rose-800 font-semibold"
                            >
                              Suspendre
                            </button>
                          ) : (
                            <button
                              onClick={() => handleStatusChange(p.id, 'APPROVED')}
                              className="text-emerald-600 hover:text-emerald-800 font-semibold"
                            >
                              Activer
                            </button>
                          )}
                        </td>
                      </tr>
                    ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* ----------------------------------------------------------------- */}
        {/* ONGLET 4 : LITIGES & ARBITRAGE */}
        {/* ----------------------------------------------------------------- */}
        {activeSubTab === 'disputes' && (
          <div className="space-y-4">
            <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm flex items-center justify-between">
              <div>
                <h2 className="text-base font-bold text-slate-900">
                  Centre d'Arbitrage des Litiges
                </h2>
                <p className="text-xs text-slate-500">
                  Traitement contradictoire des désaccords clients / artisans à Casablanca
                </p>
              </div>
              <span className="px-3 py-1 bg-rose-100 text-rose-900 rounded-full text-xs font-bold">
                {disputes.length} litiges ouverts
              </span>
            </div>

            {disputes.length === 0 ? (
              <div className="bg-white p-12 rounded-2xl border border-slate-200 text-center">
                <CheckCircle2 className="w-12 h-12 text-emerald-500 mx-auto mb-3" />
                <h3 className="text-sm font-bold text-slate-900">Aucun litige en cours</h3>
                <p className="text-xs text-slate-500 mt-1">Toutes les prestations se sont déroulées sans incident.</p>
              </div>
            ) : (
              <div className="space-y-4">
                {disputes.map((d) => (
                  <div key={d.request.id} className="bg-white p-5 rounded-2xl border-2 border-rose-200 shadow-sm">
                    <div className="flex flex-wrap items-start justify-between gap-3 pb-3 border-b border-slate-100">
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-rose-100 text-rose-800">
                            EN LITIGE (STATUT FIGÉ)
                          </span>
                          <span className="text-xs font-bold text-slate-500">ID: {d.request.id}</span>
                        </div>
                        <h3 className="text-base font-bold text-slate-900 mt-1">{d.request.title}</h3>
                        <p className="text-xs text-rose-700 font-medium mt-0.5">Motif : {d.request.description}</p>
                      </div>

                      <div className="text-right text-xs">
                        <span className="text-slate-500 block">Montant du devis convenu :</span>
                        <span className="text-lg font-black text-slate-900">
                          {d.latestQuote?.totalPrice || 0} MAD
                        </span>
                      </div>
                    </div>

                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 mt-3 text-xs">
                      <div>
                        <span className="text-slate-500 block">Client déclarant :</span>
                        <span className="font-bold text-slate-800">{d.client?.fullName || 'Client'}</span>
                      </div>
                      <div>
                        <span className="text-slate-500 block">Prestataire concerné :</span>
                        <span className="font-bold text-slate-800">{d.provider?.publicName || 'Artisan'}</span>
                      </div>
                    </div>

                    {/* Actions d'arbitrage */}
                    <div className="flex flex-wrap gap-2 mt-4 pt-3 border-t border-slate-100">
                      <button
                        onClick={() => handleResolveDispute(d.request.id, 'CLOSE_AMICABLE')}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-1.5 px-3 rounded-lg text-xs"
                      >
                        Clôturer à l'amiable (Travail validé)
                      </button>
                      <button
                        onClick={() => handleResolveDispute(d.request.id, 'DISMISS')}
                        className="bg-slate-700 hover:bg-slate-800 text-white font-bold py-1.5 px-3 rounded-lg text-xs"
                      >
                        Annuler la prestation sans frais
                      </button>
                      <button
                        onClick={() => handleResolveDispute(d.request.id, 'SANCTION_WARNING')}
                        className="bg-rose-100 hover:bg-rose-200 text-rose-800 font-bold py-1.5 px-3 rounded-lg text-xs"
                      >
                        Avertissement formel
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {/* ----------------------------------------------------------------- */}
        {/* ONGLET 5 : MODÉRATION DES AVIS */}
        {/* ----------------------------------------------------------------- */}
        {activeSubTab === 'reviews' && (
          <div className="space-y-4">
            <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm">
              <h2 className="text-base font-bold text-slate-900">
                Modération des Avis Déposés après Clôture
              </h2>
              <p className="text-xs text-slate-500">
                Seuls les avis conformes aux règles de respect et exempts de diffamation restent publiés
              </p>
            </div>

            <div className="space-y-3">
              {reviews.map((r) => (
                <div key={r.id} className="bg-white p-4 rounded-xl border border-slate-200 shadow-sm flex items-start justify-between">
                  <div>
                    <div className="flex items-center gap-2">
                      <div className="flex items-center text-amber-500">
                        {Array.from({ length: r.rating }).map((_, i) => (
                          <Star key={i} className="w-3.5 h-3.5 fill-amber-500" />
                        ))}
                      </div>
                      <span className="font-bold text-xs text-slate-900">{r.clientName}</span>
                      <span className="text-slate-400 text-xs">sur {r.providerName}</span>
                    </div>
                    <p className="text-xs text-slate-700 mt-1 italic">"{r.comment}"</p>
                    <span className="text-[10px] text-slate-400 mt-1 block">{r.createdAt}</span>
                  </div>

                  <div>
                    {r.moderationStatus === 'APPROVED' ? (
                      <button
                        onClick={() => handleModerateReview(r.id, 'FLAGGED')}
                        className="bg-rose-50 text-rose-700 hover:bg-rose-100 px-3 py-1.5 rounded-lg text-xs font-semibold"
                      >
                        Masquer cet avis
                      </button>
                    ) : (
                      <button
                        onClick={() => handleModerateReview(r.id, 'APPROVED')}
                        className="bg-emerald-50 text-emerald-700 hover:bg-emerald-100 px-3 py-1.5 rounded-lg text-xs font-semibold"
                      >
                        Réhabiliter
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* ----------------------------------------------------------------- */}
        {/* ONGLET 6 : JOURNAL D'AUDIT IMMUABLE */}
        {/* ----------------------------------------------------------------- */}
        {activeSubTab === 'audit' && (
          <div className="space-y-4">
            <div className="bg-white p-5 rounded-2xl border border-slate-200 shadow-sm">
              <h2 className="text-base font-bold text-slate-900">
                Journal d'Audit Immuable des Actions Administratives
              </h2>
              <p className="text-xs text-slate-500">
                Traçabilité opposable de toutes les validations, refus, suspensions et arbitrages
              </p>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200 shadow-sm overflow-hidden">
              <div className="divide-y divide-slate-100">
                {auditLogs.map((log) => (
                  <div key={log.id} className="p-4 flex items-center justify-between text-xs hover:bg-slate-50">
                    <div>
                      <span className="font-mono font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded">
                        {log.action}
                      </span>
                      <span className="font-semibold text-slate-800 ml-2">Cible: {log.targetType} ({log.targetId})</span>
                      <span className="text-slate-500 ml-2">par {log.adminName}</span>
                    </div>
                    <span className="text-[11px] text-slate-400 font-mono">{log.createdAt}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}

      </main>

      {/* MODAL D'INSPECTION CIN SÉCURISÉE */}
      {selectedProviderForAudit && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-lg w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <div>
                <h3 className="font-bold text-base text-slate-900">Audit de la CIN de {selectedProviderForAudit.publicName}</h3>
                <p className="text-xs text-slate-500">Contrôle de conformité et d'authenticité</p>
              </div>
              <button 
                onClick={() => setSelectedProviderForAudit(null)}
                className="text-slate-400 hover:text-slate-600 font-bold"
              >
                ✕
              </button>
            </div>

            <div className="space-y-3 text-xs">
              <div className="grid grid-cols-2 gap-2 bg-slate-50 p-3 rounded-xl">
                <div>
                  <span className="text-slate-500 block">N° CIN officiel :</span>
                  <span className="font-mono font-bold text-slate-900">{selectedProviderForAudit.cinNumber || 'BK123456'}</span>
                </div>
                <div>
                  <span className="text-slate-500 block">Quartier d'attache :</span>
                  <span className="font-bold text-slate-900">{selectedProviderForAudit.casablancaDistrict}</span>
                </div>
              </div>

              {/* Simulation de visionneuse Recto/Verso avec filigrane CNDP */}
              <div className="p-4 bg-slate-100 rounded-xl border border-dashed border-slate-300 text-center space-y-2">
                <div className="w-full h-32 bg-slate-200 rounded-lg flex items-center justify-center text-slate-500 font-mono text-xs">
                  [ Aperçu sécurisé CIN Recto / Verso ]
                </div>
                <span className="text-[10px] text-emerald-800 font-semibold block">
                  🔒 Document chiffré AES-256 consulté sous habilitation légale Loi 09-08
                </span>
              </div>

              <div>
                <label className="block text-slate-700 font-semibold mb-1">Motif de refus éventuel (obligatoire si rejeté)</label>
                <input
                  type="text"
                  placeholder="ex: Document flou, date de validité dépassée..."
                  value={rejectReason}
                  onChange={(e) => setRejectReason(e.target.value)}
                  className="w-full p-2 border border-slate-300 rounded-lg text-xs"
                />
              </div>
            </div>

            <div className="flex gap-2 pt-2 border-t border-slate-100">
              <button
                onClick={() => handleDecision(selectedProviderForAudit.id, 'APPROVED')}
                className="flex-1 bg-emerald-600 hover:bg-emerald-700 text-white font-bold py-2 rounded-xl text-xs"
              >
                Valider et Attribuer le Badge
              </button>
              <button
                onClick={() => handleDecision(selectedProviderForAudit.id, 'REJECTED')}
                className="flex-1 bg-rose-600 hover:bg-rose-700 text-white font-bold py-2 rounded-xl text-xs"
              >
                Refuser le Dossier
              </button>
            </div>
          </div>
        </div>
      )}

    </div>
  );
}

