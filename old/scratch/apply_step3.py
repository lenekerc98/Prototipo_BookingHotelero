import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Update HotelCard with scarcity alert and payment flexibility badge
card_old = '''            <div className="flex flex-wrap gap-1 mt-2">
              {hotel.amenities.slice(0, 5).map(a => <span key={a} className="text-[10px] px-2 py-0.5 rounded-full" style={{ background: "#f1f5f9", color: "#475569" }}>{a}</span>)}
            </div>'''

card_new = '''            {/* Alertas de Escasez y Prueba Social (Booking.com style) */}
            <div className="flex items-center gap-1.5 flex-wrap mt-2">
              {hotel.rooms.some(r => r.available <= 2) && (
                <span className="text-[10px] font-black px-2 py-0.5 rounded-full bg-rose-50 text-rose-700 border border-rose-200 flex items-center gap-1">
                  <span>🔥</span>
                  <span>¡Solo quedan {Math.min(...hotel.rooms.map(r => r.available))} cupos!</span>
                </span>
              )}
              {hotel.rating >= 4.4 && (
                <span className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-amber-50 text-amber-900 border border-amber-200 flex items-center gap-1">
                  <span>⚡</span>
                  <span>Alta demanda</span>
                </span>
              )}
              <span className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-emerald-50 text-emerald-800 border border-emerald-200 flex items-center gap-1">
                <span>✓</span>
                <span>Paga en el hotel o en línea</span>
              </span>
              {hotel.tags.some(t => t.toLowerCase().includes("pet") || t.toLowerCase().includes("mascota")) && (
                <span className="text-[10px] font-semibold px-2 py-0.5 rounded-full bg-blue-50 text-blue-700 border border-blue-200 flex items-center gap-1">
                  <span>🐾</span>
                  <span>Pet Friendly</span>
                </span>
              )}
              {hotel.amenities.some(a => a.toLowerCase().includes("parqueadero") || a.toLowerCase().includes("estacionamiento")) && (
                <span className="text-[10px] font-semibold px-2 py-0.5 rounded-full bg-slate-100 text-slate-700 border border-slate-200 flex items-center gap-1">
                  <span>🅿️</span>
                  <span>Parqueadero</span>
                </span>
              )}
            </div>

            <div className="flex flex-wrap gap-1 mt-2">
              {hotel.amenities.slice(0, 5).map(a => <span key={a} className="text-[10px] px-2 py-0.5 rounded-full" style={{ background: "#f1f5f9", color: "#475569" }}>{a}</span>)}
            </div>'''

assert card_old in text, "card_old not found"
text = text.replace(card_old, card_new, 1)
print("HotelCard updated with scarcity and badges.")

# 2. Update HotelDetail header with WhatsApp button
detail_header_old = '''<div className="flex items-center gap-2 flex-wrap mt-0.5">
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
              </div>'''

detail_header_new = '''<div className="flex items-center gap-2 flex-wrap mt-1">
                <p className="text-sm text-slate-400">📍 {hotel.address} · {hotel.distance}</p>
                {onOpenMap && (
                  <button
                    type="button"
                    onClick={() => onOpenMap(hotel.id)}
                    className="text-xs font-bold text-slate-900 bg-amber-400 hover:bg-amber-300 px-2.5 py-1 rounded-lg border border-amber-500 shadow-xs transition-all cursor-pointer flex items-center gap-1 hover:scale-105"
                    title="Ver la ubicación exacta de este hotel en el plano satelital y callejero de Manta"
                  >
                    <span>🗺️ Ver en plano</span>
                  </button>
                )}
                <a
                  href={buildWhatsAppUrl(hotel.phone, hotel.name)}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="text-xs font-bold text-emerald-800 bg-emerald-50 hover:bg-emerald-100 border border-emerald-300 px-2.5 py-1 rounded-lg transition-all cursor-pointer flex items-center gap-1 hover:scale-105 no-underline"
                  title="Contactar al hotel por WhatsApp para consultas de estadía"
                >
                  <span>💬</span>
                  <span>WhatsApp Hotel</span>
                </a>
              </div>'''

assert detail_header_old in text, "detail_header_old not found"
text = text.replace(detail_header_old, detail_header_new, 1)
print("HotelDetail header updated with WhatsApp.")

# 3. Update HotelDetail room card with Rate Plan Selector and Scarcity Alert
room_card_old = '''                <div className="mt-3 pt-3 border-t space-y-3" style={{ borderColor: "#f1f5f9" }}>
                  <PriceBreakdownBox
                    basePrice={room.pricePerNight}
                    nights={nights}
                    hasService10={hotel.gravaServicio10}
                    hotelName={hotel.name}
                    defaultExpanded={false}
                    showToggle={true}
                  />
                  <div className="flex items-center justify-between">
                    <div>
                      <span className={`text-[11px] font-semibold px-2.5 py-1 rounded-full ${room.available <= 2 ? "bg-amber-50 text-amber-700 border border-amber-200" : "bg-emerald-50 text-emerald-700 border border-emerald-200"}`}>
                        {room.available <= 2 ? `Últimas ${room.available} habitaciones disponibles` : `${room.available} habitaciones disponibles`}
                      </span>
                    </div>
                    <button onClick={() => onBook(room)} className="px-6 py-2.5 rounded-xl font-bold text-sm hover:opacity-90 active:scale-95 transition-all shadow-sm" style={{ background: "#f59e0b", color: "#0c1220" }}>
                      Reservar Cupo →
                    </button>
                  </div>
                </div>'''

room_card_new = '''                <div className="mt-3 pt-3 border-t space-y-3" style={{ borderColor: "#f1f5f9" }}>
                  {/* Selector de Planes de Tarifa por Habitación (Booking.com style) */}
                  <div className="rounded-xl border p-3 bg-slate-50/80 space-y-2 border-slate-200">
                    <p className="text-[11px] font-bold uppercase tracking-wider text-slate-600 flex items-center justify-between">
                      <span>Planes tarifarios disponibles para este cuarto</span>
                      <span className="text-[10px] text-emerald-700 font-semibold">✓ Cancelación flexible o Descuento</span>
                    </p>
                    <div className="grid grid-cols-1 sm:grid-cols-3 gap-2 text-xs">
                      {/* Plan 1: Flexible */}
                      <div className="p-2.5 rounded-lg border bg-white border-slate-200 flex flex-col justify-between hover:border-amber-400 transition-all">
                        <div>
                          <p className="font-bold text-slate-800 text-xs flex items-center gap-1">
                            <span className="text-emerald-600">✓</span>
                            <span>Tarifa Flexible</span>
                          </p>
                          <p className="text-[10px] text-slate-500 mt-0.5 leading-tight">Cancelación sin costo hasta 24h antes · Paga al llegar o en línea</p>
                        </div>
                        <div className="mt-2 pt-1.5 border-t border-slate-100 flex items-center justify-between">
                          <span className="font-mono font-bold text-slate-800 text-xs">{fmt(room.pricePerNight)}/n</span>
                          <button
                            type="button"
                            onClick={() => onBook(room, "flexible")}
                            className="px-2.5 py-1 rounded-md bg-slate-900 hover:bg-slate-800 text-white font-bold text-[10px] transition-colors cursor-pointer"
                          >
                            Elegir →
                          </button>
                        </div>
                      </div>

                      {/* Plan 2: No reembolsable -10% */}
                      <div className="p-2.5 rounded-lg border bg-emerald-50/50 border-emerald-200 flex flex-col justify-between hover:border-emerald-400 transition-all">
                        <div>
                          <p className="font-bold text-emerald-900 text-xs flex items-center gap-1">
                            <span>🏷️</span>
                            <span>No Reembolsable (-10%)</span>
                          </p>
                          <p className="text-[10px] text-slate-500 mt-0.5 leading-tight">Mejor precio garantizado · Ahorro inmediato del 10% en tu estancia</p>
                        </div>
                        <div className="mt-2 pt-1.5 border-t border-emerald-100 flex items-center justify-between">
                          <span className="font-mono font-bold text-emerald-800 text-xs">{fmt(Math.round(room.pricePerNight * 0.90 * 100) / 100)}/n</span>
                          <button
                            type="button"
                            onClick={() => onBook(room, "non_refundable")}
                            className="px-2.5 py-1 rounded-md bg-emerald-700 hover:bg-emerald-600 text-white font-bold text-[10px] transition-colors cursor-pointer"
                          >
                            Elegir →
                          </button>
                        </div>
                      </div>

                      {/* Plan 3: Con Desayuno Incluido */}
                      <div className="p-2.5 rounded-lg border bg-amber-50/50 border-amber-200 flex flex-col justify-between hover:border-amber-400 transition-all">
                        <div>
                          <p className="font-bold text-slate-800 text-xs flex items-center gap-1">
                            <span>☕</span>
                            <span>Con Desayuno Buffet</span>
                          </p>
                          <p className="text-[10px] text-slate-500 mt-0.5 leading-tight">Desayuno manabita diario para todos los huéspedes · Cancelación flexible</p>
                        </div>
                        <div className="mt-2 pt-1.5 border-t border-amber-100 flex items-center justify-between">
                          <span className="font-mono font-bold text-slate-800 text-xs">{fmt(room.breakfastIncluded ? room.pricePerNight : room.pricePerNight + 6)}/n</span>
                          <button
                            type="button"
                            onClick={() => onBook(room, "breakfast_plus")}
                            className="px-2.5 py-1 rounded-md bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-[10px] transition-colors cursor-pointer"
                          >
                            Elegir →
                          </button>
                        </div>
                      </div>
                    </div>
                  </div>

                  <PriceBreakdownBox
                    basePrice={room.pricePerNight}
                    nights={nights}
                    hasService10={hotel.gravaServicio10}
                    hotelName={hotel.name}
                    defaultExpanded={false}
                    showToggle={true}
                  />

                  {/* Alerta de Escasez y Botón Principal */}
                  <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 pt-1">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className={`text-[11px] font-bold px-2.5 py-1 rounded-full ${
                        room.available <= 2
                          ? "bg-rose-100 text-rose-800 border border-rose-300"
                          : "bg-emerald-50 text-emerald-700 border border-emerald-200"
                      }`}>
                        {room.available <= 2
                          ? `🔥 ¡Solo quedan ${room.available} habitaciones disponibles a este precio!`
                          : `✓ ${room.available} habitaciones disponibles para venta web`}
                      </span>
                      {room.available <= 2 && (
                        <span className="text-[10px] text-slate-400 italic">
                          ⏱️ Alta demanda para tus fechas en Manta
                        </span>
                      )}
                    </div>
                    <button
                      type="button"
                      onClick={() => onBook(room, "flexible")}
                      className="px-6 py-2.5 rounded-xl font-bold text-sm hover:opacity-90 active:scale-95 transition-all shadow-sm cursor-pointer whitespace-nowrap self-end sm:self-auto"
                      style={{ background: "#f59e0b", color: "#0c1220" }}
                    >
                      Reservar Habitación →
                    </button>
                  </div>
                </div>'''

assert room_card_old in text, "room_card_old not found"
text = text.replace(room_card_old, room_card_new, 1)
print("HotelDetail room rate plan & scarcity applied.")

# 4. Update HotelDetail function signature to accept initialPlan
hd_sig_old = 'function HotelDetail({ hotel, params, onBack, onBook, onOpenMap }: { hotel: Hotel; params: SearchParams; onBack: () => void; onBook: (r: RoomOffer) => void; onOpenMap?: (hotelId: string) => void }) {'
hd_sig_new = 'function HotelDetail({ hotel, params, onBack, onBook, onOpenMap }: { hotel: Hotel; params: SearchParams; onBack: () => void; onBook: (r: RoomOffer, plan?: "flexible" | "non_refundable" | "breakfast_plus") => void; onOpenMap?: (hotelId: string) => void }) {'

assert hd_sig_old in text, "hd_sig_old not found"
text = text.replace(hd_sig_old, hd_sig_new, 1)
print("HotelDetail signature updated.")

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Part 2 written successfully.")

