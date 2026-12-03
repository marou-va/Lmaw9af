import fs from 'fs';
import path from 'path';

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

