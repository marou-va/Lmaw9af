import { GeoService } from './geo.service';
import { ProviderProfile, Quote, ServiceRequest } from '../types';

export interface QuoteRecommendation {
  travelPrice: number;
  estimatedTravelMinutes: number;
  estimatedDuration: string;
  drivingDistanceKm: number;
  sampleCount: number;
  source: 'DISTANCE_BASELINE' | 'ACCEPTED_QUOTES' | 'ACTUAL_OUTCOMES';
}

interface WeightedValue {
  value: number;
  weight: number;
}

export interface DrivingEstimateOverride {
  drivingDistanceKm: number;
  durationMinutes: number;
}

export class QuoteRecommendationService {
  static recommend(
    request: ServiceRequest,
    provider: ProviderProfile,
    requests: ServiceRequest[],
    providers: ProviderProfile[],
    quotes: Quote[],
    drivingEstimate?: DrivingEstimateOverride | null,
  ): QuoteRecommendation {
    const directDistance = GeoService.calculateDistanceKm(
      request.latitude,
      request.longitude,
      provider.latitude,
      provider.longitude,
    );
    const driving = drivingEstimate ??
      GeoService.estimateDrivingTimeAndDistance(directDistance);
    const canChargeTravel = request.displacementMode === 'MODE_B_PROVIDER_MOVES';
    const baselinePrice = canChargeTravel
      ? GeoService.suggestTravelCost(driving.drivingDistanceKm)
      : 0;
    const baselineMinutes = request.displacementMode === 'NO_TRAVEL'
      ? 0
      : driving.durationMinutes;

    const acceptedPrices: WeightedValue[] = [];
    const acceptedTravelMinutes: WeightedValue[] = [];
    const acceptedWorkMinutes: WeightedValue[] = [];
    const actualPrices: WeightedValue[] = [];
    const actualTravelMinutes: WeightedValue[] = [];

    for (const historicalRequest of requests) {
      if (
        historicalRequest.id === request.id ||
        historicalRequest.serviceCategory !== request.serviceCategory ||
        historicalRequest.displacementMode !== request.displacementMode
      ) {
        continue;
      }

      const historicalProvider = providers.find(
        (candidate) => candidate.id === historicalRequest.providerId,
      );
      if (!historicalProvider) continue;

      const historicalDirectDistance = GeoService.calculateDistanceKm(
        historicalRequest.latitude,
        historicalRequest.longitude,
        historicalProvider.latitude,
        historicalProvider.longitude,
      );
      const historicalDrivingDistance =
        GeoService.estimateDrivingTimeAndDistance(historicalDirectDistance).drivingDistanceKm;
      const distanceDifference = Math.abs(historicalDrivingDistance - driving.drivingDistanceKm);
      if (distanceDifference > Math.max(3, driving.drivingDistanceKm * 0.5)) continue;

      const weight = 1 / (1 + distanceDifference);
      const acceptedQuote = quotes.find(
        (quote) => quote.requestId === historicalRequest.id && quote.status === 'ACCEPTED',
      );
      if (acceptedQuote) {
        if (canChargeTravel) {
          acceptedPrices.push({ value: acceptedQuote.travelPrice, weight });
        }
        if (acceptedQuote.estimatedTravelMinutes && acceptedQuote.estimatedTravelMinutes > 0) {
          acceptedTravelMinutes.push({
            value: acceptedQuote.estimatedTravelMinutes,
            weight,
          });
        }
        const workMinutes = parseDurationMinutes(acceptedQuote.estimatedDuration);
        if (workMinutes !== null) acceptedWorkMinutes.push({ value: workMinutes, weight });
      }

      if (historicalRequest.travelOutcome) {
        if (canChargeTravel) {
          actualPrices.push({
            value: historicalRequest.travelOutcome.actualTravelPrice,
            weight: weight * 3,
          });
        }
        if (historicalRequest.travelOutcome.actualTravelMinutes > 0) {
          actualTravelMinutes.push({
            value: historicalRequest.travelOutcome.actualTravelMinutes,
            weight: weight * 3,
          });
        }
      }
    }

    const priceSamples = [...acceptedPrices, ...actualPrices];
    const travelTimeSamples = [...acceptedTravelMinutes, ...actualTravelMinutes];
    const price = canChargeTravel ? weightedAverage(baselinePrice, priceSamples) : 0;
    const travelMinutes = request.displacementMode === 'NO_TRAVEL'
      ? 0
      : weightedAverage(baselineMinutes, travelTimeSamples);
    const workMinutes = weightedAverage(90, acceptedWorkMinutes);
    const actualSampleCount = actualPrices.length + actualTravelMinutes.length;
    const acceptedSampleCount = acceptedPrices.length + acceptedTravelMinutes.length + acceptedWorkMinutes.length;

    return {
      travelPrice: Math.round(price / 5) * 5,
      estimatedTravelMinutes: Math.max(0, Math.round(travelMinutes)),
      estimatedDuration: formatDuration(Math.round(workMinutes)),
      drivingDistanceKm: driving.drivingDistanceKm,
      sampleCount: actualSampleCount + acceptedSampleCount,
      source: actualSampleCount > 0
        ? 'ACTUAL_OUTCOMES'
        : acceptedSampleCount > 0
          ? 'ACCEPTED_QUOTES'
          : 'DISTANCE_BASELINE',
    };
  }
}

function weightedAverage(baseline: number, samples: WeightedValue[]): number {
  const totalWeight = samples.reduce((sum, sample) => sum + sample.weight, 1);
  return samples.reduce((sum, sample) => sum + sample.value * sample.weight, baseline) / totalWeight;
}

function parseDurationMinutes(value: string): number | null {
  const normalized = value.toLowerCase().replace(',', '.').trim();
  const hourMinute = normalized.match(/(\d+(?:\.\d+)?)\s*h(?:\s*(\d{1,2}))?/);
  if (hourMinute) {
    return Number(hourMinute[1]) * 60 + Number(hourMinute[2] || 0);
  }

  const hours = normalized.match(/(\d+(?:\.\d+)?)\s*(?:heures?|hours?)/);
  if (hours) return Number(hours[1]) * 60;

  const minutes = normalized.match(/(\d+)\s*(?:minutes?|mins?)/);
  if (minutes) return Number(minutes[1]);

  return null;
}

function formatDuration(minutes: number): string {
  if (minutes < 60) return `${minutes} min`;
  const hours = Math.floor(minutes / 60);
  const remainder = minutes % 60;
  return remainder === 0 ? `${hours} h` : `${hours}h${String(remainder).padStart(2, '0')}`;
}
