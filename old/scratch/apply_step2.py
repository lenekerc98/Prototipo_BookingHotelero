import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Update ModalReserva declaration and state
mod_decl_old = '''function ModalReserva({
  hotel,
  room,
  params,
  user,
  onClose,
  onGuestLogin,
  onReservationCreated,
}: {
  hotel: Hotel;
  room: RoomOffer;
  params: SearchParams;
  user: GuestUser | null;
  onClose: () => void;
  onGuestLogin: (u: GuestUser) => void;
  onReservationCreated?: (r: MyReservation) => void;
}) {
  const nights = Math.max(nightsBetween(params.checkIn, params.checkOut), 1);

  // RF-04: Planes de Tarifa
  const [ratePlan, setRatePlan] = useState<"flexible" | "non_refundable" | "breakfast_plus">("flexible");'''

mod_decl_new = '''function ModalReserva({
  hotel,
  room,
  params,
  user,
  initialPlan = "flexible",
  onClose,
  onGuestLogin,
  onReservationCreated,
}: {
  hotel: Hotel;
  room: RoomOffer;
  params: SearchParams;
  user: GuestUser | null;
  initialPlan?: "flexible" | "non_refundable" | "breakfast_plus";
  onClose: () => void;
  onGuestLogin: (u: GuestUser) => void;
  onReservationCreated?: (r: MyReservation) => void;
}) {
  const nights = Math.max(nightsBetween(params.checkIn, params.checkOut), 1);

  // RF-04: Planes de Tarifa
  const [ratePlan, setRatePlan] = useState<"flexible" | "non_refundable" | "breakfast_plus">(initialPlan);
  // Modalidad de Pago: Pagar ahora en línea vs Pagar en el hotel al llegar
  const [paymentMode, setPaymentMode] = useState<"online" | "hotel">("hotel");'''

assert mod_decl_old in text, "mod_decl_old not found"
text = text.replace(mod_decl_old, mod_decl_new, 1)

# 2. Add handleConfirmPayAtHotel inside ModalReserva
step_state_old = '''  const [authError, setAuthError] = useState("");'''
step_state_new = '''  const [authError, setAuthError] = useState("");

  function handleConfirmPayAtHotel() {
    if (!form.name || !form.email || !form.dni) {
      alert("Por favor completa tus datos obligatorios (Nombre, Correo y Documento de identificación).");
      return;
    }
    setProcessing(true);
    setTimeout(() => {
      setProcessing(false);
      setStep("invoice");
      reproducirSonidoNuevaReserva();

      const createdRes: MyReservation = {
        id: resId,
        hotel: hotel.name,
        hotelId: hotel.id,
        city: hotel.city,
        room: `${room.type} (${ratePlan === "non_refundable" ? "No Reembolsable -10%" : ratePlan === "breakfast_plus" ? "Desayuno Manabita Incluido" : "Tarifa Flexible"})`,
        checkIn: params.checkIn,
        checkOut: params.checkOut,
        nights,
        total,
        status: "confirmed",
        image: room.image,
        guestName: form.name || user?.name || "Huésped Invitado",
        guestEmail: form.email || user?.email || "invitado@alojamanta.ec",
        guestPhone: form.phone,
        payMethod: "PAGO EN EL HOTEL AL LLEGAR (RECEPCIÓN)",
      };

      if (onReservationCreated) {
        onReservationCreated(createdRes);
      }

      addAuditLog({
        hotelId: hotel.id,
        hotelName: hotel.name,
        action: "RESERVA_PAGO_EN_HOTEL",
        user: form.name || user?.name || "Huésped Web",
        role: "Huésped / Cliente",
        detail: `Reserva ${resId} confirmada con modalidad PAGO AL LLEGAR en ${hotel.name} (${room.type}, ${nights} noches) · Total a cobrar en recepción: US$${total.toFixed(2)} (IVA ${ivaPct}%)`,
      });
    }, 450);
  }'''

assert step_state_old in text, "step_state_old not found"
text = text.replace(step_state_old, step_state_new, 1)

# 3. Add Section 4: Modalidad de Pago in Step 2 ("details") before PriceBreakdownBox
section3_end = '''              <div>
                <label className="block text-xs text-slate-400 mb-1">Observaciones o hora estimada de arribo</label>
                <textarea className="w-full px-3 py-2 rounded-lg border text-sm outline-none resize-none" style={{ borderColor: "#e2e8f0", color: "#1e293b" }} rows={2} value={form.notes} onChange={e => setForm({ ...form, notes: e.target.value })} placeholder="Ej: Llegada en vuelo de las 15:30, preferencia piso alto..." />
              </div>'''

section4_payment_mode = '''              {/* 4. Modalidad de Pago (Booking.com style: Paga al llegar vs Paga en línea) */}
              <div className="rounded-xl border p-3.5 bg-slate-50/70 space-y-2.5" style={{ borderColor: "#e2e8f0" }}>
                <div className="flex items-center justify-between">
                  <p className="text-xs font-bold uppercase tracking-wider text-slate-700 flex items-center gap-1.5">
                    <span>4. ¿Cuándo y cómo deseas pagar?</span>
                  </p>
                  <span className="text-[10px] font-bold text-emerald-800 bg-emerald-100 px-2 py-0.5 rounded-full border border-emerald-300">
                    Garantía Local Manta
                  </span>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
                  <label className={`p-3 rounded-xl border cursor-pointer transition-all flex flex-col justify-between gap-2 ${
                    paymentMode === "hotel"
                      ? "bg-emerald-50 border-emerald-500 ring-2 ring-emerald-300/60 shadow-xs"
                      : "bg-white border-slate-200 hover:border-slate-300"
                  }`}>
                    <div className="flex items-start gap-2.5">
                      <input
                        type="radio"
                        name="paymentMode"
                        checked={paymentMode === "hotel"}
                        onChange={() => setPaymentMode("hotel")}
                        className="accent-emerald-600 mt-0.5 cursor-pointer"
                      />
                      <div>
                        <p className="font-bold text-slate-900 text-xs flex items-center gap-1">
                          <span>🏨</span>
                          <span>Pagar en el hotel (Al llegar)</span>
                        </p>
                        <p className="text-[11px] text-slate-500 mt-1 leading-relaxed">
                          ¡No pagas nada hoy! Cancelas al hacer check-in en la recepción de <strong>{hotel.name}</strong> en efectivo, transferencia bancaria directa o tarjeta física.
                        </p>
                      </div>
                    </div>
                    <span className="text-[10px] font-bold text-emerald-800 bg-emerald-100 px-2 py-0.5 rounded-md self-start border border-emerald-200">
                      ✓ Sin cargo hoy · Paga al check-in
                    </span>
                  </label>

                  <label className={`p-3 rounded-xl border cursor-pointer transition-all flex flex-col justify-between gap-2 ${
                    paymentMode === "online"
                      ? "bg-amber-50 border-amber-500 ring-2 ring-amber-300/60 shadow-xs"
                      : "bg-white border-slate-200 hover:border-slate-300"
                  }`}>
                    <div className="flex items-start gap-2.5">
                      <input
                        type="radio"
                        name="paymentMode"
                        checked={paymentMode === "online"}
                        onChange={() => setPaymentMode("online")}
                        className="accent-amber-500 mt-0.5 cursor-pointer"
                      />
                      <div>
                        <p className="font-bold text-slate-900 text-xs flex items-center gap-1">
                          <span>💳</span>
                          <span>Pagar ahora en línea</span>
                        </p>
                        <p className="text-[11px] text-slate-500 mt-1 leading-relaxed">
                          Paga de forma inmediata y 100% segura con Tarjeta de Crédito/Débito, PayPhone o DeUna. Tu habitación queda saldada y garantizada al instante.
                        </p>
                      </div>
                    </div>
                    <span className="text-[10px] font-bold text-amber-800 bg-amber-100 px-2 py-0.5 rounded-md self-start border border-amber-200">
                      ✓ Confirmación 100% Pagada
                    </span>
                  </label>
                </div>
              </div>'''

assert section3_end in text, "section3_end not found"
text = text.replace(section3_end, section3_end + "\n\n" + section4_payment_mode, 1)

# 4. Update the bottom buttons of Step 2:
step2_buttons_old = '''              <div className="flex gap-2">
                {!user && <button onClick={() => setStep("auth")} className="px-4 py-3 rounded-xl text-sm font-medium border" style={{ borderColor: "#e2e8f0", color: "#64748b" }}>← Atrás</button>}
                <button onClick={() => setStep("payment")} className="flex-1 py-3 rounded-xl font-bold text-sm hover:opacity-90" style={{ background: "#f59e0b", color: "#0c1220" }}>
                  Continuar al pago seguro →
                </button>
              </div>'''

step2_buttons_new = '''              <div className="flex gap-2 pt-1">
                {!user && (
                  <button
                    type="button"
                    onClick={() => setStep("auth")}
                    className="px-4 py-3 rounded-xl text-sm font-medium border cursor-pointer hover:bg-slate-50 transition-colors"
                    style={{ borderColor: "#e2e8f0", color: "#64748b" }}
                  >
                    ← Atrás
                  </button>
                )}

                {paymentMode === "hotel" ? (
                  <button
                    type="button"
                    disabled={processing}
                    onClick={handleConfirmPayAtHotel}
                    className="flex-1 py-3.5 px-4 rounded-xl font-black text-sm transition-all shadow-md hover:shadow-lg flex items-center justify-center gap-2 cursor-pointer bg-gradient-to-r from-emerald-600 to-emerald-500 hover:from-emerald-500 hover:to-emerald-400 text-white hover:scale-[1.01] active:scale-95 disabled:opacity-70"
                  >
                    {processing ? (
                      <span className="flex items-center gap-2">
                        <svg className="animate-spin w-4 h-4" viewBox="0 0 24 24" fill="none"><circle cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="3" strokeDasharray="60" strokeDashoffset="20" /></svg>
                        Confirmando reserva...
                      </span>
                    ) : (
                      <>
                        <span>🏨 Confirmar Reserva y Pagar al Llegar ({fmt(total)})</span>
                        <span>→</span>
                      </>
                    )}
                  </button>
                ) : (
                  <button
                    type="button"
                    onClick={() => {
                      if (!form.name || !form.email || !form.dni) {
                        alert("Por favor completa tu nombre, correo y documento de identificación.");
                        return;
                      }
                      setStep("payment");
                    }}
                    className="flex-1 py-3.5 px-4 rounded-xl font-black text-sm transition-all shadow-md hover:shadow-lg flex items-center justify-center gap-2 cursor-pointer bg-amber-500 hover:bg-amber-400 text-slate-950 hover:scale-[1.01] active:scale-95"
                  >
                    <span>Continuar al Pago Seguro en Línea →</span>
                  </button>
                )}
              </div>'''

assert step2_buttons_old in text, "step2_buttons_old not found"
text = text.replace(step2_buttons_old, step2_buttons_new, 1)

# 5. Update invoice payment confirmation
inv_banner_old = '''                {/* Payment confirmation */}
                <div className="px-4 py-3 flex items-center gap-3" style={{ background: "#d1fae5", borderTop: "1px solid #a7f3d0" }}>
                  <span className="text-green-600 text-lg">✓</span>
                  <div>
                    <p className="text-xs font-bold text-green-700">Pago procesado correctamente</p>
                    <p className="text-xs text-green-600">Tarjeta **** **** **** {last4} · {fmt(total)} · {issueDate}</p>
                  </div>
                </div>'''

inv_banner_new = '''                {/* Payment confirmation según modalidad */}
                {paymentMode === "hotel" ? (
                  <div className="px-4 py-3 flex items-start gap-3 bg-emerald-50 border-t border-emerald-200">
                    <span className="text-emerald-700 text-xl font-bold">🏨</span>
                    <div className="text-xs">
                      <p className="font-bold text-emerald-900">Modalidad: Pago directo en el hotel al llegar (Check-in)</p>
                      <p className="text-emerald-800 mt-0.5">Saldo pendiente a liquidar en recepción: <strong className="text-amber-800 font-mono text-sm">{fmt(total)}</strong></p>
                      <p className="text-[11px] text-emerald-700 mt-0.5">Medios aceptados en recepción: Efectivo en US$, Transferencia bancaria local o Tarjeta física.</p>
                    </div>
                  </div>
                ) : (
                  <div className="px-4 py-3 flex items-center gap-3 bg-emerald-50 border-t border-emerald-200">
                    <span className="text-green-600 text-lg">✓</span>
                    <div>
                      <p className="text-xs font-bold text-green-700">Pago procesado en línea correctamente</p>
                      <p className="text-xs text-green-600">Tarjeta **** **** **** {last4} · {fmt(total)} · {issueDate} · Saldo pendiente: US$ 0.00</p>
                    </div>
                  </div>
                )}'''

assert inv_banner_old in text, "inv_banner_old not found"
text = text.replace(inv_banner_old, inv_banner_new, 1)

# 6. Add WhatsApp button above close button in ModalReserva invoice step
inv_modal_foot_old = '''              <div className="flex gap-2 pt-3">
                <button onClick={onClose} className="flex-1 py-2.5 rounded-xl text-sm font-medium border" style={{ borderColor: "#e2e8f0", color: "#64748b" }}>Cerrar</button>
                <button className="flex-1 py-2.5 rounded-xl text-sm font-bold hover:opacity-90 transition-all shadow-sm flex items-center justify-center gap-1.5" style={{ background: "#f59e0b", color: "#0c1220" }}>
                  <span>⬇</span>
                  <span>Descargar Comprobante & Voucher PDF</span>
                </button>
              </div>'''

inv_modal_foot_new = '''              <div className="space-y-2 pt-3">
                <a
                  href={buildWhatsAppUrl(
                    hotel.phone,
                    hotel.name,
                    resId,
                    form.name || user?.name || "Huésped",
                    fmtDateShort(params.checkIn),
                    fmtDateShort(params.checkOut),
                    room.type,
                    paymentMode === "hotel" ? "PAGO EN EL HOTEL AL LLEGAR" : "PAGO EN LINEA",
                    paymentMode === "hotel" ? total : 0
                  )}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-emerald-600 to-emerald-500 hover:from-emerald-500 hover:to-emerald-400 text-white font-bold text-xs sm:text-sm flex items-center justify-center gap-2 shadow-md hover:shadow-lg transition-all cursor-pointer no-underline hover:scale-[1.01]"
                >
                  <span className="text-base sm:text-lg">💬</span>
                  <span>Contactar a {hotel.name} por WhatsApp con mi Reserva</span>
                </a>
                <div className="flex gap-2">
                  <button onClick={onClose} className="flex-1 py-2.5 rounded-xl text-sm font-medium border cursor-pointer hover:bg-slate-50 transition-colors" style={{ borderColor: "#e2e8f0", color: "#64748b" }}>Cerrar</button>
                  <button className="flex-1 py-2.5 rounded-xl text-sm font-bold hover:opacity-90 transition-all shadow-sm flex items-center justify-center gap-1.5 cursor-pointer" style={{ background: "#f59e0b", color: "#0c1220" }}>
                    <span>⬇</span>
                    <span>Descargar Comprobante & Voucher PDF</span>
                  </button>
                </div>
              </div>'''

assert inv_modal_foot_old in text, "inv_modal_foot_old not found"
text = text.replace(inv_modal_foot_old, inv_modal_foot_new, 1)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Step 2 applied cleanly!")
