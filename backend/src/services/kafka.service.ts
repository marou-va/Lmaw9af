import { Kafka, Producer, Consumer, logLevel } from 'kafkajs';

export interface KafkaEventPayload<T = any> {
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
    const brokers = brokersEnv.split(',');

    try {
      this.kafka = new Kafka({
        clientId: 'lmaw9af-service',
        brokers,
        logLevel: logLevel.NOTHING,
        retry: { retries: 2, initialRetryTime: 300 }
      });

      this.producer = this.kafka.producer();
      await this.producer.connect();
      this.isConnected = true;
      console.log(`[Kafka] Connecté avec succès au cluster Kafka (${brokersEnv})`);
    } catch (err: any) {
      console.warn(`[Kafka] Cluster Kafka externe non joignable (${brokersEnv}). Utilisation du bus d'événements Kafka en mémoire pour le développement.`);
      this.isConnected = false;
    }
  }

  /**
   * Publication d'un événement sur un topic Kafka
   */
  public async publishEvent<T>(topic: string, data: T, key?: string): Promise<void> {
    const eventPayload: KafkaEventPayload<T> = {
      topic,
      key,
      data,
      timestamp: new Date().toISOString(),
      eventId: Math.random().toString(36).substring(2, 15)
    };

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

