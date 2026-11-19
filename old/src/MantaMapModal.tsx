import { useEffect, useRef, useState, useMemo } from "react";
import L from "leaflet";
import type { Hotel } from "./mantaHotels";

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
    lat: -0.9490,
    lng: -80.7320,
    zoom: 14,
    hotels: 40,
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
    lat: -0.9530,
    lng: -80.7050,
    zoom: 14,
    hotels: 38,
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
    lat: -0.9480,
    lng: -80.6850,
    zoom: 14,
    hotels: 15,
    icon: "🌊",
    badge: "Urbana · Hoteles Costeros",
    desc: "Sector costero al norte de la bahía. Concentra hoteles frente al mar con vista panorámica a la rada portuaria y conexión inmediata al Aeropuerto Eloy Alfaro.",
    highlights: ["Hoteles Frente al Mar", "Playas del Norte", "Cerca al Aeropuerto"],
  },
  {
    id: "san-mateo",
    name: "San Mateo",
    query: "San Mateo",
    type: "Parroquia Urbana",
    lat: -0.9850,
    lng: -80.8120,
    zoom: 14,
    hotels: 8,
    icon: "🏄",
    badge: "Urbana · Puerto & Surf",
    desc: "Pintoresco puerto pesquero artesanal sobre acantilados. Famoso en toda Sudamérica por su rompiente de olas derechas perfectas para el surf y su gastronomía típica.",
    highlights: ["Puerto Pesquero", "Olas para Surf", "Acantilados y Miradores"],
  },
  {
    id: "santa-marianita",
    name: "Santa Marianita",
    query: "Santa Marianita",
    type: "Parroquia Rural",
    lat: -1.0250,
    lng: -80.8400,
    zoom: 13,
    hotels: 9,
    icon: "🪁",
    badge: "Rural · Capital del Kitesurf",
    desc: "Reconocida internacionalmente como la capital del kitesurf del Ecuador. Playa amplia de mar abierto con viento constante durante todo el año, hosterías de playa y ambiente relajado.",
    highlights: ["Escuelas de Kitesurf", "Playa Abierta", "Atardeceres Únicos"],
  },
  {
    id: "san-lorenzo",
    name: "San Lorenzo",
    query: "San Lorenzo",
    type: "Parroquia Rural",
    lat: -1.0650,
    lng: -80.9100,
    zoom: 12,
    hotels: 4,
    icon: "🌿",
    badge: "Rural · Reserva Pacoche & Faro",
    desc: "El corazón ecológico del cantón. Alberga la Reserva Marina y el Bosque Húmedo de Pacoche (avistamiento de monos aulladores), el histórico Faro de San Lorenzo y playas vírgenes como Ligüiqui.",
    highlights: ["Bosque de Pacoche", "El Faro", "Playas Vírgenes", "Senderismo"],
  },
  {
    id: "eloy-alfaro",
    name: "Eloy Alfaro",
    query: "Eloy Alfaro",
    type: "Parroquia Urbana",
    lat: -0.9750,
    lng: -80.6900,
    zoom: 14,
    hotels: 2,
    icon: "🏘️",
    badge: "Urbana · Comercial e Interior",
    desc: "Parroquia urbana residencial y comercial ubicada hacia el interior del cantón, conectada con las principales arterias viales y la terminal terrestre.",
    highlights: ["Conectividad Vial", "Zona Comercial", "Sector Residencial"],
  },
];

const ZOOM_THRESHOLD = 13; // < 13: lejos (totales de hoteles), >= 13: cerca (ubicación de cada hotel)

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
  const mapContainerRef = useRef<HTMLDivElement>(null);
  const mapInstanceRef = useRef<L.Map | null>(null);
  const tileLayerRef = useRef<L.TileLayer | null>(null);
  const parishLayerGroupRef = useRef<L.LayerGroup | null>(null);
  const hotelLayerGroupRef = useRef<L.LayerGroup | null>(null);
  const hotelMarkersDictRef = useRef<Map<string, L.Marker>>(new Map());

  // Estados interactivos
  const [selectedSector, setSelectedSector] = useState<ParishSector>(MANTA_OFFICIAL_SECTORS[0]);
  const [selectedHotel, setSelectedHotel] = useState<Hotel | null>(null);
  const [filterType, setFilterType] = useState<"todos" | "urbanas" | "rurales">("todos");
  const [mapLayer, setMapLayer] = useState<"streets" | "satellite">("streets");
  
  // Estado de zoom semántico: lejos (totales) vs cerca (ubicación de cada hotel)
  const [isZoomClose, setIsZoomClose] = useState<boolean>(false);
  const [currentZoom, setCurrentZoom] = useState<number>(11);

  const [sidebarTab, setSidebarTab] = useState<"hoteles" | "parroquias">("hoteles");
  const [hotelSearch, setHotelSearch] = useState<string>("");
  const [hotelFilterTag, setHotelFilterTag] = useState<string>("TODOS");

  // Lista de hoteles con coordenadas GPS
  const hotelsWithCoords = useMemo(() => {
    return hotels.map(h => {
      const lat = h.lat ?? -0.9520;
      const lng = h.lng ?? -80.7250;
      return { ...h, lat, lng };
    });
  }, [hotels]);

  // Filtrado de hoteles para la lista lateral
  const filteredHotels = useMemo(() => {
    return hotelsWithCoords.filter(h => {
      if (filterType === "urbanas") {
        const isUrbana = !h.city.toLowerCase().includes("marianita") && !h.city.toLowerCase().includes("san lorenzo");
        if (!isUrbana) return false;
      } else if (filterType === "rurales") {
        const isRural = h.city.toLowerCase().includes("marianita") || h.city.toLowerCase().includes("san lorenzo");
        if (!isRural) return false;
      }

      if (hotelFilterTag === "Frente al Mar" && !h.tags.some(t => t.toLowerCase().includes("mar") || t.toLowerCase().includes("playa"))) {
        return false;
      }
      if (hotelFilterTag === "Piscina" && !h.tags.some(t => t.toLowerCase().includes("piscina")) && !h.amenities.some(a => a.toLowerCase().includes("piscina"))) {
        return false;
      }
      if (hotelFilterTag === "Económicos" && h.priceFrom > 40) {
        return false;
      }
      if (hotelFilterTag === "4-5 Estrellas" && h.stars < 4) {
        return false;
      }

      if (hotelSearch.trim()) {
        const q = hotelSearch.toLowerCase().trim();
        const matchName = h.name.toLowerCase().includes(q);
        const matchAddr = h.address.toLowerCase().includes(q);
        const matchCity = h.city.toLowerCase().includes(q);
        return matchName || matchAddr || matchCity;
      }

      return true;
    });
  }, [hotelsWithCoords, filterType, hotelFilterTag, hotelSearch]);

  // Actualizar capas visibles según el nivel de Zoom
  function updateLayersByZoom(zoom: number) {
    if (!mapInstanceRef.current) return;
    const isClose = zoom >= ZOOM_THRESHOLD;
    setCurrentZoom(zoom);
    setIsZoomClose(isClose);

    if (isClose) {
      // 🔍 CERCA: Ocultar los totales por zona y mostrar la ubicación exacta de cada hotel
      if (parishLayerGroupRef.current && mapInstanceRef.current.hasLayer(parishLayerGroupRef.current)) {
        mapInstanceRef.current.removeLayer(parishLayerGroupRef.current);
      }
      if (hotelLayerGroupRef.current && !mapInstanceRef.current.hasLayer(hotelLayerGroupRef.current)) {
        mapInstanceRef.current.addLayer(hotelLayerGroupRef.current);
      }
    } else {
      // 🔭 LEJOS: Mostrar los totales agrupados por zona y ocultar pines individuales
      if (hotelLayerGroupRef.current && mapInstanceRef.current.hasLayer(hotelLayerGroupRef.current)) {
        mapInstanceRef.current.removeLayer(hotelLayerGroupRef.current);
      }
      if (parishLayerGroupRef.current && !mapInstanceRef.current.hasLayer(parishLayerGroupRef.current)) {
        mapInstanceRef.current.addLayer(parishLayerGroupRef.current);
      }
    }
  }

  // Cambiar capa satelital o callejera
  function switchLayer(layer: "streets" | "satellite") {
    setMapLayer(layer);
    if (!mapInstanceRef.current) return;

    if (tileLayerRef.current) {
      mapInstanceRef.current.removeLayer(tileLayerRef.current);
    }

    const tileUrl =
      layer === "satellite"
        ? "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
        : "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png";

    const newLayer = L.tileLayer(tileUrl, {
      maxZoom: 19,
      attribution: layer === "satellite" ? "© Esri Satellite" : "© OpenStreetMap",
    }).addTo(mapInstanceRef.current);

    tileLayerRef.current = newLayer;
  }

  // Volar a un hotel específico (acercamiento automático a zoom 16 para ver su ubicación)
  function flyToHotel(hotel: Hotel) {
    setSelectedHotel(hotel);
    setSidebarTab("hoteles");
    if (!mapInstanceRef.current) return;

    const lat = hotel.lat ?? -0.9520;
    const lng = hotel.lng ?? -80.7250;

    // Asegurar que la capa de hoteles esté lista
    if (hotelLayerGroupRef.current && !mapInstanceRef.current.hasLayer(hotelLayerGroupRef.current)) {
      mapInstanceRef.current.addLayer(hotelLayerGroupRef.current);
    }
    if (parishLayerGroupRef.current && mapInstanceRef.current.hasLayer(parishLayerGroupRef.current)) {
      mapInstanceRef.current.removeLayer(parishLayerGroupRef.current);
    }
    setIsZoomClose(true);

    mapInstanceRef.current.flyTo([lat, lng], 16, { duration: 0.85 });

    setTimeout(() => {
      const marker = hotelMarkersDictRef.current.get(hotel.id);
      if (marker) {
        marker.openPopup();
      }
    }, 700);
  }

  // Volar a una parroquia y acercar automáticamente para que se desplieguen sus hoteles individuales
  function flyToParishAndExpand(sec: ParishSector) {
    setSelectedSector(sec);
    setSidebarTab("hoteles");
    setHotelSearch(sec.name === "Manta (Matriz)" ? "Manta" : sec.name);
    if (!mapInstanceRef.current) return;

    // Zoom a nivel de sector (>= 14 para que aparezcan los hoteles individuales)
    const targetZoom = Math.max(sec.zoom, 14);
    mapInstanceRef.current.flyTo([sec.lat, sec.lng], targetZoom, { duration: 0.85 });
  }

  // Inicialización del Mapa Leaflet
  useEffect(() => {
    if (!isOpen || !mapContainerRef.current) return;

    // Destruir mapa previo si existe
    if (mapInstanceRef.current) {
      mapInstanceRef.current.remove();
      mapInstanceRef.current = null;
    }

    const startZoom = initialHotelId ? 16 : 11;
    const isInitialClose = startZoom >= ZOOM_THRESHOLD;
    setCurrentZoom(startZoom);
    setIsZoomClose(isInitialClose);

    // Inicializar mapa
    const map = L.map(mapContainerRef.current, {
      center: [-0.995, -80.78],
      zoom: startZoom,
      zoomControl: true,
      attributionControl: false,
    });
    mapInstanceRef.current = map;

    // Capa base
    const initialTileUrl =
      mapLayer === "satellite"
        ? "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
        : "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png";

    const tileLayer = L.tileLayer(initialTileUrl, {
      maxZoom: 19,
      attribution: mapLayer === "satellite" ? "© Esri" : "© OpenStreetMap",
    }).addTo(map);
    tileLayerRef.current = tileLayer;

    // Grupos de capas
    const parishGroup = L.layerGroup();
    parishLayerGroupRef.current = parishGroup;

    const hotelGroup = L.layerGroup();
    hotelLayerGroupRef.current = hotelGroup;

    // Según zoom inicial, añadir la capa correspondiente
    if (isInitialClose) {
      hotelGroup.addTo(map);
    } else {
      parishGroup.addTo(map);
    }

    hotelMarkersDictRef.current.clear();

    // ─── 1. Marcadores de TOTAL DE HOTELES (Vista Lejana: zoom < 13) ───
    MANTA_OFFICIAL_SECTORS.forEach(sec => {
      const isRural = sec.type.includes("Rural");
      const html = `
        <div class="group cursor-pointer select-none" style="transform: translate(-50%, -50%);">
          <div class="px-3.5 py-2 rounded-2xl ${
            isRural
              ? "bg-emerald-950/95 text-white border-2 border-emerald-400"
              : "bg-slate-950/95 text-white border-2 border-amber-400"
          } shadow-2xl flex flex-col items-center gap-0.5 transition-all group-hover:scale-110 font-sans backdrop-blur-sm min-w-[115px]">
            <div class="flex items-center gap-1.5">
              <span class="text-sm">${sec.icon}</span>
              <span class="font-extrabold text-xs whitespace-nowrap">${sec.name}</span>
            </div>
            <div class="flex items-center gap-1 mt-0.5">
              <span class="px-2 py-0.5 rounded-full text-[11px] font-black ${
                isRural ? "bg-emerald-400 text-emerald-950" : "bg-amber-400 text-slate-950"
              } shadow-xs">
                ${sec.hotels} hoteles
              </span>
            </div>
            <span class="text-[9px] text-amber-200/90 font-medium group-hover:underline mt-0.5 flex items-center gap-0.5">
              <span>🔍 Click para ver hoteles</span>
            </span>
          </div>
        </div>
      `;

      const customIcon = L.divIcon({
        className: "custom-parish-cluster-marker",
        html,
        iconSize: [120, 56],
        iconAnchor: [60, 28],
      });

      const marker = L.marker([sec.lat, sec.lng], { icon: customIcon }).addTo(parishGroup);

      marker.on("click", () => {
        flyToParishAndExpand(sec);
      });
    });

    // ─── 2. Marcadores INDIVIDUALES de cada Hotel (Vista Cercana: zoom >= 13) ───
    hotelsWithCoords.forEach(h => {
      const isSelected = selectedHotel?.id === h.id;
      const html = `
        <div class="hotel-pin-elem cursor-pointer select-none" style="transform: translate(-50%, -50%);">
          <div class="px-2 py-0.5 rounded-full ${
            isSelected
              ? "bg-amber-400 text-slate-950 ring-4 ring-amber-300 ring-offset-1 font-black scale-110 shadow-2xl z-50"
              : "bg-slate-900 text-white hover:bg-amber-400 hover:text-slate-950 hover:scale-115 shadow-md font-bold"
          } border border-white/80 flex items-center gap-1 transition-all text-[11px] whitespace-nowrap">
            <span class="text-[10px]">🏨</span>
            <span class="font-mono text-[10px] font-black">US$${h.priceFrom}</span>
          </div>
        </div>
      `;

      const hotelIcon = L.divIcon({
        className: "custom-leaflet-hotel-marker",
        html,
        iconSize: [78, 26],
        iconAnchor: [39, 13],
      });

      const marker = L.marker([h.lat, h.lng], { icon: hotelIcon }).addTo(hotelGroup);
      hotelMarkersDictRef.current.set(h.id, marker);

      // Popup informativo enriquecido con foto, estrellas, dirección y botón directo
      const popupHtml = `
        <div style="font-family: system-ui, -apple-system, sans-serif; width: 230px; padding: 2px;">
          <div style="position: relative; height: 115px; border-radius: 10px; overflow: hidden; margin-bottom: 8px; background: #e2e8f0;">
            <img src="${h.image}" style="width: 100%; height: 100%; object-fit: cover;" alt="${h.name}" />
            <div style="position: absolute; top: 6px; right: 6px; background: rgba(15, 23, 42, 0.88); color: #fbbf24; font-weight: 800; font-size: 10px; padding: 2px 7px; border-radius: 9999px;">
              ★ ${h.rating}
            </div>
            <div style="position: absolute; bottom: 6px; left: 6px; background: #f59e0b; color: #0f172a; font-weight: 900; font-size: 11px; padding: 2px 8px; border-radius: 6px;">
              US$${h.priceFrom} <span style="font-size: 9px; font-weight: 600;">/ noche</span>
            </div>
          </div>
          <div style="font-weight: 800; font-size: 13px; color: #0f172a; line-height: 1.25; margin-bottom: 3px;">
            ${h.name}
          </div>
          <div style="font-size: 10px; color: #059669; font-weight: 700; margin-bottom: 4px;">
            ${h.city} · ${h.category || `${h.stars} Estrellas`}
          </div>
          <div style="font-size: 11px; color: #64748b; margin-bottom: 8px; line-height: 1.35;">
            📍 ${h.address}
          </div>
          <button id="btn-popup-select-${h.id}" style="width: 100%; background: #0f172a; color: #ffffff; border: none; padding: 8px 12px; border-radius: 8px; font-weight: 800; font-size: 11px; cursor: pointer; display: flex; align-items: center; justify-content: center; gap: 4px; box-shadow: 0 2px 6px rgba(0,0,0,0.15);">
            <span>Ver Hotel y Reservar</span>
            <span>→</span>
          </button>
        </div>
      `;

      marker.bindPopup(popupHtml, { maxWidth: 260, className: "hotel-rich-popup" });

      marker.on("click", () => {
        setSelectedHotel(h);
        setSidebarTab("hoteles");
        map.flyTo([h.lat, h.lng], 16, { duration: 0.8 });
      });
    });

    // Delegación de clic dentro de popups
    map.on("popupopen", e => {
      const popupEl = e.popup.getElement();
      if (!popupEl) return;
      const btn = popupEl.querySelector('button[id^="btn-popup-select-"]');
      if (btn) {
        btn.addEventListener("click", () => {
          const hotelId = btn.id.replace("btn-popup-select-", "");
          const found = hotelsWithCoords.find(h => h.id === hotelId);
          if (found) {
            if (onSelectHotel) {
              onSelectHotel(found);
            } else {
              onSelectDestination(found.city || found.name);
              onClose();
            }
          }
        });
      }
    });

    // ─── 3. Detector de Zoom Semántico en Tiempo Real ───
    map.on("zoomend", () => {
      updateLayersByZoom(map.getZoom());
    });

    // Si viene un hotel inicial para enfocar (zoom 16 directo)
    if (initialHotelId) {
      const targetHotel = hotelsWithCoords.find(h => h.id === initialHotelId);
      if (targetHotel) {
        setSelectedHotel(targetHotel);
        setSidebarTab("hoteles");
        setTimeout(() => {
          map.flyTo([targetHotel.lat, targetHotel.lng], 16, { duration: 0.9 });
          const marker = hotelMarkersDictRef.current.get(targetHotel.id);
          if (marker) marker.openPopup();
        }, 350);
      }
    }

    setTimeout(() => {
      map.invalidateSize();
    }, 200);

    return () => {
      if (mapInstanceRef.current) {
        mapInstanceRef.current.remove();
        mapInstanceRef.current = null;
      }
    };
  }, [isOpen]);

  if (!isOpen) return null;

  function handleFilterClick(type: "todos" | "urbanas" | "rurales") {
    setFilterType(type);
    if (!mapInstanceRef.current) return;

    if (type === "urbanas") {
      mapInstanceRef.current.flyTo([-0.955, -80.71], 13, { duration: 0.8 });
    } else if (type === "rurales") {
      mapInstanceRef.current.flyTo([-1.045, -80.87], 12, { duration: 0.8 });
    } else {
      mapInstanceRef.current.flyTo([-0.995, -80.78], 11, { duration: 0.8 });
    }
  }

  function handleConfirmParishSelection() {
    onSelectDestination(selectedSector.query);
    onClose();
  }

  const displayedSectors = MANTA_OFFICIAL_SECTORS.filter(s => {
    if (filterType === "urbanas") return s.type.includes("Urbana");
    if (filterType === "rurales") return s.type.includes("Rural");
    return true;
  });

  return (
    <div className="fixed inset-0 z-50 bg-slate-950/75 backdrop-blur-sm flex items-center justify-center p-2 sm:p-4 animate-in fade-in duration-200">
      <div className="bg-white rounded-3xl shadow-2xl w-full max-w-6xl h-[94vh] max-h-[850px] flex flex-col overflow-hidden border border-slate-200">
        
        {/* ─── Encabezado del Modal ─── */}
        <div className="px-5 py-3.5 bg-slate-900 text-white flex items-center justify-between border-b border-slate-800 shrink-0">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-amber-500 text-slate-950 flex items-center justify-center text-xl font-bold shadow-xs">
              🗺️
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h3 className="font-bold text-sm sm:text-base text-white">
                  Plano Geográfico y Sectorización · Cantón Manta
                </h3>
                <span className="text-[10px] font-bold text-amber-300 bg-amber-950/80 px-2 py-0.5 rounded-full border border-amber-600">
                  7 Parroquias · 116 Alojamientos
                </span>
              </div>
              <p className="text-[11px] text-slate-400 mt-0.5">
                {isZoomClose
                  ? "🔍 Vista Cercana activa: Mostrando ubicación individual de cada hotel"
                  : "🔭 Vista Lejana activa: Mostrando total de hoteles agrupados por zona"}
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            className="w-8 h-8 rounded-full bg-slate-800 hover:bg-slate-700 text-slate-300 hover:text-white flex items-center justify-center cursor-pointer transition-colors text-sm"
            title="Cerrar plano"
          >
            ✕
          </button>
        </div>

        {/* ─── Barra de Control: Zoom Dinámico, Filtros de Zona y Capas ─── */}
        <div className="px-5 py-2.5 bg-slate-100 border-b border-slate-200 flex items-center justify-between flex-wrap gap-2 shrink-0">
          
          {/* Alternador Rápido de Nivel de Vista (Lejos / Cerca) */}
          <div className="flex items-center gap-1.5 flex-wrap">
            <div className="flex items-center gap-1 bg-white p-0.5 rounded-full border border-slate-200 shadow-2xs mr-2">
              <button
                type="button"
                onClick={() => {
                  if (mapInstanceRef.current) {
                    mapInstanceRef.current.flyTo([-0.995, -80.78], 11, { duration: 0.8 });
                  }
                }}
                className={`px-3 py-1 rounded-full text-xs font-bold transition-all cursor-pointer flex items-center gap-1.5 ${
                  !isZoomClose
                    ? "bg-slate-900 text-white shadow-xs"
                    : "text-slate-600 hover:text-slate-900"
                }`}
                title="Alejar mapa para ver el total de hoteles por zona cantonal"
              >
                <span>🔭</span>
                <span>Lejos: Total de Hoteles</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  if (mapInstanceRef.current) {
                    mapInstanceRef.current.flyTo([-0.952, -80.73], 14, { duration: 0.8 });
                  }
                }}
                className={`px-3 py-1 rounded-full text-xs font-bold transition-all cursor-pointer flex items-center gap-1.5 ${
                  isZoomClose
                    ? "bg-amber-500 text-slate-950 shadow-xs"
                    : "text-slate-600 hover:text-slate-900"
                }`}
                title="Acercar mapa para ver la ubicación de cada hotel con su precio"
              >
                <span>🔍</span>
                <span>Cerca: Cada Hotel ({hotelsWithCoords.length})</span>
              </button>
            </div>

            {/* Filtros de Parroquia */}
            <div className="flex items-center gap-1 text-xs font-semibold">
              <span className="text-slate-500 text-[11px] mr-1 hidden sm:inline">Filtrar:</span>
              <button
                type="button"
                onClick={() => handleFilterClick("todos")}
                className={`px-2.5 py-1 rounded-full text-xs transition-all cursor-pointer ${
                  filterType === "todos"
                    ? "bg-slate-900 text-white shadow-xs font-bold"
                    : "bg-white text-slate-600 hover:bg-slate-200 border border-slate-200"
                }`}
              >
                Todas (7)
              </button>
              <button
                type="button"
                onClick={() => handleFilterClick("urbanas")}
                className={`px-2.5 py-1 rounded-full text-xs transition-all cursor-pointer flex items-center gap-1 ${
                  filterType === "urbanas"
                    ? "bg-blue-600 text-white shadow-xs font-bold"
                    : "bg-white text-slate-600 hover:bg-slate-200 border border-slate-200"
                }`}
              >
                <span>🏙️</span> 5 Urbanas
              </button>
              <button
                type="button"
                onClick={() => handleFilterClick("rurales")}
                className={`px-2.5 py-1 rounded-full text-xs transition-all cursor-pointer flex items-center gap-1 ${
                  filterType === "rurales"
                    ? "bg-emerald-600 text-white shadow-xs font-bold"
                    : "bg-white text-slate-600 hover:bg-slate-200 border border-slate-200"
                }`}
              >
                <span>🌿</span> 2 Rurales
              </button>
            </div>
          </div>

          {/* Selector de Capa: Callejero vs Satélite Real */}
          <div className="flex items-center gap-1 bg-white p-0.5 rounded-full border border-slate-200 text-[11px] font-bold shadow-2xs">
            <button
              type="button"
              onClick={() => switchLayer("streets")}
              className={`px-3 py-1 rounded-full transition-all cursor-pointer flex items-center gap-1 ${
                mapLayer === "streets"
                  ? "bg-slate-900 text-white shadow-xs"
                  : "text-slate-600 hover:text-slate-900"
              }`}
            >
              <span>🗺️</span>
              <span>Callejero</span>
            </button>
            <button
              type="button"
              onClick={() => switchLayer("satellite")}
              className={`px-3 py-1 rounded-full transition-all cursor-pointer flex items-center gap-1 ${
                mapLayer === "satellite"
                  ? "bg-amber-500 text-slate-950 shadow-xs"
                  : "text-slate-600 hover:text-slate-900"
              }`}
            >
              <span>🛰️</span>
              <span>Satélite Real</span>
            </button>
          </div>
        </div>

        {/* ─── Cuerpo Principal: Mapa + Panel Lateral ─── */}
        <div className="flex-1 flex flex-col lg:flex-row min-h-0 relative">
          
          {/* Contenedor del Mapa Leaflet */}
          <div className="flex-1 min-h-[320px] relative bg-slate-100">
            <div ref={mapContainerRef} className="w-full h-full" style={{ minHeight: "350px" }} />

            {/* Barra de Sobrevuelo Rápido a Zonas Turísticas */}
            <div className="absolute top-3 left-12 z-[400] bg-white/95 backdrop-blur-md p-1.5 rounded-xl shadow-lg border border-slate-200 flex items-center gap-1 overflow-x-auto max-w-[88%] pointer-events-auto">
              <span className="text-[10px] font-bold text-slate-500 px-1.5 uppercase whitespace-nowrap">Acercar a:</span>
              {[
                { name: "Barbasquillo", lat: -0.958, lng: -80.751, zoom: 15, icon: "🏢" },
                { name: "El Murciélago", lat: -0.947, lng: -80.732, zoom: 15, icon: "🏖️" },
                { name: "Tarqui", lat: -0.953, lng: -80.709, zoom: 15, icon: "⛵" },
                { name: "Los Esteros", lat: -0.945, lng: -80.687, zoom: 15, icon: "🌊" },
                { name: "San Mateo", lat: -0.984, lng: -80.813, zoom: 14, icon: "🏄" },
                { name: "Santa Marianita", lat: -1.028, lng: -80.842, zoom: 14, icon: "🪁" },
                { name: "San Lorenzo", lat: -1.066, lng: -80.908, zoom: 13, icon: "🌿" },
              ].map(sec => (
                <button
                  key={sec.name}
                  type="button"
                  onClick={() => {
                    if (mapInstanceRef.current) {
                      mapInstanceRef.current.flyTo([sec.lat, sec.lng], sec.zoom, { duration: 0.8 });
                    }
                  }}
                  className="px-2 py-0.5 rounded-lg text-[10px] font-bold bg-slate-100 hover:bg-amber-400 hover:text-slate-950 text-slate-700 transition-colors whitespace-nowrap flex items-center gap-1 cursor-pointer"
                >
                  <span>{sec.icon}</span>
                  <span>{sec.name}</span>
                </button>
              ))}
            </div>

            {/* Indicador Flotante de Zoom Dinámico */}
            <div className="absolute bottom-3 left-3 z-[400] bg-white/95 backdrop-blur-md px-3 py-2 rounded-xl shadow-lg border border-slate-200 text-[10px] text-slate-700 space-y-1 select-none pointer-events-auto max-w-xs">
              <div className="flex items-center gap-1.5 font-bold text-slate-900 text-[11px]">
                <span>{isZoomClose ? "🔍 Vista Cercana (Detallada)" : "🔭 Vista Lejana (Cantonal)"}</span>
                <span className="text-[9px] font-mono text-slate-400 bg-slate-100 px-1.5 rounded">Z:{currentZoom}</span>
              </div>
              <p className="text-[10px] text-slate-600 leading-tight">
                {isZoomClose
                  ? "Mostrando ubicación exacta de cada hotel con su precio por noche. Aleja (-) para ver totales agrupados."
                  : "Mostrando total de hoteles por zona. Acerca con la rueda o (+) para desplegar cada hotel."}
              </p>
            </div>
          </div>

          {/* ─── Panel Lateral: Navegación de Hoteles y Parroquias ─── */}
          <div className="w-full lg:w-[410px] bg-white border-t lg:border-t-0 lg:border-l border-slate-200 flex flex-col shrink-0 overflow-hidden">
            
            {/* Pestañas del Panel Lateral */}
            <div className="flex border-b border-slate-200 bg-slate-50 shrink-0">
              <button
                type="button"
                onClick={() => setSidebarTab("hoteles")}
                className={`flex-1 py-2.5 text-xs font-bold flex items-center justify-center gap-1.5 border-b-2 transition-all cursor-pointer ${
                  sidebarTab === "hoteles"
                    ? "border-amber-500 bg-white text-slate-900"
                    : "border-transparent text-slate-500 hover:text-slate-800"
                }`}
              >
                <span>🏨</span>
                <span>Hoteles en Manta ({filteredHotels.length})</span>
              </button>
              <button
                type="button"
                onClick={() => setSidebarTab("parroquias")}
                className={`flex-1 py-2.5 text-xs font-bold flex items-center justify-center gap-1.5 border-b-2 transition-all cursor-pointer ${
                  sidebarTab === "parroquias"
                    ? "border-amber-500 bg-white text-slate-900"
                    : "border-transparent text-slate-500 hover:text-slate-800"
                }`}
              >
                <span>🏛️</span>
                <span>Zonas / Parroquias ({displayedSectors.length})</span>
              </button>
            </div>

            {/* Contenido Pestaña 1: Hoteles */}
            {sidebarTab === "hoteles" && (
              <div className="flex-1 flex flex-col min-h-0">
                
                {/* Buscador y Filtros Rápidos */}
                <div className="p-3 bg-slate-50 border-b border-slate-200 space-y-2 shrink-0">
                  <div className="relative">
                    <span className="absolute left-3 top-2.5 text-xs text-slate-400">🔍</span>
                    <input
                      type="text"
                      placeholder="Buscar por hotel, calle o zona..."
                      value={hotelSearch}
                      onChange={e => setHotelSearch(e.target.value)}
                      className="w-full pl-8 pr-3 py-1.5 bg-white border border-slate-200 rounded-xl text-xs placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-amber-400"
                    />
                    {hotelSearch && (
                      <button
                        type="button"
                        onClick={() => setHotelSearch("")}
                        className="absolute right-2.5 top-2 text-xs text-slate-400 hover:text-slate-700"
                      >
                        ✕
                      </button>
                    )}
                  </div>

                  <div className="flex items-center gap-1 overflow-x-auto pb-0.5 text-[10px]">
                    {["TODOS", "Frente al Mar", "Piscina", "Económicos", "4-5 Estrellas"].map(tag => (
                      <button
                        key={tag}
                        type="button"
                        onClick={() => setHotelFilterTag(tag)}
                        className={`px-2.5 py-1 rounded-full whitespace-nowrap transition-colors cursor-pointer font-semibold ${
                          hotelFilterTag === tag
                            ? "bg-slate-900 text-white"
                            : "bg-white text-slate-600 hover:bg-slate-200 border border-slate-200"
                        }`}
                      >
                        {tag}
                      </button>
                    ))}
                  </div>
                </div>

                {/* Tarjeta del Hotel Seleccionado */}
                {selectedHotel && (
                  <div className="p-3.5 bg-gradient-to-b from-amber-50 to-white border-b border-amber-200 shrink-0">
                    <div className="flex items-start gap-3">
                      <img
                        src={selectedHotel.image}
                        alt={selectedHotel.name}
                        className="w-20 h-20 rounded-xl object-cover shadow-sm border border-amber-200 shrink-0"
                      />
                      <div className="min-w-0 flex-1">
                        <div className="flex items-center justify-between gap-1">
                          <span className="text-[10px] font-bold text-emerald-800 bg-emerald-100 px-2 py-0.5 rounded">
                            {selectedHotel.city}
                          </span>
                          <span className="text-xs font-black text-amber-700 font-mono">
                            US${selectedHotel.priceFrom} <span className="text-[9px] text-slate-400 font-normal">/noche</span>
                          </span>
                        </div>
                        <h4 className="font-bold text-slate-900 text-sm truncate mt-1">
                          {selectedHotel.name}
                        </h4>
                        <p className="text-[11px] text-slate-500 truncate mt-0.5">
                          📍 {selectedHotel.address}
                        </p>
                        <div className="flex items-center gap-2 mt-1">
                          <span className="text-[10px] font-bold bg-slate-900 text-amber-400 px-1.5 py-0.2 rounded">
                            ★ {selectedHotel.rating}
                          </span>
                          <span className="text-[10px] text-slate-500">
                            {selectedHotel.reviews} opiniones
                          </span>
                        </div>
                      </div>
                    </div>

                    <div className="mt-3 flex items-center gap-2">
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
                        className="flex-1 py-2 px-3 rounded-xl bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center justify-center gap-1.5 transition-all shadow-xs cursor-pointer"
                      >
                        <span>Ver Hotel y Reservar</span>
                        <span>→</span>
                      </button>
                      <button
                        type="button"
                        onClick={() => flyToHotel(selectedHotel)}
                        className="py-2 px-3 rounded-xl bg-slate-900 hover:bg-slate-800 text-white font-semibold text-xs flex items-center gap-1 transition-all cursor-pointer"
                        title="Reenfocar en el plano"
                      >
                        <span>🎯 Centrar</span>
                      </button>
                    </div>
                  </div>
                )}

                {/* Lista Desplazable de Hoteles */}
                <div className="flex-1 overflow-y-auto p-2 space-y-1.5 divide-y divide-slate-100 text-xs">
                  <div className="flex items-center justify-between px-1 py-1 text-[11px] text-slate-400 font-bold">
                    <span>LISTA DE HOTELES EN EL PLANO</span>
                    <span>{filteredHotels.length} encontrados</span>
                  </div>

                  {filteredHotels.map(h => {
                    const isSelected = selectedHotel?.id === h.id;
                    return (
                      <div
                        key={h.id}
                        onClick={() => flyToHotel(h)}
                        className={`p-2 rounded-xl transition-all cursor-pointer flex items-center gap-2.5 border pt-2 ${
                          isSelected
                            ? "bg-amber-50 border-amber-300 shadow-xs"
                            : "bg-white border-transparent hover:bg-slate-50 hover:border-slate-200"
                        }`}
                      >
                        <img
                          src={h.image}
                          alt={h.name}
                          className="w-14 h-14 rounded-lg object-cover shrink-0 border border-slate-200"
                        />
                        <div className="min-w-0 flex-1">
                          <div className="flex items-center justify-between gap-1">
                            <p className="font-bold text-xs text-slate-800 truncate">
                              {h.name}
                            </p>
                            <span className="font-mono font-bold text-xs text-amber-700 whitespace-nowrap">
                              ${h.priceFrom}
                            </span>
                          </div>
                          <p className="text-[10px] text-slate-500 truncate mt-0.5">
                            📍 {h.address}
                          </p>
                          <div className="flex items-center gap-2 mt-1">
                            <span className="text-[9px] font-bold text-amber-800 bg-amber-100 px-1 rounded">
                              ★ {h.rating}
                            </span>
                            <span className="text-[9px] text-slate-400 truncate">
                              {h.city}
                            </span>
                            <span className="text-[9px] text-blue-600 font-bold ml-auto hover:underline">
                              Volar al hotel 📍
                            </span>
                          </div>
                        </div>
                      </div>
                    );
                  })}

                  {filteredHotels.length === 0 && (
                    <div className="p-8 text-center text-slate-400">
                      <p className="text-2xl mb-1">🔍</p>
                      <p className="font-semibold text-xs text-slate-600">No se encontraron hoteles con este filtro</p>
                      <p className="text-[11px] text-slate-400 mt-0.5">Prueba buscando por otro término o zona</p>
                    </div>
                  )}
                </div>
              </div>
            )}

            {/* Contenido Pestaña 2: Zonas / Parroquias */}
            {sidebarTab === "parroquias" && (
              <div className="flex-1 flex flex-col min-h-0">
                <div className="p-4 bg-gradient-to-b from-amber-50/70 to-white border-b border-slate-200 shrink-0">
                  <div className="flex items-start justify-between gap-2 mb-2">
                    <div className="flex items-center gap-2.5">
                      <div className="w-11 h-11 rounded-2xl bg-amber-100 text-amber-950 flex items-center justify-center text-2xl shadow-xs border border-amber-200 shrink-0">
                        {selectedSector.icon}
                      </div>
                      <div>
                        <h4 className="font-bold text-slate-900 text-base leading-tight">
                          {selectedSector.name}
                        </h4>
                        <span
                          className={`text-[9px] font-bold px-2 py-0.5 rounded-full inline-block mt-0.5 ${
                            selectedSector.type.includes("Rural")
                              ? "bg-emerald-100 text-emerald-900 border border-emerald-300"
                              : "bg-blue-100 text-blue-900 border border-blue-300"
                          }`}
                        >
                          {selectedSector.badge}
                        </span>
                      </div>
                    </div>

                    <div className="text-right">
                      <span className="text-xs font-mono font-black text-amber-800 bg-amber-100/80 px-2.5 py-1 rounded-lg border border-amber-300 inline-block">
                        {selectedSector.hotels} hoteles
                      </span>
                    </div>
                  </div>

                  <p className="text-xs text-slate-600 leading-relaxed line-clamp-3 mb-3">
                    {selectedSector.desc}
                  </p>

                  <div className="flex flex-wrap gap-1 mb-3">
                    {selectedSector.highlights.map(h => (
                      <span
                        key={h}
                        className="text-[10px] font-semibold text-slate-600 bg-slate-100 px-2 py-0.5 rounded-md border border-slate-200"
                      >
                        ✓ {h}
                      </span>
                    ))}
                  </div>

                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={handleConfirmParishSelection}
                      className="flex-1 py-2.5 px-3 rounded-xl bg-slate-900 hover:bg-slate-800 text-white font-bold text-xs flex items-center justify-center gap-2 transition-all cursor-pointer shadow-md"
                    >
                      <span>Buscar en {selectedSector.name}</span>
                      <span>→</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => flyToParishAndExpand(selectedSector)}
                      className="py-2.5 px-3 rounded-xl bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1 transition-all cursor-pointer shadow-md"
                      title="Acercar mapa y desplegar la ubicación de cada hotel en esta zona"
                    >
                      <span>🔍 Desplegar Hoteles</span>
                    </button>
                  </div>
                </div>

                {/* Lista Desplazable de las Parroquias */}
                <div className="flex-1 overflow-y-auto p-3 space-y-1.5 divide-y divide-slate-100 text-xs">
                  <p className="text-[10px] uppercase font-bold text-slate-400 tracking-wider mb-2">
                    Zonas y Parroquias Cantonales
                  </p>
                  {displayedSectors.map(sec => {
                    const isSelected = selectedSector.id === sec.id;
                    return (
                      <button
                        key={sec.id}
                        type="button"
                        onClick={() => flyToParishAndExpand(sec)}
                        className={`w-full p-2.5 rounded-xl text-left transition-all cursor-pointer flex items-center justify-between border ${
                          isSelected
                            ? "bg-amber-50 border-amber-300 shadow-xs"
                            : "bg-white border-transparent hover:bg-slate-50 hover:border-slate-200"
                        }`}
                      >
                        <div className="flex items-center gap-2.5 min-w-0">
                          <span className="text-lg shrink-0">{sec.icon}</span>
                          <div className="min-w-0">
                            <p className={`font-bold text-xs truncate ${isSelected ? "text-amber-950" : "text-slate-800"}`}>
                              {sec.name}
                            </p>
                            <p className="text-[10px] text-slate-400 truncate">
                              {sec.highlights.join(" · ")}
                            </p>
                          </div>
                        </div>
                        <div className="text-right shrink-0">
                          <span className="text-[10px] font-mono font-bold text-slate-500 bg-slate-100 px-2 py-0.5 rounded-md inline-block">
                            {sec.hotels} hot.
                          </span>
                          <span className="block text-[9px] text-amber-700 font-bold mt-0.5">
                            Ver en plano 🔍
                          </span>
                        </div>
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
