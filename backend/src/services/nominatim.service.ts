export interface AddressSearchResult {
  displayName: string;
  latitude: number;
  longitude: number;
  district?: string;
}

interface NominatimResult {
  display_name?: string;
  lat?: string;
  lon?: string;
  address?: Record<string, string | undefined>;
}

export class NominatimService {
  private static readonly cache = new Map<
    string,
    { expiresAt: number; results: AddressSearchResult[] }
  >();
  private static queue: Promise<void> = Promise.resolve();
  private static lastRequestAt = 0;
  private static readonly minRequestIntervalMs = 1_100;

  static async searchCasablancaAddress(query: string): Promise<AddressSearchResult[]> {
    const normalizedQuery = query.trim().replace(/\s+/g, ' ');
    const cacheKey = normalizedQuery.toLocaleLowerCase('fr-MA');
    const cached = this.cache.get(cacheKey);
    if (cached && cached.expiresAt > Date.now()) return cached.results;

    const baseUrl = (process.env.NOMINATIM_BASE_URL || 'https://nominatim.openstreetmap.org')
      .trim()
      .replace(/\/+$/, '');
    const url = new URL(`${baseUrl}/search`);
    url.searchParams.set('format', 'jsonv2');
    url.searchParams.set('addressdetails', '1');
    url.searchParams.set('limit', '5');
    url.searchParams.set('countrycodes', 'ma');
    url.searchParams.set('viewbox', '-7.9,33.4,-7.4,33.8');
    url.searchParams.set('bounded', '1');
    url.searchParams.set('q', normalizedQuery);

    const results = await this.enqueueRequest(async () => {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 8_000);
      try {
        const response = await fetch(url, {
          signal: controller.signal,
          headers: {
            Accept: 'application/json',
            'User-Agent': process.env.NOMINATIM_USER_AGENT ||
              'Lmaw9af/1.0 (Casablanca home-services platform)',
          },
        });
        if (!response.ok) throw new Error(`Recherche d’adresse indisponible (HTTP ${response.status}).`);
        const payload = (await response.json()) as NominatimResult[];
        return payload.flatMap((item) => {
          const latitude = Number(item.lat);
          const longitude = Number(item.lon);
          if (
            !item.display_name ||
            !Number.isFinite(latitude) ||
            !Number.isFinite(longitude) ||
            latitude < 33.4 || latitude > 33.8 ||
            longitude < -7.9 || longitude > -7.4
          ) return [];

          const address = item.address || {};
          const district = address.suburb || address.neighbourhood ||
            address.city_district || address.borough;
          return [{ displayName: item.display_name, latitude, longitude, district }];
        });
      } catch (error) {
        if (controller.signal.aborted) {
          throw new Error('La recherche d’adresse a dépassé le délai autorisé.');
        }
        throw error;
      } finally {
        clearTimeout(timeout);
      }
    });

    this.cache.set(cacheKey, { expiresAt: Date.now() + 6 * 60 * 60 * 1000, results });
    return results;
  }

  private static enqueueRequest<T>(work: () => Promise<T>): Promise<T> {
    const result = this.queue.then(async () => {
      const waitMs = this.minRequestIntervalMs - (Date.now() - this.lastRequestAt);
      if (waitMs > 0) await new Promise((resolve) => setTimeout(resolve, waitMs));
      this.lastRequestAt = Date.now();
      return work();
    });
    this.queue = result.then(() => undefined, () => undefined);
    return result;
  }
}
