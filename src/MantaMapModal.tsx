import { tx, useLang } from "./i18n";
import { useEffect, useRef, useState, useMemo, useCallback } from "react";
import L from "leaflet";
import { MANTA_LANDMARKS, calculateDistanceKm, formatDistanceString, type Hotel, type MantaLandmark } from "./mantaHotels";

export interface ParishSector {
  id: string;
  name: string;
  query: string;
  type: "Parroquia Urbana" | "Parroquia Rural";
  lat: number;
  lng: number;
  zoom: number;
  hotels: number;
  icon: string;
  badge: string;
  desc: string;
  highlights: string[];
}

export const MANTA_OFFICIAL_SECTORS: ParishSector[] = [
  {
    id: "manta",
    name: "Manta (Matriz)",
    query: "Manta",
    type: "Parroquia Urbana",
    lat: -0.9525,
    lng: -80.7300,
    zoom: 14,
    hotels: 66,
    icon: "🏙️",
    badge: "Urbana · Barbasquillo & Murciélago",
    desc: "Epicentro hotelero y financiero de Manta. Alberga la zona de alta gama de Barbasquillo, el Malecón Escénico, la Playa El Murciélago y la mejor oferta gastronómica marina.",
    highlights: ["Barbasquillo", "Playa El Murciélago", "Malecón Escénico", "Centro"],
  },
  {
    id: "tarqui",
    name: "Tarqui",
    query: "Tarqui",
    type: "Parroquia Urbana",
    lat: -0.9565,
    lng: -80.7080,
    zoom: 14,
    hotels: 16,
    icon: "⛵",
    badge: "Urbana · Playa & Gastronomía",
    desc: "Zona comercial y hotelera tradicional del cantón. Destaca por la Playa de Tarqui, el astillero artesanal de barcos de madera y los famosos puestos de mariscos frescos.",
    highlights: ["Playa Tarqui", "Astillero Artesanal", "Comercio Tradicional"],
  },
  {
    id: "los-esteros",
    name: "Los Esteros",
    query: "Los Esteros",
    type: "Parroquia Urbana",
    lat: -0.9570,
    lng: -80.6860,
    zoom: 14,
    hotels: 21,
    icon: "🌊",
    badge: "Urbana · Hoteles Costeros & Aeropuerto",
    desc: "Zona costera norte con amplia oferta de hostales y hoteles, cercana al Aeropuerto Eloy Alfaro y a la desembocadura de los ríos del puerto.",
    highlights: ["Playas del Norte", "Conectividad Aeroportuaria", "Malecón de Los Esteros"],
  },
  {
    id: "san-mateo",
    name: "San Mateo",
    query: "San Mateo",
    type: "Parroquia Urbana",
    lat: -0.9625,
    lng: -80.8065,
    zoom: 14,
    hotels: 2,
    icon: "🏄",
    badge: "Urbana · Olas de Surf & Puerto Pesquero",
    desc: "Pintoresca parroquia costera reconocida por su puerto pesquero artesanal, acantilados panorámicos y las olas más codiciadas por surfistas nacionales e internacionales.",
    highlights: ["Puerto Pesquero", "Olas para Surf", "Miradores y Acantilados"],
  },
  {
    id: "santa-marianita",
    name: "Santa Marianita",
    query: "Santa Marianita",
    type: "Parroquia Rural",
    lat: -0.9980,
    lng: -80.8375,
    zoom: 14,
    hotels: 7,
    icon: "🪁",
    badge: "Rural · Capital del Kitesurf",
    desc: "Playa abierta de varios kilómetros con viento privilegiado. Reconocida mundialmente como la meca del kitesurf en Ecuador, con lodges rústicos y atardeceres únicos.",
    highlights: ["Escuelas de Kitesurf", "Playa Abierta", "Atardeceres Únicos"],
  },
  {
    id: "san-lorenzo",
    name: "San Lorenzo",
    query: "San Lorenzo",
    type: "Parroquia Rural",
    lat: -1.0632,
    lng: -80.9035,
    zoom: 14,
    hotels: 3,
    icon: "🌿",
    badge: "Rural · Reserva Pacoche & Faro",
    desc: "El corazón ecológico del cantón. Alberga la Reserva Marina y el Bosque Húmedo de Pacoche (avistamiento de monos aulladores), el histórico Faro de San Lorenzo y playas vírgenes.",
    highlights: ["Bosque de Pacoche", "El Faro", "Playas Vírgenes", "Senderismo"],
  },
  {
    id: "eloy-alfaro",
    name: "Eloy Alfaro",
    query: "Eloy Alfaro",
    type: "Parroquia Urbana",
    lat: -0.9680,
    lng: -80.6860,
    zoom: 14,
    hotels: 1,
    icon: "🏭",
    badge: "Urbana · Comercial & Residencial",
    desc: "Zona comercial e industrial de Manta, con conectividad directa hacia Montecristi y la vía Interbarrial, contando con establecimientos de hospedaje ejecutivos.",
    highlights: ["Conectividad Vial", "Zona Comercial", "Sector Residencial"],
  },
];

// Centro urbano óptimo de Manta (Bahía, Malecón, Barbasquillo, Tarqui)
const MANTA_CENTER_COORDS: [number, number] = [-0.9520, -80.7250];
const ZOOM_THRESHOLD = 13;

interface MantaMapModalProps {
  isOpen: boolean;
  onClose: () => void;
  onSelectDestination: (dest: string) => void;
  hotels?: Hotel[];
  initialHotelId?: string;
  onSelectHotel?: (hotel: Hotel) => void;
}

export default function MantaMapModal({
  isOpen,
  onClose,
  onSelectDestination,
  hotels = [],
  initialHotelId,
  onSelectHotel,
}: MantaMapModalProps) {
  const lang = useLang();
  const mapContainerRef = useRef<HTMLDivElement>(null);
  const mapInstanceRef = useRef<L.Map | null>(null);
  const tileLayerRef = useRef<L.TileLayer | null>(null);
  const parishGroupRef = useRef<L.LayerGroup | null>(null);
  const hotelGroupRef = useRef<L.LayerGroup | null>(null);
  const markerByHotelIdRef = useRef<Map<string, L.Marker>>(new Map());

  // ─── Modos de Visualización de Pantalla ──────────────────────────────────────
  // 'split': Mapa 55% + Lista de Hoteles 45% (Equilibrado estilo Booking.com)
  // 'fullMap': 100% Mapa interactivo con tarjeta flotante (Estilo Airbnb / Google Maps)
  // 'grid': 100% Cuadrícula de Hoteles
  const [viewLayout, setViewLayout] = useState<"split" | "fullMap" | "grid">("split");

  // Estado de Capa: Esri Streets (ultra-fluido) vs Esri Satélite HD
  const [mapLayer, setMapLayer] = useState<"streets" | "satellite">("streets");

  // Estado de Selección y Filtros
  const [selectedHotel, setSelectedHotel] = useState<Hotel | null>(null);
  const [selectedSector, setSelectedSector] = useState<ParishSector>(MANTA_OFFICIAL_SECTORS[0]);
  const [filterType, setFilterType] = useState<"todos" | "urbanas" | "rurales">("todos");
  const [hotelFilterTag, setHotelFilterTag] = useState<string>("TODOS");
  const [hotelSearch, setHotelSearch] = useState<string>("");
  const [sidebarTab, setSidebarTab] = useState<"hoteles" | "hitos">("hoteles");
  const [selectedLandmark, setSelectedLandmark] = useState<MantaLandmark | null>(null);
  const [priceRangeFilter, setPriceRangeFilter] = useState<"all" | "eco" | "mid" | "lux">("all");

  // Zoom semántico sin provocar re-renders continuos
  const [isZoomClose, setIsZoomClose] = useState<boolean>(true);

  // Lista de hoteles con coordenadas GPS garantizadas
  const hotelsWithCoords = useMemo(() => {
    return hotels.map(h => {
      const lat = h.lat ?? -0.9520;
      const lng = h.lng ?? -80.7250;
      return { ...h, lat, lng };
    });
  }, [hotels]);

  // Hoteles filtrados para la lista / cuadrícula
  const filteredHotels = useMemo(() => {
    let list = hotelsWithCoords.filter(h => {
      // Filtro por rango de precio
      if (priceRangeFilter === "eco" && h.priceFrom > 25) return false;
      if (priceRangeFilter === "mid" && (h.priceFrom <= 25 || h.priceFrom > 50)) return false;
      if (priceRangeFilter === "lux" && h.priceFrom <= 50) return false;
      if (filterType === "urbanas") {
        const isUrbana = !h.city.toLowerCase().includes("marianita") && !h.city.toLowerCase().includes("lorenzo");
        if (!isUrbana) return false;
      } else if (filterType === "rurales") {
        const isRural = h.city.toLowerCase().includes("marianita") || h.city.toLowerCase().includes("lorenzo");
        if (!isRural) return false;
      }

      if (hotelFilterTag === "Frente al Mar") {
        const isBeach = h.tags?.some(t => t.toLowerCase().includes("mar") || t.toLowerCase().includes("playa")) ||
                        h.address.toLowerCase().includes("malecón") || h.address.toLowerCase().includes("playa");
        if (!isBeach) return false;
      } else if (hotelFilterTag === "Piscina") {
        const hasPool = h.tags?.some(t => t.toLowerCase().includes("piscina")) ||
                        h.amenities?.some(a => a.toLowerCase().includes("piscina"));
        if (!hasPool) return false;
      } else if (hotelFilterTag === "Económicos") {
        if (h.priceFrom > 35) return false;
      } else if (hotelFilterTag === "4-5 Estrellas") {
        if (h.stars < 4 && h.rating < 4.4) return false;
      }

      if (hotelSearch.trim()) {
        const q = hotelSearch.toLowerCase().trim();
        const matchName = h.name.toLowerCase().includes(q);
        const matchAddr = h.address.toLowerCase().includes(q);
        const matchCity = h.city.toLowerCase().includes(q);
        if (!matchName && !matchAddr && !matchCity) return false;
      }

      return true;
    });

    if (selectedLandmark) {
      list = [...list].sort((a, b) => {
        const distA = calculateDistanceKm(a.lat, a.lng, selectedLandmark.lat, selectedLandmark.lng);
        const distB = calculateDistanceKm(b.lat, b.lng, selectedLandmark.lat, selectedLandmark.lng);
        return distA - distB;
      });
    }

    return list;
  }, [hotelsWithCoords, filterType, hotelFilterTag, hotelSearch, priceRangeFilter, selectedLandmark]);

  // URL de teselas con CDN de alta velocidad (Esri Streets / Esri Satélite)
  function getTileUrl(layer: "streets" | "satellite"): string {
    return layer === "satellite"
      ? "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
      : "https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}";
  }

  // Alternar capa base (Callejero vs Satélite) sin recrear el mapa
  function handleSwitchLayer(layer: "streets" | "satellite") {
    if (!mapInstanceRef.current) return;
    setMapLayer(layer);

    if (tileLayerRef.current) {
      mapInstanceRef.current.removeLayer(tileLayerRef.current);
    }

    const newLayer = L.tileLayer(getTileUrl(layer), {
      maxZoom: 19,
      attribution: "© Esri, HERE, Garmin, OpenStreetMap",
    }).addTo(mapInstanceRef.current);

    tileLayerRef.current = newLayer;
  }

  // Volar a un hotel con animación suave y selección inmediata
  const flyToHotel = useCallback((hotel: Hotel) => {
    setSelectedHotel(hotel);
    if (!mapInstanceRef.current) return;

    const lat = hotel.lat ?? MANTA_CENTER_COORDS[0];
    const lng = hotel.lng ?? MANTA_CENTER_COORDS[1];

    mapInstanceRef.current.flyTo([lat, lng], 16, {
      duration: 0.8,
      easeLinearity: 0.25,
    });
  }, []);

  // Volar a una parroquia y centrarla
  // Volar a un hito estratégico de Manta (Aeropuerto, Terminal, Playa, etc.)
  const flyToLandmark = useCallback((lm: MantaLandmark) => {
    setSelectedLandmark(lm);
    setHotelFilterTag("TODOS");
    setSidebarTab("hoteles");
    if (!mapInstanceRef.current) return;
    mapInstanceRef.current.flyTo([lm.lat, lm.lng], 15, {
      duration: 0.8,
      easeLinearity: 0.25,
    });
  }, []);

  const flyToParish = useCallback((sec: ParishSector) => {
    setSelectedSector(sec);
    setHotelSearch(sec.query);
    setSidebarTab("hoteles");

    if (!mapInstanceRef.current) return;
    mapInstanceRef.current.flyTo([sec.lat, sec.lng], Math.max(sec.zoom, 14), {
      duration: 0.8,
      easeLinearity: 0.25,
    });
  }, []);

  // Inicialización única de Leaflet con Hardware Acceleration
  useEffect(() => {
    if (!isOpen || !mapContainerRef.current) return;

    // Si ya existe la instancia, solo reajustar tamaño
    if (mapInstanceRef.current) {
      setTimeout(() => mapInstanceRef.current?.invalidateSize(), 150);
      return;
    }

    const initialZoom = initialHotelId ? 16 : 13.5;
    const initialCenter = initialHotelId
      ? ([hotelsWithCoords.find(h => h.id === initialHotelId)?.lat ?? MANTA_CENTER_COORDS[0],
          hotelsWithCoords.find(h => h.id === initialHotelId)?.lng ?? MANTA_CENTER_COORDS[1]] as [number, number])
      : MANTA_CENTER_COORDS;

    // Crear mapa Leaflet ultra-optimizado con preferCanvas
    const map = L.map(mapContainerRef.current, {
      center: initialCenter,
      zoom: initialZoom,
      zoomControl: false, // Usamos controles personalizados más limpios
      attributionControl: false,
      preferCanvas: true,
      fadeAnimation: true,
      zoomAnimation: true,
      markerZoomAnimation: true,
    });
    mapInstanceRef.current = map;

    // Capa de teselas Esri (alta velocidad)
    const tileLayer = L.tileLayer(getTileUrl(mapLayer), {
      maxZoom: 19,
      attribution: "© Esri, OpenStreetMap",
    }).addTo(map);
    tileLayerRef.current = tileLayer;

    // Grupos de capas
    const parishGroup = L.layerGroup();
    parishGroupRef.current = parishGroup;

    const landmarkGroup = L.layerGroup().addTo(map);

    const hotelGroup = L.layerGroup().addTo(map);
    hotelGroupRef.current = hotelGroup;

    // Marcadores persistentes de Hitos Clave de Manta (Aeropuerto, Terminal, Playas, Mall)
    MANTA_LANDMARKS.forEach(lm => {
      const isAero = lm.category === "aeropuerto";
      const isTerm = lm.category === "terminal";
      const isBeach = lm.category === "playa";
      const borderCol = isAero ? "#818cf8" : isTerm ? "#fbbf24" : isBeach ? "#38bdf8" : "#c084fc";
      const bgCol = isAero ? "#1e1b4b" : isTerm ? "#451a03" : isBeach ? "#082f49" : "#3b0764";

      const html = `
        <div style="cursor:pointer; transform:translate(-50%, -50%); will-change:transform;">
          <div style="background:${bgCol}; color:#ffffff; border:2px solid ${borderCol}; padding:4px 10px; border-radius:9999px; box-shadow:0 6px 16px rgba(0,0,0,0.4); display:flex; align-items:center; gap:5px; font-size:11px; font-weight:800; font-family:system-ui, sans-serif; white-space:nowrap;">
            <span style="font-size:13px;">${lm.icon}</span>
            <span>${lm.shortName}</span>
          </div>
        </div>
      `;
      const icon = L.divIcon({ className: "landmark-pin", html, iconSize: [130, 28], iconAnchor: [65, 14] });
      const marker = L.marker([lm.lat, lm.lng], { icon, zIndexOffset: 800 }).addTo(landmarkGroup);
      marker.on("click", () => flyToLandmark(lm));
    });

    // 1. Marcadores de Parroquias (agrupados)
    MANTA_OFFICIAL_SECTORS.forEach(sec => {
      const isRural = sec.type.includes("Rural");
      const count = hotelsWithCoords.filter(h => (h.parish || "").toLowerCase().includes(sec.query.toLowerCase())).length || sec.hotels;
      const html = `
        <div style="cursor:pointer; transform:translate(-50%, -50%); will-change:transform;">
          <div style="background:${isRural ? '#064e3b' : '#0f172a'}; color:#ffffff; border:2px solid ${isRural ? '#34d399' : '#fbbf24'}; padding:6px 12px; border-radius:12px; box-shadow:0 10px 25px rgba(0,0,0,0.3); display:flex; flex-direction:column; align-items:center; min-width:105px; font-family:system-ui, sans-serif;">
            <div style="font-size:11px; font-weight:800; white-space:nowrap;">${sec.icon} ${sec.name}</div>
            <div style="font-size:10px; font-weight:900; background:${isRural ? '#34d399' : '#fbbf24'}; color:#0f172a; padding:1px 8px; border-radius:99px; margin-top:3px;">
              ${count} hoteles
            </div>
          </div>
        </div>
      `;
      const icon = L.divIcon({ className: "parish-cluster-pin", html, iconSize: [110, 48], iconAnchor: [55, 24] });
      const marker = L.marker([sec.lat, sec.lng], { icon }).addTo(parishGroup);
      marker.on("click", () => flyToParish(sec));
    });

    // 2. Marcadores livianos de cada Hotel (Pines de precio con aceleración GPU)
    markerByHotelIdRef.current.clear();
    hotelsWithCoords.forEach(h => {
      const html = `
        <div class="manta-hotel-marker-pin" id="marker-pin-${h.id}" style="cursor:pointer; transform:translate(-50%, -50%); will-change:transform; transition:all 0.15s ease;">
          <div style="background:#ffffff; color:#0f172a; border:2px solid ${h.priceFrom <= 25 ? '#10b981' : h.priceFrom <= 50 ? '#0284c7' : '#d97706'}; padding:2px 7px; border-radius:9999px; box-shadow:0 4px 10px rgba(0,0,0,0.28); font-size:11px; font-weight:900; font-family:'JetBrains Mono', monospace; display:flex; align-items:center; gap:2px; white-space:nowrap;">
            <span style="color:${h.priceFrom <= 25 ? '#059669' : h.priceFrom <= 50 ? '#0284c7' : '#d97706'};">$${h.priceFrom}</span>
          </div>
        </div>
      `;
      const icon = L.divIcon({ className: "hotel-pin", html, iconSize: [68, 22], iconAnchor: [34, 11] });
      const marker = L.marker([h.lat, h.lng], { icon }).addTo(hotelGroup);
      markerByHotelIdRef.current.set(h.id, marker);

      marker.on("click", () => {
        setSelectedHotel(h);
        map.flyTo([h.lat, h.lng], 16, { duration: 0.6 });
      });
    });

    // Control de capas por nivel de zoom (sin react state overhead)
    map.on("zoomend", () => {
      const z = map.getZoom();
      const close = z >= ZOOM_THRESHOLD;
      setIsZoomClose(close);

      if (close) {
        if (parishGroupRef.current && map.hasLayer(parishGroupRef.current)) {
          map.removeLayer(parishGroupRef.current);
        }
        if (hotelGroupRef.current && !map.hasLayer(hotelGroupRef.current)) {
          map.addLayer(hotelGroupRef.current);
        }
      } else {
        if (hotelGroupRef.current && map.hasLayer(hotelGroupRef.current)) {
          map.removeLayer(hotelGroupRef.current);
        }
        if (parishGroupRef.current && !map.hasLayer(parishGroupRef.current)) {
          map.addLayer(parishGroupRef.current);
        }
      }
    });

    // Si viene hotel inicial, seleccionarlo
    if (initialHotelId) {
      const target = hotelsWithCoords.find(h => h.id === initialHotelId);
      if (target) setSelectedHotel(target);
    }

    setTimeout(() => map.invalidateSize(), 200);

    return () => {
      if (mapInstanceRef.current) {
        mapInstanceRef.current.remove();
        mapInstanceRef.current = null;
      }
    };
  }, [isOpen]);

  // Efecto para redimensionar el mapa al alternar modo de vista ('split' vs 'fullMap')
  useEffect(() => {
    if (mapInstanceRef.current) {
      setTimeout(() => mapInstanceRef.current?.invalidateSize(), 150);
    }
  }, [viewLayout]);

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 bg-slate-950/80 backdrop-blur-sm flex items-center justify-center p-2 sm:p-4 animate-in fade-in duration-150">
      <div className="bg-card text-foreground rounded-3xl shadow-2xl w-full max-w-7xl h-[95vh] max-h-[880px] flex flex-col overflow-hidden border border-border">
        
        {/* ─── Encabezado del Modal ─── */}
        <div className="px-5 py-3 bg-slate-900 text-white flex items-center justify-between border-b border-slate-800 shrink-0">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-xl bg-amber-500 text-slate-950 flex items-center justify-center text-lg font-bold shadow-xs">
              🗺️
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h3 className="font-bold text-sm sm:text-base text-white">
                  {tx("Explorador y Mapa Oficial · Cantón Manta")}
                </h3>
                <span className="text-[10px] font-bold text-amber-300 bg-amber-950/80 px-2 py-0.5 rounded-full border border-amber-600">
                  {hotelsWithCoords.length} {tx("Alojamientos")}
                </span>
              </div>
              <p className="text-[11px] text-slate-400">
                {tx("Vista en vivo sin lag con ubicación de cada hotel y precios directos")}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2">
            {/* Selector de Modos de Vista */}
            <div className="hidden sm:flex items-center bg-slate-800 p-0.5 rounded-xl border border-slate-700 text-xs">
              <button
                type="button"
                onClick={() => setViewLayout("split")}
                className={`px-3 py-1.5 rounded-lg font-bold transition-all cursor-pointer flex items-center gap-1.5 ${
                  viewLayout === "split"
                    ? "bg-amber-500 text-slate-950 shadow-xs"
                    : "text-slate-300 hover:text-white"
                }`}
                title={tx("Vista dividida: Mapa y lista juntos")}
              >
                <span>🔲</span>
                <span>{tx("Dividida")}</span>
              </button>
              <button
                type="button"
                onClick={() => setViewLayout("fullMap")}
                className={`px-3 py-1.5 rounded-lg font-bold transition-all cursor-pointer flex items-center gap-1.5 ${
                  viewLayout === "fullMap"
                    ? "bg-amber-500 text-slate-950 shadow-xs"
                    : "text-slate-300 hover:text-white"
                }`}
                title={tx("Vista 100% mapa a pantalla completa")}
              >
                <span>🗺️</span>
                <span>{tx("Solo Mapa")}</span>
              </button>
              <button
                type="button"
                onClick={() => setViewLayout("grid")}
                className={`px-3 py-1.5 rounded-lg font-bold transition-all cursor-pointer flex items-center gap-1.5 ${
                  viewLayout === "grid"
                    ? "bg-amber-500 text-slate-950 shadow-xs"
                    : "text-slate-300 hover:text-white"
                }`}
                title={tx("Vista cuadrícula de tarjetas de hoteles")}
              >
                <span>📑</span>
                <span>{tx("Catálogo")}</span>
              </button>
            </div>

            <button
              type="button"
              onClick={onClose}
              className="w-8 h-8 rounded-full bg-slate-800 hover:bg-slate-700 text-slate-300 hover:text-white flex items-center justify-center cursor-pointer transition-colors text-sm"
              title={tx("Cerrar")}
            >
              ✕
            </button>
          </div>
        </div>

        {/* ─── Barra de Herramientas: Salto a Zonas, Filtros y Capas ─── */}
        <div className="px-4 py-2 bg-muted/60 border-b border-border flex items-center justify-between flex-wrap gap-2 shrink-0">
          
          {/* Accesos directos a Playas y Zonas de Manta */}
          <div className="flex items-center gap-1 overflow-x-auto py-0.5 text-xs">
            <span className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground mr-1 shrink-0">
              {tx("Ir a:")}
            </span>
            {[
              { name: "Barbasquillo", lat: -0.958, lng: -80.751, zoom: 15, icon: "🏢" },
              { name: "El Murciélago", lat: -0.947, lng: -80.732, zoom: 15, icon: "🏖️" },
              { name: "Tarqui", lat: -0.953, lng: -80.709, zoom: 15, icon: "⛵" },
              { name: "Los Esteros", lat: -0.956, lng: -80.686, zoom: 15, icon: "🌊" },
              { name: "San Mateo", lat: -0.984, lng: -80.813, zoom: 14, icon: "🏄" },
              { name: "Santa Marianita", lat: -1.028, lng: -80.842, zoom: 14, icon: "🪁" },
              { name: "San Lorenzo", lat: -1.066, lng: -80.908, zoom: 13, icon: "🌿" },
            ].map(sec => (
              <button
                key={sec.name}
                type="button"
                onClick={() => {
                  if (mapInstanceRef.current) {
                    mapInstanceRef.current.flyTo([sec.lat, sec.lng], sec.zoom, { duration: 0.7 });
                  }
                  if (viewLayout === "grid") setViewLayout("split");
                }}
                className="px-2.5 py-1 rounded-full text-xs font-semibold bg-card border border-border hover:bg-amber-500 hover:text-slate-950 hover:border-amber-500 text-foreground transition-all shrink-0 cursor-pointer flex items-center gap-1"
              >
                <span>{sec.icon}</span>
                <span>{sec.name}</span>
              </button>
            ))}
          </div>

          {/* Selector de Capa (Callejero vs Satélite) */}
          <div className="flex items-center gap-1 bg-card p-0.5 rounded-full border border-border text-xs font-bold">
            <button
              type="button"
              onClick={() => handleSwitchLayer("streets")}
              className={`px-3 py-1 rounded-full transition-all cursor-pointer flex items-center gap-1 ${
                mapLayer === "streets"
                  ? "bg-slate-900 text-white shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <span>🗺️</span>
              <span>{tx("Callejero")}</span>
            </button>
            <button
              type="button"
              onClick={() => handleSwitchLayer("satellite")}
              className={`px-3 py-1 rounded-full transition-all cursor-pointer flex items-center gap-1 ${
                mapLayer === "satellite"
                  ? "bg-amber-500 text-slate-950 shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <span>🛰️</span>
              <span>{tx("Satélite HD")}</span>
            </button>
          </div>
        </div>

        {/* ─── Área Principal del Contenido ─── */}
        <div className="flex-1 flex min-h-0 relative">
          
          {/* Contenedor del Mapa (Leaflet con aceleración GPU) */}
          <div
            className={`relative transition-all duration-200 ${
              viewLayout === "grid" ? "hidden" : viewLayout === "fullMap" ? "w-full" : "w-full lg:w-[58%]"
            }`}
          >
            <div ref={mapContainerRef} className="w-full h-full bg-slate-200" />

            {/* Controles flotantes de Zoom rápido */}
            <div className="absolute top-3 right-3 z-[400] flex flex-col gap-1">
              <button
                type="button"
                onClick={() => mapInstanceRef.current?.zoomIn()}
                className="w-9 h-9 rounded-xl bg-card/95 hover:bg-card text-foreground font-black text-base shadow-md border border-border flex items-center justify-center cursor-pointer"
                title={tx("Acercar")}
              >
                +
              </button>
              <button
                type="button"
                onClick={() => mapInstanceRef.current?.zoomOut()}
                className="w-9 h-9 rounded-xl bg-card/95 hover:bg-card text-foreground font-black text-base shadow-md border border-border flex items-center justify-center cursor-pointer"
                title={tx("Alejar")}
              >
                −
              </button>
              <button
                type="button"
                onClick={() => mapInstanceRef.current?.flyTo(MANTA_CENTER_COORDS, 13.5, { duration: 0.6 })}
                className="w-9 h-9 rounded-xl bg-card/95 hover:bg-card text-foreground text-xs font-bold shadow-md border border-border flex items-center justify-center cursor-pointer"
                title={tx("Centrar Manta")}
              >
                🎯
              </button>
            </div>

            {/* Tarjeta Flotante Interactiva de Previsualización (Estilo Airbnb / Google Maps) */}
            {selectedHotel && (
              <div className="absolute bottom-4 left-4 right-4 sm:right-auto sm:max-w-md z-[400] bg-card/95 backdrop-blur-md rounded-2xl shadow-2xl border border-amber-500/40 p-3.5 animate-in fade-in slide-in-from-bottom-2 duration-150">
                <div className="flex items-start gap-3">
                  <div className="relative w-24 h-24 rounded-xl overflow-hidden shrink-0 border border-border">
                    <img src={selectedHotel.image} alt={selectedHotel.name} className="w-full h-full object-cover" />
                    <span className="absolute top-1 left-1 px-1.5 py-0.5 rounded bg-slate-950/85 text-amber-400 font-mono text-[10px] font-bold">
                      ★ {selectedHotel.rating}
                    </span>
                  </div>

                  <div className="min-w-0 flex-1">
                    <div className="flex items-center justify-between gap-1">
                      <span className="text-[10px] font-bold text-emerald-600 dark:text-emerald-400 bg-emerald-500/15 px-2 py-0.5 rounded">
                        {selectedHotel.city}
                      </span>
                      <button
                        type="button"
                        onClick={() => setSelectedHotel(null)}
                        className="text-muted-foreground hover:text-foreground text-xs p-1"
                        title={tx("Cerrar ficha")}
                      >
                        ✕
                      </button>
                    </div>

                    <h4 className="font-bold text-foreground text-sm truncate mt-1">
                      {selectedHotel.name}
                    </h4>
                    <p className="text-[11px] text-muted-foreground truncate">
                      📍 {selectedHotel.address}
                    </p>

                    {/* Referencias reales a Hitos de Manta */}
                    <div className="grid grid-cols-2 gap-1.5 mt-2 py-1.5 border-t border-border/80 text-[10px]">
                      <div className="flex items-center gap-1 text-slate-700 dark:text-slate-300 font-medium">
                        <span>🏖️</span>
                        <span>{formatDistanceString(calculateDistanceKm(selectedHotel.lat ?? -0.9520, selectedHotel.lng ?? -80.7250, -0.9440, -80.7330))} a la playa</span>
                      </div>
                      <div className="flex items-center gap-1 text-slate-700 dark:text-slate-300 font-medium">
                        <span>✈️</span>
                        <span>{formatDistanceString(calculateDistanceKm(selectedHotel.lat ?? -0.9520, selectedHotel.lng ?? -80.7250, -0.9500, -80.6800))} al aeropuerto</span>
                      </div>
                      <div className="flex items-center gap-1 text-slate-700 dark:text-slate-300 font-medium">
                        <span>🚌</span>
                        <span>{formatDistanceString(calculateDistanceKm(selectedHotel.lat ?? -0.9520, selectedHotel.lng ?? -80.7250, -0.9645, -80.6830))} al terminal</span>
                      </div>
                      <div className="flex items-center gap-1 text-slate-700 dark:text-slate-300 font-medium">
                        <span>🛍️</span>
                        <span>{formatDistanceString(calculateDistanceKm(selectedHotel.lat ?? -0.9520, selectedHotel.lng ?? -80.7250, -0.9485, -80.7290))} al mall</span>
                      </div>
                    </div>

                    <div className="flex items-center justify-between mt-2 pt-1 border-t border-border">
                      <div className="font-mono">
                        <span className="text-base font-black text-amber-600 dark:text-amber-400">
                          US${selectedHotel.priceFrom}
                        </span>
                        <span className="text-[10px] text-muted-foreground ml-1">/{tx("noche")}</span>
                      </div>

                      <button
                        type="button"
                        onClick={() => {
                          if (onSelectHotel) {
                            onSelectHotel(selectedHotel);
                          } else {
                            onSelectDestination(selectedHotel.name);
                            onClose();
                          }
                        }}
                        className="px-3.5 py-1.5 rounded-xl bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1 shadow-sm transition-all cursor-pointer"
                      >
                        <span>{tx("Ver Hotel")}</span>
                        <span>→</span>
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            )}
          </div>

          {/* Panel Lateral de Lista de Hoteles / Catálogo */}
          <div
            className={`flex flex-col bg-card border-l border-border transition-all duration-200 ${
              viewLayout === "fullMap" ? "hidden" : viewLayout === "grid" ? "w-full" : "w-full lg:w-[42%]"
            }`}
          >
            {/* Cabecera del Panel: Pestañas y Buscador */}
            <div className="p-3 bg-muted/40 border-b border-border space-y-2 shrink-0">
              <div className="flex border-b border-border text-xs font-bold">
                <button
                  type="button"
                  onClick={() => setSidebarTab("hoteles")}
                  className={`flex-1 py-2 border-b-2 text-center transition-all cursor-pointer ${
                    sidebarTab === "hoteles"
                      ? "border-amber-500 text-foreground"
                      : "border-transparent text-muted-foreground hover:text-foreground"
                  }`}
                >
                  🏨 {tx("Alojamientos")} ({filteredHotels.length})
                </button>
                <button
                  type="button"
                  onClick={() => setSidebarTab("hitos")}
                  className={`flex-1 py-2 border-b-2 text-center transition-all cursor-pointer ${
                    sidebarTab === "hitos"
                      ? "border-amber-500 text-foreground"
                      : "border-transparent text-muted-foreground hover:text-foreground"
                  }`}
                >
                  📍 {tx("Puntos Clave de Manta")}
                </button>
              </div>

              {/* Buscador en tiempo real */}
              <div className="relative">
                <span className="absolute left-3 top-2 text-xs text-muted-foreground">🔍</span>
                <input
                  type="text"
                  placeholder={tx("Buscar por hotel, sector o playa...")}
                  value={hotelSearch}
                  onChange={e => setHotelSearch(e.target.value)}
                  className="w-full pl-8 pr-7 py-1.5 bg-background border border-border rounded-xl text-xs placeholder:text-muted-foreground focus:outline-none focus:ring-2 focus:ring-amber-500/40 text-foreground"
                />
                {hotelSearch && (
                  <button
                    type="button"
                    onClick={() => setHotelSearch("")}
                    className="absolute right-2.5 top-1.5 text-xs text-muted-foreground hover:text-foreground cursor-pointer"
                  >
                    ✕
                  </button>
                )}
              </div>

              {/* Selector de Rango de Precios estilo Google Hotels */}
              <div className="flex items-center gap-1 overflow-x-auto pb-0.5 text-[10px]">
                {[
                  { id: "all", label: "Todos los precios" },
                  { id: "eco", label: "Económicos (≤ $25)" },
                  { id: "mid", label: "Estándar ($26 - $50)" },
                  { id: "lux", label: "Premium (+$50)" },
                ].map(p => (
                  <button
                    key={p.id}
                    type="button"
                    onClick={() => setPriceRangeFilter(p.id as any)}
                    className={`px-2.5 py-1 rounded-full whitespace-nowrap transition-colors cursor-pointer font-bold ${
                      priceRangeFilter === p.id
                        ? "bg-amber-500 text-slate-950 shadow-xs"
                        : "bg-card text-muted-foreground hover:bg-muted border border-border"
                    }`}
                  >
                    {tx(p.label)}
                  </button>
                ))}
              </div>

              {/* Hitos de Referencia: Aeropuerto, Terminal, Playa, Mall */}
              <div className="flex items-center gap-1 overflow-x-auto pb-0.5 text-[10px]">
                <button
                  type="button"
                  onClick={() => { setSelectedLandmark(null); setHotelFilterTag("TODOS"); }}
                  className={`px-2.5 py-1 rounded-full whitespace-nowrap transition-colors cursor-pointer font-bold ${
                    !selectedLandmark
                      ? "bg-slate-900 text-white dark:bg-slate-700 dark:text-white"
                      : "bg-card text-muted-foreground hover:bg-muted border border-border"
                  }`}
                >
                  🌐 Toda Manta
                </button>
                {MANTA_LANDMARKS.map(lm => (
                  <button
                    key={lm.id}
                    type="button"
                    onClick={() => flyToLandmark(lm)}
                    className={`px-2.5 py-1 rounded-full whitespace-nowrap transition-colors cursor-pointer font-bold flex items-center gap-1 ${
                      selectedLandmark?.id === lm.id
                        ? "bg-sky-500 text-white shadow-xs"
                        : "bg-card text-muted-foreground hover:bg-muted border border-border"
                    }`}
                  >
                    <span>{lm.icon}</span>
                    <span>{lm.shortName}</span>
                  </button>
                ))}
              </div>
            </div>

            {/* Lista Desplazable de Hoteles */}
            {sidebarTab === "hoteles" && (
              <div className={`flex-1 overflow-y-auto p-3 space-y-2 ${viewLayout === "grid" ? "grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-3 space-y-0" : ""}`}>
                {filteredHotels.map(h => {
                  const isSelected = selectedHotel?.id === h.id;
                  return (
                    <div
                      key={h.id}
                      onClick={() => flyToHotel(h)}
                      className={`p-2.5 rounded-2xl transition-all cursor-pointer flex gap-3 border ${
                        isSelected
                          ? "bg-amber-500/15 border-amber-400 shadow-md ring-1 ring-amber-400"
                          : "bg-card border-border hover:bg-muted hover:border-border/80"
                      }`}
                    >
                      <div className="relative w-20 h-20 rounded-xl overflow-hidden shrink-0 border border-border">
                        <img src={h.image} alt={h.name} className="w-full h-full object-cover" />
                        <span className="absolute bottom-1 right-1 px-1 rounded bg-slate-950/80 text-amber-400 font-mono text-[9px] font-bold">
                          ★ {h.rating}
                        </span>
                      </div>

                      <div className="min-w-0 flex-1 flex flex-col justify-between">
                        <div>
                          <div className="flex items-center justify-between gap-1">
                            <h4 className="font-bold text-xs text-foreground truncate">
                              {h.name}
                            </h4>
                            <span className="font-mono font-black text-xs text-amber-600 dark:text-amber-400 whitespace-nowrap">
                              ${h.priceFrom}
                            </span>
                          </div>
                          <p className="text-[10px] text-muted-foreground truncate mt-0.5">
                            📍 {h.address}
                          </p>
                          {selectedLandmark ? (
                            <span className="text-[10px] font-bold text-sky-600 dark:text-sky-400 block mt-0.5 truncate">
                              {selectedLandmark.icon} a {formatDistanceString(calculateDistanceKm(h.lat, h.lng, selectedLandmark.lat, selectedLandmark.lng))} de {selectedLandmark.shortName}
                            </span>
                          ) : (
                            <span className="text-[9px] font-medium text-emerald-600 dark:text-emerald-400 block mt-0.5 truncate">
                              {h.distance || h.city}
                            </span>
                          )}
                        </div>

                        <div className="flex items-center justify-between pt-1 border-t border-border/50 text-[10px]">
                          <span className="text-muted-foreground">
                            {h.reviews} {tx("opiniones")}
                          </span>
                          <span className="text-blue-600 dark:text-blue-400 font-bold hover:underline">
                            {tx("Volar en mapa")} 📍
                          </span>
                        </div>
                      </div>
                    </div>
                  );
                })}

                {filteredHotels.length === 0 && (
                  <div className="p-8 text-center text-muted-foreground col-span-full">
                    <p className="text-2xl mb-1">🔍</p>
                    <p className="font-bold text-xs text-foreground">{tx("No hay resultados")}</p>
                    <p className="text-[11px]">{tx("Prueba buscando por otra zona o retirando los filtros")}</p>
                  </div>
                )}
              </div>
            )}

            {/* Pestaña de Puntos Clave e Hitos Estratégicos */}
            {sidebarTab === "hitos" && (
              <div className="flex-1 overflow-y-auto p-3 space-y-2.5">
                <div className="p-2.5 rounded-xl bg-amber-500/10 border border-amber-500/20 text-xs">
                  <p className="font-bold text-amber-700 dark:text-amber-300 flex items-center gap-1.5">
                    <span>🧭</span>
                    <span>{tx("Explora Manta por Hito Estratégico")}</span>
                  </p>
                  <p className="text-[11px] text-muted-foreground mt-0.5">
                    {tx("Haz clic en cualquier punto para volar en el mapa y ordenar los hoteles por cercanía inmediata.")}
                  </p>
                </div>

                {MANTA_LANDMARKS.map(lm => {
                  const isSelected = selectedLandmark?.id === lm.id;
                  const nearbyCount = hotelsWithCoords.filter(h => {
                    const dist = calculateDistanceKm(h.lat, h.lng, lm.lat, lm.lng);
                    return dist <= 3.5;
                  }).length;

                  return (
                    <button
                      key={lm.id}
                      type="button"
                      onClick={() => flyToLandmark(lm)}
                      className={`w-full p-3 rounded-2xl border text-left transition-all cursor-pointer flex items-start justify-between gap-3 ${
                        isSelected
                          ? "bg-amber-500/10 border-amber-500 shadow-md ring-2 ring-amber-500/20"
                          : "bg-card border-border hover:bg-muted/60 hover:border-amber-400/50"
                      }`}
                    >
                      <div className="flex items-start gap-3">
                        <span className="text-2xl p-2 rounded-xl bg-muted/80">{lm.icon}</span>
                        <div>
                          <div className="flex items-center gap-1.5 flex-wrap">
                            <h4 className="font-bold text-xs text-foreground">{lm.name}</h4>
                            <span className="text-[9px] font-bold px-1.5 py-0.5 rounded-full bg-slate-900/10 dark:bg-slate-100/10 text-muted-foreground">
                              {lm.badge}
                            </span>
                          </div>
                          <p className="text-[11px] text-muted-foreground mt-1 leading-snug">{lm.desc}</p>
                        </div>
                      </div>
                      <div className="flex flex-col items-end shrink-0">
                        <span className="text-xs font-mono font-bold text-amber-600 dark:text-amber-400 bg-amber-500/10 px-2 py-0.5 rounded-lg whitespace-nowrap">
                          {nearbyCount} {tx("cercanos")}
                        </span>
                        <span className="text-[10px] text-sky-600 dark:text-sky-400 font-semibold mt-1">
                          {isSelected ? "● Activo" : "Ver en mapa →"}
                        </span>
                      </div>
                    </button>
                  );
                })}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
