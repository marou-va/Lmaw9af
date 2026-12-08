'use client';

import React, { useEffect, useRef, useState } from 'react';

export interface OsmMarker {
  lat: number;
  lon: number;
  label: string;
  color?: string;
}

interface OsmMapProps {
  centerLat?: number;
  centerLon?: number;
  zoom?: number;
  height?: string;
  markers?: OsmMarker[];
  polyline?: Array<[number, number]>;
  autoFitKey?: string | number;
  onPickLocation?: (lat: number, lon: number) => void;
}

declare global {
  interface Window {
    L?: any;
  }
}

let leafletPromise: Promise<any> | null = null;

function loadLeaflet(): Promise<any> {
  if (typeof window === 'undefined') return Promise.resolve(null);
  if (window.L) return Promise.resolve(window.L);
  if (leafletPromise) return leafletPromise;

  leafletPromise = new Promise((resolve, reject) => {
    if (!document.getElementById('leaflet-css')) {
      const link = document.createElement('link');
      link.id = 'leaflet-css';
      link.rel = 'stylesheet';
      link.href = 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.css';
      document.head.appendChild(link);
    }

    const script = document.createElement('script');
    script.src = 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.js';
    script.async = true;
    script.onload = () => resolve(window.L);
    script.onerror = (err) => reject(err);
    document.body.appendChild(script);
  });
  return leafletPromise;
}

export default function OsmMap({
  centerLat = 33.588,
  centerLon = -7.638,
  zoom = 13,
  height = '280px',
  markers = [],
  polyline = [],
  autoFitKey,
  onPickLocation,
}: OsmMapProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<any>(null);
  const layerGroupRef = useRef<any>(null);
  const hasFittedRef = useRef(false);
  const lastAutoFitKeyRef = useRef<string | number | null>(null);
  const lastCenterRef = useRef<[number, number] | null>(null);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    let active = true;
    loadLeaflet()
      .then((L) => {
        if (!active || !L || !containerRef.current || mapRef.current) return;
        const map = L.map(containerRef.current, {
          center: [centerLat, centerLon],
          zoom,
          zoomControl: true,
        });
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
          attribution: '&copy; OpenStreetMap contributors',
          maxZoom: 19,
        }).addTo(map);
        layerGroupRef.current = L.layerGroup().addTo(map);
        mapRef.current = map;
        lastCenterRef.current = [centerLat, centerLon];
        setReady(true);
      })
      .catch(() => {});

    return () => {
      active = false;
      if (mapRef.current) {
        mapRef.current.remove();
        mapRef.current = null;
        layerGroupRef.current = null;
        hasFittedRef.current = false;
        lastAutoFitKeyRef.current = null;
        lastCenterRef.current = null;
      }
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const L = window.L;
    if (!ready || !map || !L) return;

    const handleClick = (e: any) => {
      if (onPickLocation) {
        onPickLocation(e.latlng.lat, e.latlng.lng);
      }
    };
    map.off('click');
    if (onPickLocation) {
      map.on('click', handleClick);
    }
    return () => {
      map.off('click', handleClick);
    };
  }, [ready, onPickLocation]);

  useEffect(() => {
    const map = mapRef.current;
    const group = layerGroupRef.current;
    const L = window.L;
    if (!ready || !map || !group || !L) return;

    group.clearLayers();

    if (polyline.length >= 2) {
      L.polyline(polyline, {
        color: '#059669',
        weight: 4,
        opacity: 0.85,
      }).addTo(group);
    }

    const boundsPoints: Array<[number, number]> = [...polyline];
    for (const m of markers) {
      boundsPoints.push([m.lat, m.lon]);
      const color = m.color || '#059669';
      const marker = L.circleMarker([m.lat, m.lon], {
        radius: 8,
        color: '#ffffff',
        weight: 2,
        fillColor: color,
        fillOpacity: 0.95,
      }).addTo(group);
      marker.bindTooltip(m.label, { permanent: false, direction: 'top' });
      marker.bindPopup(`<strong>${m.label}</strong>`);
    }

    const fitKeyChanged = autoFitKey !== undefined &&
      autoFitKey !== lastAutoFitKeyRef.current;
    if (!hasFittedRef.current || fitKeyChanged) {
      if (boundsPoints.length > 1) {
        map.fitBounds(boundsPoints, { padding: [36, 36], maxZoom: 15 });
      } else {
        map.setView([centerLat, centerLon], map.getZoom());
      }
      hasFittedRef.current = true;
      lastAutoFitKeyRef.current = autoFitKey ?? null;
      lastCenterRef.current = [centerLat, centerLon];
    } else {
      const lastCenter = lastCenterRef.current;
      if (lastCenter && (lastCenter[0] !== centerLat || lastCenter[1] !== centerLon)) {
        map.panTo([centerLat, centerLon]);
      }
      lastCenterRef.current = [centerLat, centerLon];
    }
  }, [ready, centerLat, centerLon, markers, polyline, autoFitKey]);

  return (
    <div
      ref={containerRef}
      style={{ height, width: '100%' }}
      className="rounded-xl border border-slate-200 overflow-hidden bg-slate-100 z-10"
    />
  );
}
