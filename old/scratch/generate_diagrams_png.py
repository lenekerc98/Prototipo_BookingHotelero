import os
import shutil
from PIL import Image, ImageDraw, ImageFont

def get_font(size, bold=False):
    # Try Windows standard fonts
    font_names = ["arialbd.ttf" if bold else "arial.ttf", "segoeuib.ttf" if bold else "segoeui.ttf", "calibrib.ttf" if bold else "calibri.ttf"]
    for fn in font_names:
        try:
            return ImageFont.truetype(fn, size)
        except:
            continue
    return ImageFont.load_default()

def draw_rounded_rect(draw, bbox, radius, fill, outline=None, width=1):
    draw.rounded_rectangle(bbox, radius=radius, fill=fill, outline=outline, width=width)

def draw_arrow(draw, start, end, color="#475569", width=2, arrow_size=8):
    draw.line([start, end], fill=color, width=width)
    x1, y1 = start
    x2, y2 = end
    import math
    angle = math.atan2(y2 - y1, x2 - x1)
    # Arrow head
    p1 = (x2 - arrow_size * math.cos(angle - math.pi / 6), y2 - arrow_size * math.sin(angle - math.pi / 6))
    p2 = (x2 - arrow_size * math.cos(angle + math.pi / 6), y2 - arrow_size * math.sin(angle + math.pi / 6))
    draw.polygon([end, p1, p2], fill=color)

def generate_as_is_diagram(output_path):
    width, height = 1500, 1050
    img = Image.new("RGB", (width, height), "#f8fafc")
    draw = ImageDraw.Draw(img)

    # Fonts
    title_font = get_font(26, bold=True)
    subtitle_font = get_font(15, bold=False)
    header_font = get_font(16, bold=True)
    box_title_font = get_font(13, bold=True)
    box_text_font = get_font(11, bold=False)
    badge_font = get_font(10, bold=True)

    # Main Header
    draw.rectangle([(0, 0), (width, 80)], fill="#0f172a")
    draw.text((40, 16), "DIAGRAMA DE PROCESO ACTUAL (AS-IS) - SISTEMA HOTELERO MANTA", fill="#f8fafc", font=title_font)
    draw.text((40, 48), "Flujo Tradicional Manual y Fragmentado (WhatsApp, Cuaderno Físico, Transferencias y OTAs Externas)", fill="#94a3b8", font=subtitle_font)

    # 4 Swimlanes
    lanes = [
        {"name": "1. TURISTA / HUÉSPED", "sub": "Canal móvil y mensajería", "color": "#0284c7", "y1": 95, "y2": 315},
        {"name": "2. CANALES DISPERSOS", "sub": "WhatsApp y OTAs internacionales", "color": "#d97706", "y1": 325, "y2": 535},
        {"name": "3. RECEPCIÓN / MOSTRADOR", "sub": "Cuaderno en papel y Excel local", "color": "#dc2626", "y1": 545, "y2": 825},
        {"name": "4. PROPIETARIO / BANCA", "sub": "Validación bancaria manual", "color": "#475569", "y1": 835, "y2": 1025}
    ]

    for lane in lanes:
        # Lane container
        draw.rectangle([(30, lane["y1"]), (width - 30, lane["y2"])], fill="#ffffff", outline="#e2e8f0", width=1)
        # Lane header bar
        draw.rectangle([(30, lane["y1"]), (260, lane["y2"])], fill=lane["color"])
        draw.text((45, lane["y1"] + 25), lane["name"], fill="#ffffff", font=header_font)
        draw.text((45, lane["y1"] + 50), lane["sub"], fill="#e0f2fe" if "0284c7" in lane["color"] else "#fef08a" if "d97706" in lane["color"] else "#fecaca" if "dc2626" in lane["color"] else "#cbd5e1", font=box_text_font)

    # Boxes Helper
    def draw_step_box(x, y, w, h, step_num, title, lines, alert_badge=None, ok=False):
        border_col = "#22c55e" if ok else "#ef4444" if alert_badge else "#cbd5e1"
        bg_col = "#f0fdf4" if ok else "#fef2f2" if alert_badge else "#ffffff"
        draw_rounded_rect(draw, [(x, y), (x + w, y + h)], 8, fill=bg_col, outline=border_col, width=2 if (alert_badge or ok) else 1)
        
        # Step tag
        tag_bg = "#16a34a" if ok else "#dc2626" if alert_badge else "#3b82f6"
        draw_rounded_rect(draw, [(x + 8, y + 8), (x + 36, y + 26)], 4, fill=tag_bg)
        draw.text((x + 13, y + 10), step_num, fill="#ffffff", font=badge_font)

        # Title
        draw.text((x + 44, y + 10), title, fill="#0f172a", font=box_title_font)

        # Text lines
        curr_y = y + 34
        for l in lines:
            draw.text((x + 12, curr_y), l, fill="#475569" if not alert_badge else "#991b1b", font=box_text_font)
            curr_y += 16

        # Alert Badge if any
        if alert_badge:
            bw = 140
            draw_rounded_rect(draw, [(x + w - bw - 8, y + h - 22), (x + w - 8, y + h - 6)], 4, fill="#fee2e2", outline="#ef4444")
            draw.text((x + w - bw - 2, y + h - 20), alert_badge, fill="#991b1b", font=badge_font)

    # Lane 1: Huésped
    draw_step_box(290, 120, 200, 80, "01", "Búsqueda Dispersa", ["Busca hoteles en redes,", "Google Maps o portales OTAs."])
    draw_step_box(530, 120, 210, 80, "02", "Contacto Inicial", ["Escribe por WhatsApp o llama", "preguntando por tarifas y cupos."])
    draw_step_box(780, 120, 210, 80, "06", "Transferencia Bancaria", ["Abre su banca móvil,", "realiza transferencia manual."])
    draw_step_box(1030, 120, 210, 80, "07", "Envío de Captura", ["Toma foto o captura de pantalla", "y la manda por chat de WhatsApp."], alert_badge="⚠️ FOTO ADULTERABLE")
    draw_step_box(1260, 140, 200, 140, "11", "Llegada al Hotel", ["Llega cansado a recepción.", "Entrega cédula física.", "Espera 15 minutos en mostrador."], alert_badge="⚠️ DEMORA EN COLA")

    # Lane 2: Canales Dispersos
    draw_step_box(290, 360, 220, 95, "03A", "OTAs Internacionales", ["OTAs intermediarias reciben reserva.", "Cobran comisiones del 18-20%."], alert_badge="❌ 18%-20% COMISIÓN")
    draw_step_box(530, 360, 220, 95, "03B", "Chat de WhatsApp", ["Mensajes se acumulan.", "Respuesta tardía si recepción", "está ocupada con clientes."], alert_badge="⚠️ TIEMPO DE RESPUESTA LENTO")
    draw_step_box(1030, 360, 210, 90, "08", "Recepción de Comprobante", ["Recepcionista recibe imagen.", "No puede verificar saldo", "desde su celular de trabajo."])

    # Lane 3: Recepción / Mostrador
    draw_step_box(290, 580, 230, 105, "04", "Revisión en Papel / Excel", ["Recepcionista busca en libreta", "física o Excel local para ver cupos.", "Alto riesgo de sobreventa."], alert_badge="⚠️ RIESGO SOBREVENTA")
    draw_step_box(550, 580, 220, 105, "05", "Cotización Manual", ["Calcula precios en calculadora.", "Errores con IVA 15%/8% o", "temporadas altas/bajas."], alert_badge="⚠️ ERROR DE TARIFA")
    draw_step_box(790, 680, 220, 110, "10", "Anotación con Lápiz", ["Anota datos con lápiz en libreta.", "Mensaje informal de chat:", "'Listo amigo, ya le guardé.'"], alert_badge="❌ SIN VOUCHER OFICIAL")
    draw_step_box(1040, 680, 220, 110, "12", "Ficha Manual de Entrada", ["Transcribe cédula y nombres a mano", "en libro o tarjeta de cartulina.", "Cobra saldo en efectivo o POS."])
    draw_step_box(1280, 680, 180, 110, "13", "Entrega de Llaves", ["Entrega llaves físicas.", "Fin del proceso manual."], ok=True)

    # Lane 4: Propietario / Banca
    draw_step_box(550, 865, 230, 110, "08B", "Consulta al Propietario", ["Recepcionista llama o escribe", "al dueño: '¿Revisa si cayó", "la transferencia de $60?'"], alert_badge="⚠️ TRIANGULACIÓN")
    draw_step_box(810, 865, 240, 110, "09", "Validación Bancaria", ["Dueño entra a banca móvil.", "Verifica si el dinero se acreditó.", "Si está ocupado, tarda horas."], alert_badge="⚠️ ESPERA DE HORAS")

    # Connectors
    draw_arrow(draw, (390, 200), (390, 360)) # 01 -> 03A
    draw_arrow(draw, (635, 200), (635, 360)) # 02 -> 03B
    draw_arrow(draw, (400, 455), (400, 580)) # 03A -> 04
    draw_arrow(draw, (640, 455), (640, 580)) # 03B -> 05
    draw_arrow(draw, (520, 630), (550, 630)) # 04 -> 05
    draw_arrow(draw, (770, 630), (885, 200)) # 05 -> 06 (sube a transferencia)
    draw_arrow(draw, (990, 160), (1030, 160)) # 06 -> 07
    draw_arrow(draw, (1135, 200), (1135, 360)) # 07 -> 08
    draw_arrow(draw, (1135, 450), (665, 865)) # 08 -> 08B
    draw_arrow(draw, (780, 920), (810, 920)) # 08B -> 09
    draw_arrow(draw, (930, 865), (900, 790)) # 09 -> 10 (sube a anotación con lápiz)
    draw_arrow(draw, (1010, 735), (1040, 735)) # 10 -> 12
    draw_arrow(draw, (1360, 280), (1360, 680)) # 11 -> 12
    draw_arrow(draw, (1260, 735), (1280, 735)) # 12 -> 13

    # Legend / Summary box
    draw_rounded_rect(draw, [(30, 980), (width - 30, 1035)], 6, fill="#f1f5f9", outline="#cbd5e1")
    draw.text((45, 995), "RESUMEN DE VULNERABILIDADES DEL AS-IS:", fill="#0f172a", font=box_title_font)
    draw.text((360, 996), "• Sobreventa por falta de sincronización   • Pérdida de 18-20% en comisiones OTAs   • Fricción y riesgo de comprobantes falsos   • Check-in de 15 min en mostrador", fill="#dc2626", font=box_text_font)

    img.save(output_path, "PNG", quality=95)
    print(f"Generated AS-IS: {output_path}")

def generate_to_be_diagram(output_path):
    width, height = 1500, 1050
    img = Image.new("RGB", (width, height), "#f8fafc")
    draw = ImageDraw.Draw(img)

    # Fonts
    title_font = get_font(26, bold=True)
    subtitle_font = get_font(15, bold=False)
    header_font = get_font(16, bold=True)
    box_title_font = get_font(13, bold=True)
    box_text_font = get_font(11, bold=False)
    badge_font = get_font(10, bold=True)

    # Main Header
    draw.rectangle([(0, 0), (width, 80)], fill="#064e3b")
    draw.text((40, 16), "DIAGRAMA DE PROCESO FUTURO (TO-BE) - SISTEMA HOTELERO MANTA", fill="#f8fafc", font=title_font)
    draw.text((40, 48), "Flujo Centralizado, Automatizado en Tiempo Real (React 19, PostgreSQL 16+, PayPhone, DeUna y Voucher QR)", fill="#a7f3d0", font=subtitle_font)

    # 4 Swimlanes
    lanes = [
        {"name": "1. TURISTA / HUÉSPED", "sub": "Portal Web Móvil / Desktop (React 19)", "color": "#0284c7", "y1": 95, "y2": 315},
        {"name": "2. MOTOR & BASE DE DATOS", "sub": "Servicios REST y PostgreSQL 16+ ACID", "color": "#0f766e", "y1": 325, "y2": 535},
        {"name": "3. PASARELAS DE PAGO", "sub": "PayPhone (Tarjetas) y DeUna (QR)", "color": "#d97706", "y1": 545, "y2": 765},
        {"name": "4. RECEPCIÓN / MOSTRADOR", "sub": "Panel Front Desk con Escáner QR", "color": "#16a34a", "y1": 775, "y2": 1025}
    ]

    for lane in lanes:
        draw.rectangle([(30, lane["y1"]), (width - 30, lane["y2"])], fill="#ffffff", outline="#e2e8f0", width=1)
        draw.rectangle([(30, lane["y1"]), (260, lane["y2"])], fill=lane["color"])
        draw.text((45, lane["y1"] + 25), lane["name"], fill="#ffffff", font=header_font)
        draw.text((45, lane["y1"] + 50), lane["sub"], fill="#e0f2fe" if "0284c7" in lane["color"] else "#ccfbf1" if "0f766e" in lane["color"] else "#fef08a" if "d97706" in lane["color"] else "#dcfce7", font=box_text_font)

    # Step Box Helper
    def draw_step_box(x, y, w, h, step_num, title, lines, success_badge=None):
        draw_rounded_rect(draw, [(x, y), (x + w, y + h)], 8, fill="#ffffff", outline="#059669" if success_badge else "#cbd5e1", width=2 if success_badge else 1)
        
        # Step tag
        draw_rounded_rect(draw, [(x + 8, y + 8), (x + 36, y + 26)], 4, fill="#059669")
        draw.text((x + 13, y + 10), step_num, fill="#ffffff", font=badge_font)

        # Title
        draw.text((x + 44, y + 10), title, fill="#0f172a", font=box_title_font)

        # Text lines
        curr_y = y + 34
        for l in lines:
            draw.text((x + 12, curr_y), l, fill="#334155", font=box_text_font)
            curr_y += 16

        # Success Badge if any
        if success_badge:
            bw = 140
            draw_rounded_rect(draw, [(x + w - bw - 8, y + h - 22), (x + w - 8, y + h - 6)], 4, fill="#ecfdf5", outline="#10b981")
            draw.text((x + w - bw - 2, y + h - 20), success_badge, fill="#065f46", font=badge_font)

    # Lane 1: Huésped
    draw_step_box(290, 120, 210, 80, "01", "Búsqueda y Cotización", ["Ingresa a la plataforma.", "Selecciona fechas y aforo."], success_badge="⚡ RESPUESTA < 1.0s")
    draw_step_box(530, 120, 210, 80, "02", "Selección y Extras", ["Catálogo HD y amenidades.", "Rate Plans y servicios extra."])
    draw_step_box(770, 120, 210, 80, "03", "Checkout Express", ["Google OAuth o reserva como", "invitado (Guest Checkout)."], success_badge="✓ CERO ABANDONO")
    draw_step_box(1010, 120, 210, 80, "07", "Recepción de Voucher", ["Descarga PDF con código QR", "y token criptográfico."], success_badge="🔒 VOUCHER QR")
    draw_step_box(1250, 120, 210, 100, "10", "Check-in Express", ["Llega al hotel en Manta.", "Muestra código QR desde móvil.", "Recibe llaves en 1 minuto."], success_badge="⚡ CHECK-IN < 1 MIN")

    # Lane 2: Motor Central & Base de Datos
    draw_step_box(290, 355, 210, 100, "01B", "Cálculo Transparente", ["PostgreSQL consulta cupos.", "Aplica IVA 15%/8% y 10%", "de servicio automáticamente."])
    draw_step_box(530, 355, 210, 100, "04", "Orden de Cobro", ["Genera orden tokenizada.", "Conecta con pasarelas locales."])
    draw_step_box(770, 355, 210, 100, "06", "Control Anti-Sobreventa", ["Transacción ACID atómica.", "Descuenta cupo en PostgreSQL.", "Notifica vía Webhook."], success_badge="🛡️ SIN SOBREVENTAS")
    draw_step_box(1010, 355, 210, 100, "08", "Alerta en Tiempo Real", ["Envía reserva a bandeja", "de entrada de recepción.", "Campana y notificación push."])

    # Lane 3: Pasarelas Locales
    draw_step_box(530, 575, 210, 100, "05A", "PayPhone Ecuador", ["Cobro directo en USD con", "tarjeta de crédito o débito.", "Seguridad 3D Secure / PCI."], success_badge="💳 ACREDITACIÓN INSTANTÁNEA")
    draw_step_box(770, 575, 210, 100, "05B", "DeUna (Banco Pichincha)", ["Escaneo directo de código QR", "o débito de cuenta a cuenta.", "Confirmación en 2 segundos."], success_badge="📱 QR DEUNA DIRECTO")

    # Lane 4: Recepción / Mostrador
    draw_step_box(770, 810, 220, 110, "09", "Bandeja de Entrada", ["Recepcionista ve reserva en vivo.", "Habitación asignada en sistema.", "Datos del huésped ya cargados."], success_badge="📋 REGISTRO DIGITAL")
    draw_step_box(1020, 810, 210, 110, "11", "Escaneo QR en 1 Clic", ["Lector QR de recepción abre", "ficha de estancia al instante.", "Sin papeles ni transcripción."])
    draw_step_box(1260, 810, 200, 110, "12", "Entrega de Llaves", ["Asignación de unidad física.", "Huésped alojado.", "Estado pasa a 'OCUPADA'."], success_badge="✓ HABITACIÓN OCUPADA")

    # Connectors
    draw_arrow(draw, (395, 200), (395, 355)) # 01 -> 01B
    draw_arrow(draw, (500, 405), (530, 160)) # 01B -> 02
    draw_arrow(draw, (740, 160), (770, 160)) # 02 -> 03
    draw_arrow(draw, (875, 200), (635, 355)) # 03 -> 04
    draw_arrow(draw, (635, 455), (635, 575)) # 04 -> 05A
    draw_arrow(draw, (740, 625), (770, 625)) # 05A <-> 05B
    draw_arrow(draw, (875, 575), (875, 455)) # 05B -> 06
    draw_arrow(draw, (980, 405), (1010, 160)) # 06 -> 07
    draw_arrow(draw, (875, 405), (1010, 405)) # 06 -> 08
    draw_arrow(draw, (1115, 455), (880, 810)) # 08 -> 09
    draw_arrow(draw, (1355, 220), (1125, 810)) # 10 -> 11
    draw_arrow(draw, (1230, 865), (1260, 865)) # 11 -> 12

    # Legend / Summary box
    draw_rounded_rect(draw, [(30, 970), (width - 30, 1030)], 6, fill="#f0fdf4", outline="#86efac")
    draw.text((45, 985), "BENEFICIOS CLAVE DEL SISTEMA TO-BE:", fill="#065f46", font=box_title_font)
    draw.text((360, 986), "• Cero sobreventa con bloqueo atómico ACID   • 100% margen hotelero (0% comisiones abusivas)   • Cobro digital seguro e instantáneo   • Check-in express en menos de 1 minuto", fill="#047857", font=box_text_font)

    img.save(output_path, "PNG", quality=95)
    print(f"Generated TO-BE: {output_path}")

if __name__ == "__main__":
    out_dir_1 = r"c:\Users\leneker\OneDrive\Neil\INFORME DE NECESIDAD"
    out_dir_2 = r"C:\Users\leneker\.gemini\antigravity\brain\6ad66f3a-7e97-4564-9256-de776cac1fb5"
    
    as_is_1 = os.path.join(out_dir_1, "diagrama_as_is.png")
    to_be_1 = os.path.join(out_dir_1, "diagrama_to_be.png")
    
    generate_as_is_diagram(as_is_1)
    generate_to_be_diagram(to_be_1)
    
    shutil.copy(as_is_1, os.path.join(out_dir_2, "diagrama_as_is.png"))
    shutil.copy(to_be_1, os.path.join(out_dir_2, "diagrama_to_be.png"))
    print("All diagrams generated and copied to artifact directory!")

