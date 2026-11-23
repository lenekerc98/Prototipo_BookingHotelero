# CRONOGRAMA DE DESARROLLO E IMPLEMENTACIÓN (4 MESES / 16 SEMANAS)
## Sistema de Reservas Hoteleras del Cantón Manta — AlojaManta

**Stack productivo definido:** Dominio Propio (HTTPS/TLS 1.3) + Frontend React/Vite (Vercel/Render) + Backend Python (FastAPI en Render) + Supabase (PostgreSQL 16+, RLS y Storage)  
**Modelo financiero:** Cobro 100 % directo a los métodos propios configurados por cada hotel (`hotel_metodo_pago`, sin retención de fondos ni tarjeta virtual VCC) + Facturación mensual B2B (`liquidacion_mensual_hotel`)  
**Sincronización:** 100 % alineado 1-a-1 con `12.Cronograma_AlojaManta_4_Meses.xlsx` y `12.Plan_Implementacion_Siguiente_Fase_AlojaManta.docx` (23 actividades EDT `1.1–4.6`, 4 hitos `H1–H4`, 80 días hábiles, 968 horas de equipo)

---

### 1. RESUMEN GENERAL POR MES (SIN FECHAS DE CALENDARIO)

| Mes | Semanas | Fases / EDT Excel | Fase del Cronograma | Entregable Principal del Mes |
| :-: | :-: | :-: | :--- | :--- |
| **Mes 1** | Semanas 1 – 4 | Fases 1–2 (`1.1–1.8`) | **Infraestructura Cloud, Supabase PostgreSQL, Seguridad RBAC y Catastro Oficial** | Ambientes Vercel/Render + Python FastAPI + Supabase (`8.schema_database_alojamanta_postgresql.sql`: 27 tablas, 345 cols, 46 FKs), auth Argon2id/JWT (sin Google OAuth), RBAC y CRUD de 111 empresas RUC y 116 hoteles. |
| **Mes 2** | Semanas 5 – 8 | Fases 3–4 (`2.1–2.7`) | **Motor de Disponibilidad ACID, Portal de Reservas y Operación Hotelera** | Motor anti-sobreventa (`SELECT ... FOR UPDATE` en Supabase), motor tributario (IVA 15 %/8 %, 10 % servicio, tasa GAD USD 2.50), Portal Público estilo OTA, Voucher PDF 1 hoja (`RES-XXXXX` + PIN) y Consola de Recepción. |
| **Mes 3** | Semanas 9 – 12 | Fases 5–6 (`3.1–3.6`) | **Pagos Directos por Hotel, Facturación Mensual B2B y Mensajería Interna** | Configuración de métodos propios por hotel (`hotel_metodo_pago` AES-256), WebCheckout directo + Webhooks HMAC por hotel, Transferencias directas a la cuenta del hotel, Pago en recepción, Facturación mensual B2B (`liquidacion_mensual_hotel`, sin retención) y Mensajería en 2 canales. |
| **Mes 4** | Semanas 13 – 16 | Fases 7–8 (`4.1–4.6`) | **Analítica BI, Seguridad OWASP, Piloto UAT y Producción (Go-Live)** | Dashboards BI sobre las 6 vistas SQL (`ADR`, `ALOS`, 7 Parroquias, Demografía, Liquidaciones), auditoría forense OWASP/LOPDP, pruebas de concurrencia y E2E Playwright, piloto controlado UAT con hoteles de Manta y despliegue productivo bajo dominio propio HTTPS. |

---

### 2. DIAGRAMA DE GANTT / MAPA VISUAL DE 16 SEMANAS (S1 – S16)

| Fase / EDT | Bloque de Trabajo | S1 | S2 | S3 | S4 | S5 | S6 | S7 | S8 | S9 | S10 | S11 | S12 | S13 | S14 | S15 | S16 |
| :-: | :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| **F1 (1.1–1.4)** | Cloud (Vercel/Render/Supabase), SQL 27 tablas y Auth Argon2id/JWT | ██ | ██ | | | | | | | | | | | | | | |
| **F2 (1.5–1.8)** | RBAC (6 roles), API Empresas RUC 1:N / Hoteles / Galería → **H1** | | | ██ | ██ | | | | | | | | | | | | |
| **F3 (2.1–2.3)** | Cupos diarios, Stop-Sell, Reserva ACID e Impuestos en servidor | | | | | ██ | ██ | | | | | | | | | | |
| **F4 (2.4–2.7)** | Portal Público estilo OTA, Mapa, Voucher PDF y Recepción → **H2** | | | | | | | ██ | ██ | | | | | | | | |
| **F5 (3.1–3.3)** | `hotel_metodo_pago`, WebCheckout directo, Transferencias y Recepción | | | | | | | | | ██ | ██ | | | | | | |
| **F6 (3.4–3.6)** | Convenios y Facturación B2B + Mensajería 2 canales y Correos → **H3** | | | | | | | | | | | ██ | ██ | | | | |
| **F7 (4.1–4.3)** | API y Dashboards BI (6 vistas), OWASP/LOPDP y Pruebas de Carga | | | | | | | | | | | | | ██ | ██ | | |
| **F8 (4.4–4.6)** | Playwright E2E, Piloto UAT Hoteles, Go-Live HTTPS e Hypercare → **H4** | | | | | | | | | | | | | | | ██ | ██ |

---

### 3. HITOS DE CONTROL Y ENTREGABLES DE CIERRE POR MES

| Código | Hito de Control | Momento de Evaluación | Criterio de Aceptación |
| :-: | :--- | :-: | :--- |
| **H1** | **Supabase, RBAC y Catastro de 111 Empresas y 116 Hoteles Operativo** | Fin del **Mes 1** (Semana 4 · Día 20) | 27 tablas (345 cols, 46 FKs, RLS), auth Argon2id/JWT (sin Google OAuth), RBAC de 6 roles y CRUD de las 111 empresas (RUC) y 116 hoteles funcionando extremo a extremo. |
| **H2** | **Motor de Reservas Anti-Sobreventa y Operación Hotelera Completados** | Fin del **Mes 2** (Semana 8 · Día 40) | Portal de huéspedes estilo OTA creando reservas ACID sin sobreventa, Voucher PDF en 1 hoja (`RES-XXXXX` + PIN) y Recepción operando Check-in/Check-out. |
| **H3** | **Pagos Directos por Hotel, Facturación B2B y Mensajería Operativos** | Fin del **Mes 3** (Semana 12 · Día 60) | Métodos propios por hotel (`hotel_metodo_pago`, sin retención ni VCC), cobro directo, facturación mensual B2B (`liquidacion_mensual_hotel`) y chat interno en 2 canales activos. |
| **H4** | **Plataforma AlojaManta en Producción y Proyecto Cerrado (Go-Live)** | Fin del **Mes 4** (Semana 16 · Día 80) | Reportes BI (6 vistas) verificados, pruebas Playwright E2E y de carga superadas, piloto UAT aprobado y plataforma en vivo bajo dominio propio HTTPS con backups diarios en Supabase. |
