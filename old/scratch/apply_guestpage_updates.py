import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. SearchBar definition
t1_old = """function SearchBar({
  params,
  onChange,
  onSearch,
  variant = "hero",
}: {
  params: SearchParams;
  onChange: (p: SearchParams) => void;
  onSearch: () => void;
  variant?: "hero" | "sticky";
}) {"""

t1_new = """function SearchBar({
  params,
  onChange,
  onSearch,
  variant = "hero",
  onSelectHotel,
  onOpenMapModal,
}: {
  params: SearchParams;
  onChange: (p: SearchParams) => void;
  onSearch: () => void;
  variant?: "hero" | "sticky";
  onSelectHotel?: (h: Hotel) => void;
  onOpenMapModal?: () => void;
}) {"""

assert t1_old in text, "T1 old not found"
text = text.replace(t1_old, t1_new, 1)

# 1b. SearchBar open map button clicks
t1b_old = """                onClick={() => {
                  setIsPopOpen(false);
                  setIsMapModalOpen(true);
                }}
                className="px-3 py-1.5 rounded-lg bg-amber-400 hover:bg-amber-300 text-slate-950 font-bold text-xs transition-all cursor-pointer shrink-0 shadow-xs flex items-center gap-1 hover:scale-105"
              >
                <span>Abrir Mapa</span>"""

t1b_new = """                onClick={() => {
                  setIsPopOpen(false);
                  if (onOpenMapModal) onOpenMapModal();
                  else setIsMapModalOpen(true);
                }}
                className="px-3 py-1.5 rounded-lg bg-amber-400 hover:bg-amber-300 text-slate-950 font-bold text-xs transition-all cursor-pointer shrink-0 shadow-xs flex items-center gap-1 hover:scale-105"
              >
                <span>Abrir Mapa</span>"""

assert t1b_old in text, "T1b old not found"
text = text.replace(t1b_old, t1b_new, 1)

# 1c. SearchBar chips Ver Mapa Interactivo
t1c_old = """              <button
                type="button"
                onClick={() => {
                  setIsPopOpen(false);
                  setIsMapModalOpen(true);
                }}
                className="py-1 px-3 rounded-full whitespace-nowrap transition-all cursor-pointer font-bold flex items-center gap-1.5 text-[11px] bg-amber-500 text-slate-950 shadow-xs hover:bg-amber-400"
              >
                <span>🗺️</span>
                <span>Ver Mapa Interactivo</span>
              </button>"""

t1c_new = """              <button
                type="button"
                onClick={() => {
                  setIsPopOpen(false);
                  if (onOpenMapModal) onOpenMapModal();
                  else setIsMapModalOpen(true);
                }}
                className="py-1 px-3 rounded-full whitespace-nowrap transition-all cursor-pointer font-bold flex items-center gap-1.5 text-[11px] bg-amber-500 text-slate-950 shadow-xs hover:bg-amber-400"
              >
                <span>🗺️</span>
                <span>Ver Mapa Interactivo</span>
              </button>"""

assert t1c_old in text, "T1c old not found"
text = text.replace(t1c_old, t1c_new, 1)

# 1d. SearchBar MantaMapModal tag
t1d_old = """      <MantaMapModal
        isOpen={isMapModalOpen}
        onClose={() => setIsMapModalOpen(false)}
        onSelectDestination={handleSelectDestination}
        hotels={HOTELS}
      />"""

t1d_new = """      <MantaMapModal
        isOpen={isMapModalOpen}
        onClose={() => setIsMapModalOpen(false)}
        onSelectDestination={handleSelectDestination}
        hotels={HOTELS}
        onSelectHotel={onSelectHotel}
      />"""

assert t1d_old in text, "T1d old not found"
text = text.replace(t1d_old, t1d_new, 1)

# 2. HotelCard definition
t2_old = "function HotelCard({ hotel, nights, onSelect }: { hotel: Hotel; nights: number; onSelect: () => void }) {"
t2_new = "function HotelCard({ hotel, nights, onSelect, onOpenMap }: { hotel: Hotel; nights: number; onSelect: () => void; onOpenMap?: (hotelId: string) => void }) {"

assert t2_old in text, "T2 old not found"
text = text.replace(t2_old, t2_new, 1)

# 3. HotelCard distance with Ver en plano button
t3_old = "<p className=\"text-xs mt-1 font-medium\" style={{ color: \"#059669\" }}>📍 {hotel.distance}</p>"
t3_new = """<div className="flex items-center gap-2 mt-1 flex-wrap">
              <p className="text-xs font-medium" style={{ color: "#059669" }}>📍 {hotel.distance}</p>
              {onOpenMap && (
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    onOpenMap(hotel.id);
                  }}
                  className="text-[11px] font-bold text-amber-700 bg-amber-50 hover:bg-amber-100 px-2 py-0.5 rounded-md border border-amber-200 transition-colors cursor-pointer flex items-center gap-1 hover:scale-105"
                  title="Ver ubicación exacta en el plano de Manta"
                >
                  <span>🗺️ Ver en plano</span>
                </button>
              )}
            </div>"""

assert t3_old in text, "T3 old not found"
text = text.replace(t3_old, t3_new, 1)

# 4. HotelDetail definition
t4_old = "function HotelDetail({ hotel, params, onBack, onBook }: { hotel: Hotel; params: SearchParams; onBack: () => void; onBook: (r: RoomOffer) => void }) {"
t4_new = "function HotelDetail({ hotel, params, onBack, onBook, onOpenMap }: { hotel: Hotel; params: SearchParams; onBack: () => void; onBook: (r: RoomOffer) => void; onOpenMap?: (hotelId: string) => void }) {"

assert t4_old in text, "T4 old not found"
text = text.replace(t4_old, t4_new, 1)

# 5. HotelDetail address with button
t5_old = "<p className=\"text-sm text-slate-400 mt-0.5\">📍 {hotel.address} · {hotel.distance}</p>"
t5_new = """<div className="flex items-center gap-2 flex-wrap mt-0.5">
                <p className="text-sm text-slate-400">📍 {hotel.address} · {hotel.distance}</p>
                {onOpenMap && (
                  <button
                    type="button"
                    onClick={() => onOpenMap(hotel.id)}
                    className="text-xs font-bold text-slate-900 bg-amber-400 hover:bg-amber-300 px-2.5 py-1 rounded-lg border border-amber-500 shadow-xs transition-all cursor-pointer flex items-center gap-1 hover:scale-105"
                    title="Ver la ubicación exacta de este hotel en el plano satelital y callejero de Manta"
                  >
                    <span>🗺️ Ubicación en el plano de Manta</span>
                  </button>
                )}
              </div>"""

assert t5_old in text, "T5 old not found"
text = text.replace(t5_old, t5_new, 1)

# 6. ResultsView definition & header
t6_old = "function ResultsView({ params, onChange, onSearch, onSelect }: { params: SearchParams; onChange: (p: SearchParams) => void; onSearch: () => void; onSelect: (h: Hotel) => void }) {"
t6_new = "function ResultsView({ params, onChange, onSearch, onSelect, onOpenMap }: { params: SearchParams; onChange: (p: SearchParams) => void; onSearch: () => void; onSelect: (h: Hotel) => void; onOpenMap?: (hotelId?: string) => void }) {"

assert t6_old in text, "T6 old not found"
text = text.replace(t6_old, t6_new, 1)

# 6b. ResultsView header button
t6b_old = """            <div className="flex gap-1.5 text-xs">
              <span className="text-slate-400 self-center">Ordenar:</span>"""

t6b_new = """            <div className="flex items-center gap-2 flex-wrap">
              {onOpenMap && (
                <button
                  type="button"
                  onClick={() => onOpenMap()}
                  className="px-3 py-1.5 rounded-lg bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1.5 shadow-xs transition-all cursor-pointer hover:scale-105"
                  title="Explorar todos los alojamientos en el plano interactivo de Manta"
                >
                  <span>🗺️</span>
                  <span>Ver en Plano ({results.length})</span>
                </button>
              )}
              <div className="flex gap-1.5 text-xs">
                <span className="text-slate-400 self-center">Ordenar:</span>"""

assert t6b_old in text, "T6b old not found"
text = text.replace(t6b_old, t6b_new, 1)

# 7. ResultsView hotel card mapping
t7_old = "{results.map(h => <HotelCard key={h.id} hotel={h} nights={nights} onSelect={() => onSelect(h)} />)}"
t7_new = "{results.map(h => <HotelCard key={h.id} hotel={h} nights={nights} onSelect={() => onSelect(h)} onOpenMap={onOpenMap} />)}"

assert t7_old in text, "T7 old not found"
text = text.replace(t7_old, t7_new, 1)

# 8. HomePage definition & callbacks
t8_old = """function HomePage({
  params,
  onChange,
  onSearch,
  theme,
  onToggleTheme,
  onOpenConsult,
  onOpenAbout,
  onOpenLegal,
}: {"""

t8_new = """function HomePage({
  params,
  onChange,
  onSearch,
  theme,
  onToggleTheme,
  onOpenConsult,
  onOpenAbout,
  onOpenLegal,
  onSelectHotel,
  onOpenMap,
}: {"""

assert t8_old in text, "T8 old not found"
text = text.replace(t8_old, t8_new, 1)

# 8b. HomePage props type
t8b_old = """  onOpenConsult?: () => void;
  onOpenAbout?: () => void;
  onOpenLegal?: () => void;
}) {"""

t8b_new = """  onOpenConsult?: () => void;
  onOpenAbout?: () => void;
  onOpenLegal?: () => void;
  onSelectHotel?: (h: Hotel) => void;
  onOpenMap?: (hotelId?: string) => void;
}) {"""

assert t8b_old in text, "T8b old not found"
text = text.replace(t8b_old, t8b_new, 1)

# 8c. HomePage SearchBar call
t8c_old = "<div className=\"max-w-4xl mx-auto\"><SearchBar params={params} onChange={onChange} onSearch={onSearch} /></div>"
t8c_new = "<div className=\"max-w-4xl mx-auto\"><SearchBar params={params} onChange={onChange} onSearch={onSearch} onSelectHotel={onSelectHotel} onOpenMapModal={onOpenMap} /></div>"

assert t8c_old in text, "T8c old not found"
text = text.replace(t8c_old, t8c_new, 1)

# 8d. HomePage Ver en Mapa button
t8d_old = """            <button
              type="button"
              onClick={() => setIsHomeMapOpen(true)}
              className="px-3.5 py-1.5 rounded-full bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1.5 shadow-xs transition-all cursor-pointer hover:scale-105"
            >
              <span>🗺️</span>
              <span>Ver en Mapa</span>
            </button>"""

t8d_new = """            <button
              type="button"
              onClick={() => { if (onOpenMap) onOpenMap(); else setIsHomeMapOpen(true); }}
              className="px-3.5 py-1.5 rounded-full bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1.5 shadow-xs transition-all cursor-pointer hover:scale-105"
            >
              <span>🗺️</span>
              <span>Ver en Mapa</span>
            </button>"""

assert t8d_old in text, "T8d old not found"
text = text.replace(t8d_old, t8d_new, 1)

# 8e. HomePage MantaMapModal onSelectHotel
t8e_old = """      {/* ─── Modal de Mapa Geográfico Real ─── */}
      <MantaMapModal
        isOpen={isHomeMapOpen}
        onClose={() => setIsHomeMapOpen(false)}
        onSelectDestination={dest => {
          onChange({ ...params, destination: dest });
          onSearch();
        }}
        hotels={HOTELS}
      />"""

t8e_new = """      {/* ─── Modal de Mapa Geográfico Real ─── */}
      <MantaMapModal
        isOpen={isHomeMapOpen}
        onClose={() => setIsHomeMapOpen(false)}
        onSelectDestination={dest => {
          onChange({ ...params, destination: dest });
          onSearch();
        }}
        hotels={HOTELS}
        onSelectHotel={onSelectHotel}
      />"""

assert t8e_old in text, "T8e old not found"
text = text.replace(t8e_old, t8e_new, 1)

# 9. GuestPage root state and renders
t9_old = """  const [accountInitialTab, setAccountInitialTab] = useState<"hub" | "reservations" | "personal" | "billing" | "payments" | "about">("hub");"""

t9_new = """  const [accountInitialTab, setAccountInitialTab] = useState<"hub" | "reservations" | "personal" | "billing" | "payments" | "about">("hub");
  const [globalHotelMapOpen, setGlobalHotelMapOpen] = useState(false);
  const [globalHotelMapTargetId, setGlobalHotelMapTargetId] = useState<string | undefined>(undefined);

  function handleOpenHotelMap(hotelId?: string) {
    setGlobalHotelMapTargetId(hotelId);
    setGlobalHotelMapOpen(true);
  }"""

assert t9_old in text, "T9 old not found"
text = text.replace(t9_old, t9_new, 1)

# 9b. GuestPage view renderers
t9b_old = """      {view === "home" && (
        <HomePage
          params={params}
          onChange={setParams}
          onSearch={handleSearch}
          theme={theme}
          onToggleTheme={onToggleTheme}
          onOpenConsult={() => setShowConsultModal(true)}
          onOpenAbout={() => setShowAboutModal(true)}
          onOpenLegal={() => setShowLegalModal(true)}
        />
      )}
      {view === "results" && <ResultsView params={params} onChange={setParams} onSearch={handleSearch} onSelect={handleSelectHotel} />}
      {view === "hotel" && selectedHotel && <HotelDetail hotel={selectedHotel} params={params} onBack={() => setView("results")} onBook={r => setHabitacionAReservar(r)} />}"""

t9b_new = """      {view === "home" && (
        <HomePage
          params={params}
          onChange={setParams}
          onSearch={handleSearch}
          theme={theme}
          onToggleTheme={onToggleTheme}
          onOpenConsult={() => setShowConsultModal(true)}
          onOpenAbout={() => setShowAboutModal(true)}
          onOpenLegal={() => setShowLegalModal(true)}
          onSelectHotel={handleSelectHotel}
          onOpenMap={handleOpenHotelMap}
        />
      )}
      {view === "results" && (
        <ResultsView
          params={params}
          onChange={setParams}
          onSearch={handleSearch}
          onSelect={handleSelectHotel}
          onOpenMap={handleOpenHotelMap}
        />
      )}
      {view === "hotel" && selectedHotel && (
        <HotelDetail
          hotel={selectedHotel}
          params={params}
          onBack={() => setView("results")}
          onBook={r => setHabitacionAReservar(r)}
          onOpenMap={handleOpenHotelMap}
        />
      )}"""

assert t9b_old in text, "T9b old not found"
text = text.replace(t9b_old, t9b_new, 1)

# 9c. Global MantaMapModal rendered before closing tag
t9c_old = """      {/* Modal de Reserva y Pago */}
      {habitacionAReservar && selectedHotel && ("""

t9c_new = """      {/* ─── Modal Global de Plano y Mapa de Hoteles de Manta ─── */}
      <MantaMapModal
        isOpen={globalHotelMapOpen}
        onClose={() => {
          setGlobalHotelMapOpen(false);
          setGlobalHotelMapTargetId(undefined);
        }}
        onSelectDestination={dest => {
          setParams(prev => ({ ...prev, destination: dest }));
          setView("results");
          setGlobalHotelMapOpen(false);
          setGlobalHotelMapTargetId(undefined);
        }}
        hotels={HOTELS}
        initialHotelId={globalHotelMapTargetId}
        onSelectHotel={hotel => {
          setSelectedHotel(hotel);
          setView("hotel");
          setGlobalHotelMapOpen(false);
          setGlobalHotelMapTargetId(undefined);
        }}
      />

      {/* Modal de Reserva y Pago */}
      {habitacionAReservar && selectedHotel && ("""

assert t9c_old in text, "T9c old not found"
text = text.replace(t9c_old, t9c_new, 1)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(text)

print("All replacements applied cleanly to GuestPage.tsx!")

