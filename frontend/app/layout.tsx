import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Lmaw9af - Artisans & Services de Proximité Casablanca",
  description: "Plateforme de mise en relation directe avec des artisans vérifiés à Casablanca. Devis clair et transparent, déplacement maîtrisé.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="fr">
      <body className="bg-slate-50 text-slate-900 antialiased min-h-screen">
        {children}
      </body>
    </html>
  );
}

