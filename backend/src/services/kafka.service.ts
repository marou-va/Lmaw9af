import { Kafka, Producer, Consumer, logLevel } from 'kafkajs';

export interface KafkaEventPayload<T = any> {
  [key: string]: any;
  topic: string;
  key?: string;
  data: T;
  timestamp: string;
  eventId: string;
}

export class KafkaService {
  private static instance: KafkaService;
  private kafka: Kafka | null = null;
  private producer: Producer | null = null;
  private consumer: Consumer | null = null;
  private isConnected = false;
  private listeners: Map<string, Array<(payload: any) => Promise<void> | void>> = new Map();
  private externalListeners: Map<string, Array<(payload: any) => Promise<void> | void>> = new Map();

  private constructor() {
    this.initKafka();
  }

  public static getInstance(): KafkaService {
    if (!KafkaService.instance) {
      KafkaService.instance = new KafkaService();
    }
    return KafkaService.instance;
  }

  private async initKafka() {
    const brokersEnv = process.env.KAFKA_BROKERS || 'localhost:9092';
    let firstFailureLogged = false;
    while (!this.isConnected) {
      try {
        this.kafka = new Kafka({
          clientId: 'lmaw9af-service',
          brokers: brokersEnv.split(','),
          logLevel: logLevel.NOTHING,
          retry: { retries: 2, initialRetryTime: 300 }
        });
        this.producer = this.kafka.producer();
        await this.producer.connect();
        this.consumer = this.kafka.consumer({ groupId: 'lmaw9af-api-sedona-results' });
        await this.consumer.connect();
        await this.consumer.subscribe({ topic: 'lmaw9af.sedona.spatial_analysis', fromBeginning: false });
        await this.consumer.run({ eachMessage: async ({ topic, message }) => {
          if (!message.value) return;
          try {
            const payload = JSON.parse(message.value.toString());
            for (const handler of this.externalListeners.get(topic) || []) await handler(payload);
          } catch (error) {
            console.error(`[Kafka] Invalid external event on ${topic}:`, error);
          }
        }});
        this.isConnected = true;
        console.log(`[Kafka] Connected to ${brokersEnv}`);
      } catch (error) {
        this.isConnected = false;
        await this.producer?.disconnect().catch(() => undefined);
        await this.consumer?.disconnect().catch(() => undefined);
        if (!firstFailureLogged) {
          console.warn(`[Kafka] Broker unavailable (${brokersEnv}); local events remain active while reconnection continues.`);
          firstFailureLogged = true;
        }
        await new Promise(resolve => setTimeout(resolve, 5000));
      }
    }
  }

  public subscribeExternal(topic: string, handler: (payload: any) => Promise<void> | void): void {
    const handlers = this.externalListeners.get(topic) || [];
    handlers.push(handler);
    this.externalListeners.set(topic, handlers);
  }
  /**
   * Publication d'un événement sur un topic Kafka
   */
  public async publishEvent<T>(topic: string, data: T, key?: string): Promise<void> {
    const eventPayload = this.buildEventPayload(topic, data, key);

    console.log(`[Kafka Event Emitted] [Topic: ${topic}] EventID: ${eventPayload.eventId}`);

    if (this.isConnected && this.producer) {
      try {
        await this.producer.send({
          topic,
          messages: [
            {
              key: key || eventPayload.eventId,
              value: JSON.stringify(eventPayload)
            }
          ]
        });
      } catch (error) {
        console.error(`[Kafka] Erreur lors de l'envoi sur le topic ${topic}:`, error);
      }
    }

    // Trigger local subscribers (asynchronous processing)
    const handlers = this.listeners.get(topic) || [];
    for (const handler of handlers) {
      try {
        await handler(eventPayload);
      } catch (handlerErr) {
        console.error(`[Kafka Subscriber Error] [Topic: ${topic}]:`, handlerErr);
      }
    }
  }

  /** Publie un événement essentiel et échoue si Kafka ne l'a pas accepté. */
  public async publishRequiredEvent<T>(topic: string, data: T, key?: string): Promise<void> {
    if (!this.isConnected || !this.producer) {
      throw new Error('Kafka est indisponible. Aucun événement de localisation n’a été enregistré.');
    }
    const eventPayload = this.buildEventPayload(topic, data, key);
    await this.producer.send({
      topic,
      messages: [{
        key: key || eventPayload.eventId,
        value: JSON.stringify(eventPayload),
      }],
    });
  }

  private buildEventPayload<T>(topic: string, data: T, key?: string): KafkaEventPayload<T> {
    const eventData = data && typeof data === 'object' ? data as Record<string, any> : {};
    const defaultEventType = topic === 'lmaw9af.requests.created'
      ? 'request_created'
      : topic === 'lmaw9af.requests.closed'
        ? 'request_closed'
        : topic === 'lmaw9af.quotes.accepted'
          ? 'quote_accepted'
          : topic;
    const timestamp = new Date().toISOString();
    const eventId = eventData.eventId ?? eventData.event_id ?? Math.random().toString(36).substring(2, 15);
    return {
      ...eventData,
      event_type: eventData.eventType ?? eventData.event_type ?? defaultEventType,
      request_id: eventData.requestId ?? eventData.request_id,
      client_id: eventData.clientId ?? eventData.client_id,
      provider_id: eventData.providerId ?? eventData.provider_id,
      category_id: eventData.serviceCategory ?? eventData.categoryId ?? eventData.category_id,
      district_id: eventData.casablancaDistrict ?? eventData.districtId ?? eventData.district_id,
      request_latitude: eventData.requestLatitude ?? eventData.request_latitude,
      request_longitude: eventData.requestLongitude ?? eventData.request_longitude,
      latitude: eventData.latitude,
      longitude: eventData.longitude,
      accuracy_m: eventData.accuracyMeters ?? eventData.accuracy_m,
      captured_at: eventData.capturedAt ?? eventData.captured_at ?? timestamp,
      received_at: timestamp,
      status: eventData.status,
      topic,
      key,
      data,
      timestamp,
      eventId,
      event_id: eventId,
    };
  }

  /**
   * Abonnement à un topic Kafka pour les notifications et les audit logs
   */
  public subscribe(topic: string, handler: (payload: any) => Promise<void> | void): void {
    if (!this.listeners.has(topic)) {
      this.listeners.set(topic, []);
    }
    this.listeners.get(topic)!.push(handler);
    console.log(`[Kafka] Consommateur enregistré pour le topic: ${topic}`);
  }
}

