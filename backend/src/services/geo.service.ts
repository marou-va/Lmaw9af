import { CasablancaDistrict } from '../types';

export const CASABLANCA_DISTRICTS: CasablancaDistrict[] = [
  { id: 'maarif', nameFr: 'Maârif', nameAr: 'المعاريف', latitude: 33.5821, longitude: -7.6366, zone: 'Centre' },
  { id: 'bourgogne', nameFr: 'Bourgogne', nameAr: 'بوركون', latitude: 33.5975, longitude: -7.6438, zone: 'Centre' },
  { id: 'gauthier', nameFr: 'Gauthier', nameAr: 'غوتيه', latitude: 33.5905, longitude: -7.6252, zone: 'Centre' },
  { id: 'anfa', nameFr: 'Anfa Supérieur', nameAr: 'أنفا العليا', latitude: 33.5867, longitude: -7.6622, zone: 'Ouest' },
  { id: 'ain_diab', nameFr: 'Aïn Diab', nameAr: 'عين الذئاب', latitude: 33.5843, longitude: -7.6835, zone: 'Ouest' },
  { id: 'derb_sultan', nameFr: 'Derb Sultan', nameAr: 'درب السلطان', latitude: 33.5684, longitude: -7.6074, zone: 'Sud' },
  { id: 'hay_hassani', nameFr: 'Hay Hassani', nameAr: 'الحي الحسني', latitude: 33.5583, longitude: -7.6744, zone: 'Sud' },
  { id: 'oulfa', nameFr: 'Oulfa', nameAr: 'الألفة', latitude: 33.5458, longitude: -7.6833, zone: 'Sud' },
  { id: 'sidi_maarouf', nameFr: 'Sidi Maârouf (Casanearshore)', nameAr: 'سيدي معروف', latitude: 33.5322, longitude: -7.6415, zone: 'Périphérie' },
  { id: 'californie', nameFr: 'Californie', nameAr: 'كاليفورنيا', latitude: 33.5416, longitude: -7.6186, zone: 'Sud' },
  { id: 'roches_noires', nameFr: 'Roches Noires', nameAr: 'الصخور السوداء', latitude: 33.5997, longitude: -7.5912, zone: 'Est' },
  { id: 'belvedere', nameFr: 'Belvédère', nameAr: 'بلفيدير', latitude: 33.5925, longitude: -7.5991, zone: 'Est' },
  { id: 'ain_sebaa', nameFr: 'Aïn Sebaâ', nameAr: 'عين السبع', latitude: 33.6062, longitude: -7.5348, zone: 'Est' },
  { id: 'hay_mohammadi', nameFr: 'Hay Mohammadi', nameAr: 'الحي المحمدي', latitude: 33.5872, longitude: -7.5689, zone: 'Est' },
  { id: 'sidi_moumen', nameFr: 'Sidi Moumen', nameAr: 'سيدي مومن', latitude: 33.5844, longitude: -7.5251, zone: 'Est' },
  { id: 'sbata', nameFr: 'Sbata', nameAr: 'سباتة', latitude: 33.5492, longitude: -7.5833, zone: 'Sud' }
];

export class GeoService {
  /**
   * Calcul de la distance orthodromique (Haversine / PostGIS ST_DistanceSphere) en kilomètres
   */
  static calculateDistanceKm(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const R = 6371; // Rayon de la Terre en km
    const dLat = this.deg2rad(lat2 - lat1);
    const dLon = this.deg2rad(lon2 - lon1);
    const a =
      Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(this.deg2rad(lat1)) * Math.cos(this.deg2rad(lat2)) *
      Math.sin(dLon / 2) * Math.sin(dLon / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return Math.round(R * c * 10) / 10;
  }

  /**
   * Estimation du trajet routier à Casablanca (facteur de sinuosité et trafic urbain)
   */
  static estimateDrivingTimeAndDistance(distanceKm: number): { drivingDistanceKm: number; durationMinutes: number } {
    // Facteur d'itinéraire urbain moyen à Casablanca ~ 1.32x distance à vol d'oiseau
    const drivingDistance = Math.round(distanceKm * 1.32 * 10) / 10;
    // Vitesse moyenne en agglomération casablancaise ~ 24 km/h en journée
    const durationMinutes = Math.max(8, Math.round((drivingDistance / 24) * 60));
    return {
      drivingDistanceKm: drivingDistance,
      durationMinutes
    };
  }

  /**
   * Recommandation de coût indicatif de déplacement pour Casablanca (MAD)
   */
  static suggestTravelCost(distanceKm: number): number {
    if (distanceKm <= 3) return 30; // Proximité directe quartier
    if (distanceKm <= 8) return 50; // Quartier mitoyen
    if (distanceKm <= 15) return 70; // Traversée urbaine
    return 100; // Périphérie / Grand Casablanca
  }

  /**
   * Floutage des coordonnées pour protection de la vie privée avant acceptation du devis
   * Retourne un polygone approximatif de ~600m sans donner l'adresse exacte
   */
  static blurCoordinates(lat: number, lon: number): { lat: number; lon: number } {
    const jitterLat = (Math.random() - 0.5) * 0.005;
    const jitterLon = (Math.random() - 0.5) * 0.005;
    return {
      lat: Math.round((lat + jitterLat) * 1000) / 1000,
      lon: Math.round((lon + jitterLon) * 1000) / 1000
    };
  }

  static getDistrictById(id: string): CasablancaDistrict | undefined {
    const normalize = (value: string) => value
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/\s*\([^)]*\)/g, '')
      .trim()
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '_')
      .replace(/^_+|_+$/g, '');
    const key = normalize(id);
    return CASABLANCA_DISTRICTS.find(d => normalize(d.id) === key || normalize(d.nameFr) === key);
  }

  private static deg2rad(deg: number): number {
    return deg * (Math.PI / 180);
  }
}

