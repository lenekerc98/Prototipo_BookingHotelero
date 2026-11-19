import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Update ResultsView state and filter logic
res_state_old = '''function ResultsView({ params, onChange, onSearch, onSelect, onOpenMap }: { params: SearchParams; onChange: (p: SearchParams) => void; onSearch: () => void; onSelect: (h: Hotel) => void; onOpenMap?: (hotelId?: string) => void }) {
  const [stars, setStars] = useState<number[]>([]);
  const [maxPrice, setMaxPrice] = useState(250);
  const [classification, setClassification] = useState<string>("all");
  const [parish, setParish] = useState<string>("all");
  const [sortBy, setSortBy] = useState<"price" | "rating">("rating");
  const nights = nightsBetween(params.checkIn, params.checkOut);
  let results = HOTELS.filter(h => {
    const d = !params.destination || h.city.toLowerCase().includes(params.destination.toLowerCase()) || (h.parish && h.parish.toLowerCase().includes(params.destination.toLowerCase()));
    const s = stars.length === 0 || stars.includes(h.stars);
    const p = h.priceFrom <= maxPrice;
    const c = h.rooms.some(r => r.capacity >= params.adults);
    const cl = classification === "all" || (h.classification && h.classification.toLowerCase() === classification.toLowerCase());
    const pa = parish === "all" || (h.parish && h.parish.toLowerCase() === parish.toLowerCase());
    return d && s && p && c && cl && pa;
  });'''

res_state_new = '''function ResultsView({ params, onChange, onSearch, onSelect, onOpenMap }: { params: SearchParams; onChange: (p: SearchParams) => void; onSearch: () => void; onSelect: (h: Hotel) => void; onOpenMap?: (hotelId?: string) => void }) {
  const [stars, setStars] = useState<number[]>([]);
  const [maxPrice, setMaxPrice] = useState(250);
  const [classification, setClassification] = useState<string>("all");
  const [parish, setParish] = useState<string>("all");
  const [sortBy, setSortBy] = useState<"price" | "rating">("rating");

  // Filtros de Estancia Populares (Booking/Expedia style)
  const [filterParking, setFilterParking] = useState(false);
  const [filterPetFriendly, setFilterPetFriendly] = useState(false);
  const [filterBreakfast, setFilterBreakfast] = useState(false);
  const [filterPool, setFilterPool] = useState(false);
  const [filterAC, setFilterAC] = useState(false);
  const [filterBeachfront, setFilterBeachfront] = useState(false);

  const nights = nightsBetween(params.checkIn, params.checkOut);
  let results = HOTELS.filter(h => {
    const d = !params.destination || h.city.toLowerCase().includes(params.destination.toLowerCase()) || (h.parish && h.parish.toLowerCase().includes(params.destination.toLowerCase()));
    const s = stars.length === 0 || stars.includes(h.stars);
    const p = h.priceFrom <= maxPrice;
    const c = h.rooms.some(r => r.capacity >= params.adults);
    const cl = classification === "all" || (h.classification && h.classification.toLowerCase() === classification.toLowerCase());
    const pa = parish === "all" || (h.parish && h.parish.toLowerCase() === parish.toLowerCase());

    const matchPark = !filterParking || h.amenities.some(a => a.toLowerCase().includes("parqueadero") || a.toLowerCase().includes("estacionamiento")) || h.tags.some(t => t.toLowerCase().includes("parqueadero"));
    const matchPet = !filterPetFriendly || h.amenities.some(a => a.toLowerCase().includes("mascota") || a.toLowerCase().includes("pet")) || h.tags.some(t => t.toLowerCase().includes("mascota") || t.toLowerCase().includes("pet"));
    const matchBf = !filterBreakfast || h.amenities.some(a => a.toLowerCase().includes("desayuno")) || h.rooms.some(r => r.breakfastIncluded);
    const matchPool = !filterPool || h.amenities.some(a => a.toLowerCase().includes("piscina")) || h.tags.some(t => t.toLowerCase().includes("piscina"));
    const matchAC = !filterAC || h.amenities.some(a => a.toLowerCase().includes("aire") || a.toLowerCase().includes("a/c") || a.toLowerCase().includes("climatizado"));
    const matchBeach = !filterBeachfront || h.tags.some(t => t.toLowerCase().includes("mar") || t.toLowerCase().includes("playa"));

    return d && s && p && c && cl && pa && matchPark && matchPet && matchBf && matchPool && matchAC && matchBeach;
  });'''

assert res_state_old in text, "res_state_old not found"
text = text.replace(res_state_old, res_state_new, 1)
print("ResultsView state & filter logic updated.")

# 2. Add the "Filtros Populares" card in ResultsView sidebar
sidebar_card_old = '''          <div className="rounded-xl p-4 border bg-white" style={{ borderColor: "#e2e8f0" }}>
            <h4 className="font-bold text-slate-700 text-sm mb-2">Clasificación</h4>'''

sidebar_card_new = '''          {/* Filtros Populares de Estancia (Parking, Pet Friendly, Desayuno, A/C, Piscina) */}
          <div className="rounded-xl p-4 border bg-white" style={{ borderColor: "#e2e8f0" }}>
            <div className="flex items-center justify-between mb-2.5">
              <h4 className="font-bold text-slate-700 text-sm">Filtros Populares</h4>
              {(filterParking || filterPetFriendly || filterBreakfast || filterPool || filterAC || filterBeachfront) && (
                <button
                  type="button"
                  onClick={() => {
                    setFilterParking(false);
                    setFilterPetFriendly(false);
                    setFilterBreakfast(false);
                    setFilterPool(false);
                    setFilterAC(false);
                    setFilterBeachfront(false);
                  }}
                  className="text-[10px] font-bold text-amber-600 hover:underline cursor-pointer"
                >
                  Limpiar
                </button>
              )}
            </div>
            <div className="space-y-1.5 text-xs">
              <label className="flex items-center justify-between gap-1.5 cursor-pointer hover:bg-slate-50 p-1 rounded transition-colors">
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={filterParking}
                    onChange={e => setFilterParking(e.target.checked)}
                    className="accent-amber-500 rounded cursor-pointer"
                  />
                  <span className="text-slate-700 font-medium">🅿️ Parqueadero gratis</span>
                </div>
              </label>

              <label className="flex items-center justify-between gap-1.5 cursor-pointer hover:bg-slate-50 p-1 rounded transition-colors">
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={filterPetFriendly}
                    onChange={e => setFilterPetFriendly(e.target.checked)}
                    className="accent-amber-500 rounded cursor-pointer"
                  />
                  <span className="text-slate-700 font-medium">🐾 Admite mascotas</span>
                </div>
              </label>

              <label className="flex items-center justify-between gap-1.5 cursor-pointer hover:bg-slate-50 p-1 rounded transition-colors">
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={filterBreakfast}
                    onChange={e => setFilterBreakfast(e.target.checked)}
                    className="accent-amber-500 rounded cursor-pointer"
                  />
                  <span className="text-slate-700 font-medium">☕ Desayuno incluido</span>
                </div>
              </label>

              <label className="flex items-center justify-between gap-1.5 cursor-pointer hover:bg-slate-50 p-1 rounded transition-colors">
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={filterAC}
                    onChange={e => setFilterAC(e.target.checked)}
                    className="accent-amber-500 rounded cursor-pointer"
                  />
                  <span className="text-slate-700 font-medium">❄️ Aire Acondicionado</span>
                </div>
              </label>

              <label className="flex items-center justify-between gap-1.5 cursor-pointer hover:bg-slate-50 p-1 rounded transition-colors">
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={filterPool}
                    onChange={e => setFilterPool(e.target.checked)}
                    className="accent-amber-500 rounded cursor-pointer"
                  />
                  <span className="text-slate-700 font-medium">🏊 Con Piscina</span>
                </div>
              </label>

              <label className="flex items-center justify-between gap-1.5 cursor-pointer hover:bg-slate-50 p-1 rounded transition-colors">
                <div className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={filterBeachfront}
                    onChange={e => setFilterBeachfront(e.target.checked)}
                    className="accent-amber-500 rounded cursor-pointer"
                  />
                  <span className="text-slate-700 font-medium">🏖️ Frente al Mar / Playa</span>
                </div>
              </label>
            </div>
          </div>

          <div className="rounded-xl p-4 border bg-white" style={{ borderColor: "#e2e8f0" }}>
            <h4 className="font-bold text-slate-700 text-sm mb-2">Clasificación</h4>'''

assert sidebar_card_old in text, "sidebar_card_old not found"
text = text.replace(sidebar_card_old, sidebar_card_new, 1)
print("Sidebar Filtros Populares added.")

# 3. Add Quick Filter Chips above the results list in ResultsView
chips_target_old = '''          <div className="space-y-4">
            {results.map(h => <HotelCard key={h.id} hotel={h} nights={nights} onSelect={() => onSelect(h)} onOpenMap={onOpenMap} />)}'''

chips_target_new = '''          {/* Chips de Filtros Rápidos (Mobile & Desktop) */}
          <div className="flex items-center gap-1.5 overflow-x-auto pb-1 mb-3 scrollbar-none text-xs">
            <span className="text-slate-400 text-[11px] font-semibold mr-1 whitespace-nowrap">Filtros:</span>
            {[
              { id: "park", label: "🅿️ Parqueadero", active: filterParking, toggle: () => setFilterParking(!filterParking) },
              { id: "pet", label: "🐾 Pet Friendly", active: filterPetFriendly, toggle: () => setFilterPetFriendly(!filterPetFriendly) },
              { id: "bf", label: "☕ Desayuno", active: filterBreakfast, toggle: () => setFilterBreakfast(!filterBreakfast) },
              { id: "ac", label: "❄️ A/C", active: filterAC, toggle: () => setFilterAC(!filterAC) },
              { id: "pool", label: "🏊 Piscina", active: filterPool, toggle: () => setFilterPool(!filterPool) },
              { id: "beach", label: "🏖️ Frente al mar", active: filterBeachfront, toggle: () => setFilterBeachfront(!filterBeachfront) },
            ].map(chip => (
              <button
                key={chip.id}
                type="button"
                onClick={chip.toggle}
                className={`px-3 py-1 rounded-full text-xs font-semibold whitespace-nowrap transition-all cursor-pointer border ${
                  chip.active
                    ? "bg-slate-900 text-white border-slate-900 shadow-xs"
                    : "bg-white text-slate-600 border-slate-200 hover:bg-slate-100"
                }`}
              >
                {chip.label}
              </button>
            ))}
          </div>

          <div className="space-y-4">
            {results.map(h => <HotelCard key={h.id} hotel={h} nights={nights} onSelect={() => onSelect(h)} onOpenMap={onOpenMap} />)}'''

assert chips_target_old in text, "chips_target_old not found"
text = text.replace(chips_target_old, chips_target_new, 1)
print("Quick chips added to ResultsView.")

# 4. Update GuestPage root state and HotelDetail onBook call
gp_root_old = '''  const [selectedHotel, setSelectedHotel] = useState<Hotel | null>(null);
  const [habitacionAReservar, setHabitacionAReservar] = useState<RoomOffer | null>(null);'''

gp_root_new = '''  const [selectedHotel, setSelectedHotel] = useState<Hotel | null>(null);
  const [habitacionAReservar, setHabitacionAReservar] = useState<RoomOffer | null>(null);
  const [planInicialAReservar, setPlanInicialAReservar] = useState<"flexible" | "non_refundable" | "breakfast_plus">("flexible");'''

assert gp_root_old in text, "gp_root_old not found"
text = text.replace(gp_root_old, gp_root_new, 1)

# 4b. Update HotelDetail rendering in GuestPage
hd_render_old = '''      {view === "hotel" && selectedHotel && (
        <HotelDetail
          hotel={selectedHotel}
          params={params}
          onBack={() => setView("results")}
          onBook={r => setHabitacionAReservar(r)}
          onOpenMap={handleOpenHotelMap}
        />
      )}'''

hd_render_new = '''      {view === "hotel" && selectedHotel && (
        <HotelDetail
          hotel={selectedHotel}
          params={params}
          onBack={() => setView("results")}
          onBook={(r, plan) => {
            setHabitacionAReservar(r);
            setPlanInicialAReservar(plan || "flexible");
          }}
          onOpenMap={handleOpenHotelMap}
        />
      )}'''

assert hd_render_old in text, "hd_render_old not found"
text = text.replace(hd_render_old, hd_render_new, 1)

# 4c. Update ModalReserva in GuestPage
modal_res_call_old = '''      {/* Modal de Reserva y Pago */}
      {habitacionAReservar && selectedHotel && (
        <ModalReserva
          hotel={selectedHotel}
          room={habitacionAReservar}
          params={params}
          user={user}
          onClose={() => setHabitacionAReservar(null)}
          onGuestLogin={onGuestLogin}
          onReservationCreated={handleReservationCreated}
        />
      )}'''

modal_res_call_new = '''      {/* Modal de Reserva y Pago */}
      {habitacionAReservar && selectedHotel && (
        <ModalReserva
          hotel={selectedHotel}
          room={habitacionAReservar}
          params={params}
          user={user}
          initialPlan={planInicialAReservar}
          onClose={() => setHabitacionAReservar(null)}
          onGuestLogin={onGuestLogin}
          onReservationCreated={handleReservationCreated}
        />
      )}'''

assert modal_res_call_old in text, "modal_res_call_old not found"
text = text.replace(modal_res_call_old, modal_res_call_new, 1)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Step 4 applied cleanly!")

