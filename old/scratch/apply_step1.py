import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Add buildWhatsAppUrl helper near the top of GuestPage.tsx
helper_code = '''
// ─── Helper de Enlace Directo a WhatsApp para Hoteles de Manta ────────────────
function buildWhatsAppUrl(
  phone: string | undefined,
  hotelName: string,
  resId?: string,
  guestName?: string,
  checkIn?: string,
  checkOut?: string,
  roomType?: string,
  paymentMethod?: string,
  balanceDue?: number
): string {
  const raw = (phone || "593999999999").replace(/\\D/g, "");
  let formatted = raw;
  if (!formatted.startsWith("593")) {
    if (formatted.startsWith("0")) {
      formatted = "593" + formatted.slice(1);
    } else {
      formatted = "593" + formatted;
    }
  }
  let msg = "";
  if (resId) {
    const payText = paymentMethod && paymentMethod.includes("HOTEL")
      ? `Modalidad: Pago en recepción al llegar (Saldo a liquidar en check-in: US$${(balanceDue ?? 0).toFixed(2)})`
      : `Modalidad: Pagado 100% en línea (Saldo: US$0.00)`;
    msg = `¡Hola ${hotelName}! Acabo de confirmar mi reserva #${resId} a través del portal de Manta para el ${checkIn || ""} al ${checkOut || ""} (${roomType || "Habitación"}). Mi nombre es ${guestName || "Huésped"}. ${payText}. Quisiera coordinar detalles de mi llegada.`;
  } else {
    msg = `¡Hola ${hotelName}! Vi su alojamiento en el portal oficial de Manta y quisiera consultar sobre disponibilidad y tarifas para mi estancia.`;
  }
  return `https://wa.me/${formatted}?text=${encodeURIComponent(msg)}`;
}
'''

if "function buildWhatsAppUrl" not in text:
    target_top = 'type GuestView = "home" | "results" | "hotel" | "account";'
    assert target_top in text, "target_top not found"
    text = text.replace(target_top, target_top + "\n" + helper_code, 1)
    print("Added buildWhatsAppUrl helper.")

# 2. Update InvoiceModal with WhatsApp button
inv_btn_old = '''        <div className="px-6 py-4 border-t flex gap-2" style={{ borderColor: "#e2e8f0" }}>
          <button onClick={onClose} className="flex-1 py-2 rounded-xl text-sm font-medium border" style={{ borderColor: "#e2e8f0", color: "#64748b" }}>Cerrar</button>
          <button className="flex-1 py-2 rounded-xl text-sm font-bold" style={{ background: "#f59e0b", color: "#0c1220" }}>⬇ Descargar Voucher PDF</button>
        </div>'''

inv_btn_new = '''        <div className="px-6 py-4 border-t space-y-2" style={{ borderColor: "#e2e8f0" }}>
          <a
            href={buildWhatsAppUrl(hotelMeta.telefono, hotelMeta.nombreComercial, res.id, res.guestName, fmtDateShort(res.checkIn), fmtDateShort(res.checkOut), res.room, res.payMethod, res.payMethod?.includes("HOTEL") ? res.total : 0)}
            target="_blank"
            rel="noopener noreferrer"
            className="w-full py-2.5 px-3 rounded-xl bg-gradient-to-r from-emerald-600 to-emerald-500 hover:from-emerald-500 hover:to-emerald-400 text-white font-bold text-xs flex items-center justify-center gap-2 shadow-sm transition-all cursor-pointer no-underline"
          >
            <span className="text-sm">💬</span>
            <span>Contactar a {hotelMeta.nombreComercial} por WhatsApp</span>
          </a>
          <div className="flex gap-2">
            <button onClick={onClose} className="flex-1 py-2 rounded-xl text-sm font-medium border cursor-pointer hover:bg-slate-50 transition-colors" style={{ borderColor: "#e2e8f0", color: "#64748b" }}>Cerrar</button>
            <button className="flex-1 py-2 rounded-xl text-sm font-bold cursor-pointer hover:opacity-90 transition-opacity shadow-sm" style={{ background: "#f59e0b", color: "#0c1220" }}>⬇ Descargar Voucher PDF</button>
          </div>
        </div>'''

assert inv_btn_old in text, "inv_btn_old not found"
text = text.replace(inv_btn_old, inv_btn_new, 1)
print("Updated InvoiceModal with WhatsApp button.")

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Part 1 written successfully.")

