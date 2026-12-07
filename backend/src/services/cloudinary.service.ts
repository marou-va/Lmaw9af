export interface CloudinaryUploadResult {
  fileUrl: string;
  filename: string;
}

export class CloudinaryService {
  static async uploadImage(
    buffer: Buffer,
    originalName: string,
    mimeType: string,
  ): Promise<CloudinaryUploadResult | null> {
    const cloudName = process.env.CLOUDINARY_CLOUD_NAME?.trim();
    const uploadPreset = process.env.CLOUDINARY_UPLOAD_PRESET?.trim();
    if (!cloudName || !uploadPreset) return null;
    if (!/^[a-zA-Z0-9_-]+$/.test(cloudName)) {
      throw new Error('Le Cloud name Cloudinary est invalide.');
    }

    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 60_000);
    const form = new FormData();
    form.append('upload_preset', uploadPreset);
    form.append(
      'file',
      new Blob([new Uint8Array(buffer)], { type: mimeType }),
      originalName,
    );

    try {
      const response = await fetch(
        `https://api.cloudinary.com/v1_1/${cloudName}/image/upload`,
        { method: 'POST', body: form, signal: controller.signal },
      );
      const payload = (await response.json()) as {
        secure_url?: string;
        public_id?: string;
        error?: { message?: string };
      };

      if (!response.ok) {
        throw new Error(payload.error?.message || 'Cloudinary a refusé la photo.');
      }
      if (!payload.secure_url || !payload.public_id) {
        throw new Error('Cloudinary a renvoyé une réponse incomplète.');
      }

      return { fileUrl: payload.secure_url, filename: payload.public_id };
    } catch (error) {
      if (controller.signal.aborted) {
        throw new Error('Le téléversement vers Cloudinary a dépassé le délai autorisé.');
      }
      throw error;
    } finally {
      clearTimeout(timeout);
    }
  }
}
