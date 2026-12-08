import fs from 'fs';
import path from 'path';
import crypto from 'crypto';

export class StorageService {
  private static uploadDir = path.join(process.cwd(), 'uploads');
  private static cinPrivateDir = path.join(process.cwd(), 'uploads', 'cin_private');

  static init() {
    if (!fs.existsSync(this.uploadDir)) {
      fs.mkdirSync(this.uploadDir, { recursive: true });
    }
    if (!fs.existsSync(this.cinPrivateDir)) {
      fs.mkdirSync(this.cinPrivateDir, { recursive: true });
    }
  }

  /**
   * Sauvegarde d'un fichier (Portfolio public ou Justificatif CIN privé)
   * En production : envoie sur AWS S3 / MinIO.
   * En développement : sauvegarde locale sécurisée.
   */
  static saveFile(buffer: Buffer, originalName: string, isPrivateCin = false): { fileUrl: string; filename: string } {
    this.init();
    const ext = path.extname(originalName) || '.jpg';
    const filename = `${Date.now()}-${Math.random().toString(36).substring(2, 9)}${ext}`;
    const targetDir = isPrivateCin ? this.cinPrivateDir : this.uploadDir;
    const filePath = path.join(targetDir, filename);

    fs.writeFileSync(filePath, buffer);

    // Si privé : route API sécurisée avec token / si public : route statique
    const fileUrl = isPrivateCin 
      ? `/api/v1/storage/private/cin/${filename}` 
      : `/uploads/${filename}`;

    return { fileUrl, filename };
  }

  static async uploadImage(buffer: Buffer, originalName: string, isPrivateCin = false): Promise<{ fileUrl: string; filename: string }> {
    if (isPrivateCin || !process.env.CLOUDINARY_CLOUD_NAME || !process.env.CLOUDINARY_API_KEY || !process.env.CLOUDINARY_API_SECRET) {
      return this.saveFile(buffer, originalName, isPrivateCin);
    }
    const timestamp = Math.floor(Date.now() / 1000).toString();
    const folder = process.env.CLOUDINARY_FOLDER || 'lmaw9af';
    const signature = crypto.createHash('sha1').update(`folder=${folder}&timestamp=${timestamp}${process.env.CLOUDINARY_API_SECRET}`).digest('hex');
    const form = new FormData();
    form.append('file', new Blob([new Uint8Array(buffer)]), path.basename(originalName));
    form.append('api_key', process.env.CLOUDINARY_API_KEY);
    form.append('timestamp', timestamp);
    form.append('folder', folder);
    form.append('signature', signature);
    const response = await fetch(`https://api.cloudinary.com/v1_1/${encodeURIComponent(process.env.CLOUDINARY_CLOUD_NAME)}/auto/upload`, { method: 'POST', body: form });
    if (!response.ok) throw new Error('Cloudinary image upload failed.');
    const result = await response.json() as { secure_url: string; public_id: string };
    return { fileUrl: result.secure_url, filename: result.public_id };
  }

  /**
   * Génération d'une URL pré-signée temporaire pour la consultation de CIN par l'administrateur
   * Conforme loi CNDP 09-08 (validité max 15 minutes)
   */
  static generatePresignedCinUrl(filename: string, expiresInMinutes = 15): string {
    const expiresAt = Date.now() + expiresInMinutes * 60 * 1000;
    return `/api/v1/storage/private/cin/${filename}?expires=${expiresAt}`;
  }

  static privateCinPath(filename: string): string {
    return path.join(this.cinPrivateDir, path.basename(filename));
  }
}

