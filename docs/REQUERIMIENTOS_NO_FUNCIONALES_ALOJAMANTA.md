# REQUERIMIENTOS NO FUNCIONALES — ALOJAMANTA (`RNF-01` a `RNF-10`)
## Especificación en Formato FRPB-DAS alineada al Stack Productivo (Dominio Propio + Vercel/Render + Python FastAPI + Supabase PostgreSQL 16+)

---

### RNF-01 — Rendimiento en consultas y cotizaciones dinámicas
- **Tipo:** No Funcional - Rendimiento
- **Texto:** La consulta de disponibilidad, filtrado del catálogo de los 116 establecimientos reales de Manta y cálculo del desglose tributario en el Backend Python (FastAPI) sobre Supabase PostgreSQL debe responder en menos de 1,0 segundo bajo condiciones estándar de conectividad.
- **Detalles de requisitos y restricciones:** Se apoyará en índices B-Tree sobre hotel(id_parroquia, estado_hotel), cupo_diario_habitacion y Connection Pooler (Supavisor) de Supabase.
- **Prioridad:** Alta

### RNF-02 — Concurrencia en temporadas altas y feriados turísticos
- **Tipo:** No Funcional - Escalabilidad
- **Texto:** La arquitectura cloud (Frontend en CDN de Vercel/Render + API asíncrona Python FastAPI con Uvicorn/Gunicorn en Render + Supabase PostgreSQL 16+) debe soportar al menos 150 usuarios concurrentes realizando búsquedas y reservas simultáneas durante feriados nacionales de alta demanda en Manta sin degradación crítica.
- **Detalles de requisitos y restricciones:** El uso de endpoints asíncronos (asyncpg) y pool de conexiones administrado evita saturación de sockets en picos de tráfico.
- **Prioridad:** Alta

### RNF-03 — Latencia en generación del Voucher Oficial PDF en 1 hoja
- **Tipo:** No Funcional - Rendimiento
- **Texto:** La confirmación de la reserva y generación del Voucher Oficial descargable e imprimible en PDF optimizado en una sola página (@media print, con código RES-XXXXX y PIN de seguridad) debe completarse en menos de 2 segundos.
- **Detalles de requisitos y restricciones:** El comprobante no incluye códigos QR ni depende de servicios tributarios externos; se renderiza directamente tras confirmar la transacción.
- **Prioridad:** Alta

### RNF-04 — Usabilidad y eficiencia operativa en recepción y administración
- **Tipo:** No Funcional - Usabilidad
- **Texto:** La consola administrativa y el panel operativo para hoteles deben mantener una barra lateral fija (siempre visible con el perfil activo, idioma, tema y cierre de sesión) y permitir validar reservas por código RES-XXXXX, gestionar cupos (Stop-Sell) y atender mensajes de huéspedes en un máximo de 3 clics.
- **Detalles de requisitos y restricciones:** El selector multi-hotel en la barra lateral permite alternar entre propiedades asignadas sin volver a iniciar sesión.
- **Prioridad:** Alta

### RNF-05 — Diseño responsivo multidispositivo (Mobile-First) e internacionalización
- **Tipo:** No Funcional - Usabilidad y Accesibilidad
- **Texto:** Toda la interfaz pública (buscador, mapa interactivo de Manta, checkout, voucher PDF y chat Messenger) y los paneles administrativos deben adaptarse fluidamente a teléfonos móviles (360px+), tabletas y escritorios sin desbordamiento horizontal, con conmutador bilingüe completo (Español / Inglés) y tema visual Claro / Oscuro.
- **Detalles de requisitos y restricciones:** Diccionario i18n verificado con 1.765 claves bilingües y 0 cadenas faltantes.
- **Prioridad:** Alta

### RNF-06 — Seguridad criptográfica en comunicaciones, dominio propio y credenciales
- **Tipo:** No Funcional - Seguridad
- **Texto:** Todas las comunicaciones entre el dominio propio (alojamanta.ec → Vercel/Render y api.alojamanta.ec → Render) y Supabase deben viajar cifradas bajo protocolo HTTPS / TLS 1.3. Las contraseñas de usuarios se almacenan exclusivamente con hash irreversible Argon2id, aplicando control de intentos fallidos, bloqueo temporal y cookies HttpOnly; Secure.
- **Detalles de requisitos y restricciones:** Validación estricta de esquemas de entrada mediante Pydantic v2 en Python FastAPI y cabeceras CORS restringidas únicamente al dominio oficial.
- **Prioridad:** Crítica

### RNF-07 — Cumplimiento PCI-DSS SAQ-A e idempotencia en pagos digitales
- **Tipo:** No Funcional - Seguridad Financiera
- **Texto:** El sistema nunca debe almacenar números completos de tarjeta (PAN) ni códigos CVV de huéspedes. Todo cobro con tarjeta o billetera local se procesa mediante pasarelas externas certificadas (Hosted Checkout), validando las confirmaciones vía webhooks firmados con HMAC-SHA256 y clave única idempotency_key en pago_pasarela.
- **Detalles de requisitos y restricciones:** Los comprobantes de transferencia bancaria se guardan en un bucket privado de Supabase Storage accesible solo mediante URLs firmadas temporales.
- **Prioridad:** Crítica

### RNF-08 — Protección de datos personales (LOPDP Ecuador) y trazabilidad forense
- **Tipo:** No Funcional - Cumplimiento Normativo
- **Texto:** Cumplimiento de la Ley Orgánica de Protección de Datos Personales mediante consentimiento explícito registrado por huésped, minimización de datos, separación fiscal de empresa_propietaria (111 RUCs reales sin datos ficticios) y registro inmutable de inicios de sesión, cambios críticos y revelaciones de VCC en bitacora_auditoria y log_errores_sistema.
- **Detalles de requisitos y restricciones:** Cada acción administrativa graba usuario, rol, módulo, tabla afectada, registro e IP de origen.
- **Prioridad:** Crítica

### RNF-09 — Integridad transaccional ACID y prevención absoluta de sobreventa (Zero Overbooking)
- **Tipo:** No Funcional - Confiabilidad e Integridad
- **Texto:** El descuento de cupos web en cupo_diario_habitacion debe ejecutarse dentro de transacciones atómicas ACID en Supabase PostgreSQL 16+ con bloqueo pesimista (SELECT ... FOR UPDATE) por cada noche del rango [fecha_check_in, fecha_check_out), garantizando cero sobreventas ante reservas concurrentes sobre el último cupo disponible.
- **Detalles de requisitos y restricciones:** Si una sola noche carece de disponibilidad o tiene parada_de_ventas = TRUE, la transacción completa se revierte (ROLLBACK).
- **Prioridad:** Crítica

### RNF-10 — Aislamiento Multi-Tenant (RLS), disponibilidad y respaldos en Supabase
- **Tipo:** No Funcional - Disponibilidad y Seguridad
- **Texto:** Aislamiento estricto por establecimiento mediante usuario_hotel_acceso y políticas Row-Level Security (RLS) en Supabase PostgreSQL para impedir que un hotel consulte o modifique datos de otro. La infraestructura gestionada (Vercel + Render + Supabase) debe mantener una meta de disponibilidad mínima del 99,5 % anual con respaldos automáticos diarios de base de datos.
- **Detalles de requisitos y restricciones:** Incluye despliegue continuo automatizado desde la rama main de GitHub y monitoreo de salud de endpoints (/health).
- **Prioridad:** Alta
