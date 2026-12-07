export type RoutePoint = [latitude: number, longitude: number];

export interface DrivingRoute {
  distanceKm: number;
  durationMinutes: number;
  points: RoutePoint[];
}

interface CachedRoute {
  expiresAt: number;
  promise: Promise<DrivingRoute | null>;
}

/**
 * Calls a private/self-hosted OSRM endpoint when configured. The public OSRM
 * demo is deliberately not used so precise client locations are not sent to a
 * third party and its low-volume policy is not exceeded.
 */
export class OsmRoutingService {
  private static readonly cache = new Map<string, CachedRoute>();
  private static readonly cacheTtlMs = 60_000;

  static async getDrivingRoute(
    originLat: number,
    originLon: number,
    destinationLat: number,
    destinationLon: number,
  ): Promise<DrivingRoute | null> {
    const baseUrl = process.env.OSRM_BASE_URL?.trim().replace(/\/+$/, '');
    if (!baseUrl) return null;

    const key = [originLat, originLon, destinationLat, destinationLon]
      .map((coordinate) => coordinate.toFixed(4))
      .join(',');
    const cached = this.cache.get(key);
    if (cached && cached.expiresAt > Date.now()) return cached.promise;
    if (cached) this.cache.delete(key);

    const promise = this.fetchRoute(
      baseUrl,
      originLat,
      originLon,
      destinationLat,
      destinationLon,
    );
    this.cache.set(key, { expiresAt: Date.now() + this.cacheTtlMs, promise });

    const route = await promise;
    if (!route) this.cache.delete(key);
    return route;
  }

  private static async fetchRoute(
    baseUrl: string,
    originLat: number,
    originLon: number,
    destinationLat: number,
    destinationLon: number,
  ): Promise<DrivingRoute | null> {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 4_000);
    const coordinates = `${originLon},${originLat};${destinationLon},${destinationLat}`;
    const url = `${baseUrl}/route/v1/driving/${coordinates}?overview=full&geometries=geojson&steps=false`;

    try {
      const response = await fetch(url, {
        signal: controller.signal,
        headers: { Accept: 'application/json' },
      });
      if (!response.ok) return null;

      const payload = (await response.json()) as {
        code?: string;
        routes?: Array<{
          distance?: number;
          duration?: number;
          geometry?: { coordinates?: unknown };
        }>;
      };
      const route = payload.routes?.[0];
      const distanceMeters = route?.distance;
      const durationSeconds = route?.duration;
      const rawPoints = route?.geometry?.coordinates;
      if (
        payload.code !== 'Ok' ||
        typeof distanceMeters !== 'number' ||
        !Number.isFinite(distanceMeters) ||
        typeof durationSeconds !== 'number' ||
        !Number.isFinite(durationSeconds) ||
        !Array.isArray(rawPoints)
      ) {
        return null;
      }

      const points = rawPoints
        .filter(
          (point): point is [number, number] =>
            Array.isArray(point) &&
            point.length >= 2 &&
            Number.isFinite(point[0]) &&
            Number.isFinite(point[1]) &&
            point[0] >= -180 &&
            point[0] <= 180 &&
            point[1] >= -90 &&
            point[1] <= 90,
        )
        // OSRM GeoJSON coordinates are [longitude, latitude].
        .map(([longitude, latitude]) => [latitude, longitude] as RoutePoint);
      if (points.length < 2) return null;

      return {
        distanceKm: Math.round((distanceMeters / 1000) * 10) / 10,
        durationMinutes: Math.max(1, Math.round(durationSeconds / 60)),
        points,
      };
    } catch {
      return null;
    } finally {
      clearTimeout(timeout);
    }
  }
}
