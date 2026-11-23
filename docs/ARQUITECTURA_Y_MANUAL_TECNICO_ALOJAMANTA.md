# DOCUMENTO DE ARQUITECTURA DEL SISTEMA Y MANUAL TÉCNICO — ALOJAMANTA
## Arquitectura Cloud (Dominio Propio + Vercel/Render + Python FastAPI + Supabase PostgreSQL 16+), Metodología de Pagos y Guía Técnica del Prototipo y Base de Datos

---

### 1. FICHA TÉCNICA Y JUSTIFICACIÓN DEL ALCANCE DEL MANUAL TÉCNICO

| Atributo | Especificación Oficial |
| :--- | :--- |
| **Nombre del Sistema** | **AlojaManta** — Plataforma Centralizada de Reservas Hoteleras, Gestión Operativa y Analítica Turística del Cantón Manta (CUP: `91880000.0000.390820`) |
| **Entregables que Cubre** | **Punto 2:** Documento de Arquitectura del Sistema  ·  **Punto 9:** Manual Técnico (Prototipo Ejecutable, Base de Datos Inicial y Arquitectura Objetivo) |
| **Stack Productivo Definido** | **Dominio Propio (HTTPS/TLS 1.3)** + **Frontend React/TypeScript en Vercel o Render** + **Backend Python 3.12+ (FastAPI en Render)** + **Supabase (PostgreSQL 16+ y Storage)** |
| **Estándares de Referencia** | ISO/IEC/IEEE 12207, IEEE 1016, ISO/IEC 25010, OWASP ASVS v4.0, PCI-DSS SAQ-A y LOPDP Ecuador |
| **Catastro Oficial Integrado** | **27 tablas**, **351 columnas**, **45 FKs**, **6 vistas BI**, **7 parroquias**, **111 empresas (`id_empresa` `1..111`)**, **116 hoteles reales (`id_hotel` `1..116`)** y **348 tipos de habitación** (0 % datos ficticios) |

> **Nota de Alcance Metodológico (Justificación del Manual Técnico en Fase de Diseño y Prototipo):** Conforme al ciclo de vida ISO/IEC/IEEE 12207, dado que la etapa actual corresponde a Diseño Arquitectónico, Modelado de Base de Datos y Prototipo Funcional Navegable (sin backend productivo desplegado aún), este Manual Técnico documenta de forma verificable todos los componentes técnicos existentes y ejecutables hoy (instalación, estructura de código, compilación y pruebas del prototipo React/Vite, más el despliegue del script SQL maestro en Supabase/PostgreSQL) junto con la arquitectura prescriptiva del sistema en Python + Supabase + Vercel/Render. El *Runbook* operativo de servidores en producción se complementa formalmente al concluir el Mes 4 del cronograma de implementación.

---

### 2. ARQUITECTURA CLOUD EN PRODUCCIÓN (6 CAPAS)

El sistema productivo de **AlojaManta** adopta una arquitectura cloud desacoplada que elimina la administración manual de servidores físicos y garantiza seguridad, escalabilidad en feriados turísticos y cero sobreventas (*ACID*).

![Diagrama de Arquitectura en Producción AlojaManta](diagrama_arquitectura_alojamanta.png)

#### 2.1. Stack Tecnológico, Proveedores y Dominio Propio

| Componente | Tecnología / Proveedor Definido | Responsabilidad en Producción |
| :--- | :--- | :--- |
| **Dominio Propio y DNS/SSL** | Compra de dominio personalizado (ej. `alojamanta.ec` o `alojamanta.com`) + DNS gestionado (Cloudflare / Registrador) | Enruta `alojamanta.ec` / `www` hacia el Frontend (Vercel/Render) y `api.alojamanta.ec` hacia el Backend Python (Render), con certificados SSL/TLS 1.3 automáticos y cabeceras de seguridad HTTPS. |
| **Capa 1 · Frontend Web** | **Vercel** *(CDN global)* o **Render Static Site** · React 19, TypeScript 5, Vite 8, Tailwind CSS v4, Leaflet | Despliegue continuo (CI/CD) al hacer `push` a `main` en GitHub. Ejecuta el Portal Público de Huéspedes, el Panel Operativo para Hoteles y la Consola de Superadministración. |
| **Capas 2 y 3 · Backend API** | **Python 3.12+ con FastAPI** + Pydantic v2 + SQLAlchemy 2 / `asyncpg` + Uvicorn/Gunicorn en **Render** | API REST documentada (OpenAPI/Swagger), autenticación Argon2id + JWT/Cookies `HttpOnly`, guardias RBAC (6 roles, 12 permisos), motor ACID anti-sobreventa, cálculo tributario, pagos/liquidaciones B2B y mensajería. |
| **Capas 5 y 6 · Base de Datos** | **Supabase (PostgreSQL 16+ gestionado)** | Ejecuta `schema_database_alojamanta_postgresql.sql` (27 tablas y 6 vistas BI), con **Connection Pooler (Supavisor)**, políticas **Row-Level Security (RLS)** multi-hotel y respaldos automáticos diarios. |
| **Almacenamiento de Archivos** | **Supabase Storage** (compatible con S3) | Bucket público para fotos optimizadas de hoteles/habitaciones y bucket privado (URLs firmadas temporales) para comprobantes de transferencia bancaria. |
| **Capa 4 · Integraciones** | Pasarelas locales (Datafast / Kushki / PayPhone / DeUna), Resend/SMTP, WhatsApp y Mapas Leaflet | Cobros digitales PCI-DSS SAQ-A con webhooks `HMAC-SHA256`, notificaciones y cartografía de Manta. |

#### 2.2. Estimación Referencial de Infraestructura Cloud (Arranque Productivo)

| Servicio | Plan Inicial Sugerido | Costo Estimado Referencial |
| :--- | :--- | :--- |
| **Dominio propio (`.com` / `.ec`)** | Registro anual (`alojamanta.com` / `alojamanta.ec`) | ~USD 12 – USD 45 / año |
| **Frontend (Vercel o Render Static)** | Plan Hobby / Pro con dominio personalizado y SSL automático | USD 0 – USD 20 / mes |
| **Backend Python FastAPI (Render)** | Render Web Service Starter / Standard (siempre activo, sin *cold start*) | USD 7 – USD 25 / mes |
| **Supabase (PostgreSQL + Storage)** | Plan Free (pruebas/piloto) → Plan Pro (producción con backups diarios) | USD 0 (piloto) → USD 25 / mes (producción) |

---

### 3. ARQUITECTURA INTERNA DEL BACKEND EN PYTHON (FASTAPI) Y SEGURIDAD

El backend en Python se organiza en módulos de dominio desacoplados (`app/modules/`):

- **`auth` y `rbac`:** Contraseñas con hash **Argon2id**, tokens JWT con cookies `HttpOnly; Secure; SameSite=Lax`, control de intentos fallidos y dependencias FastAPI (`Depends(require_permission(...))`) para los 6 roles (`SUPERADMIN`, `ADMIN_HOTEL`, `REVENUE_MANAGER`, `RECEPCIONISTA`, `AUDITOR_CONTABLE`, `HUESPED`) y los 12 permisos de `rol_permiso`.
- **`catalog`:** Gestión normalizada `1:N` de `empresa_propietaria` (búsqueda y validación por RUC de 13 dígitos) y `hotel` (116 establecimientos reales).
- **`availability_booking`:** Transacciones atómicas ACID en Supabase PostgreSQL mediante `SELECT ... FOR UPDATE` sobre `cupo_diario_habitacion` noche a noche en el intervalo `[fecha_check_in, fecha_check_out)`, garantizando cero sobreventas (*zero overbooking*).
- **`pricing_tax`:** Cálculo verificado en servidor del Subtotal, IVA dinámico (`15 %` ordinario u `8 %` en feriado turístico desde `parametro_sistema`), Servicio Turístico del `10 %` (cuando `aplica_servicio_10 = TRUE`) y Tasa Municipal de Pernoctación GAD Manta (`USD 2.50/noche`).
- **`payments_b2b`:** Registro idempotente en `pago_pasarela`, verificación de firma `HMAC-SHA256` en webhooks, emisión de `tarjeta_virtual_vcc` y cortes mensuales en `liquidacion_mensual_hotel`.
- **`messaging`:** Gestión de `conversacion_mensajeria` y `mensaje_chat` en sus 2 canales: **Canal A (`RESERVA_HOTEL`)** habilitado solo con reserva activa (consultas a Recepción, alerta prioritaria de *Inconveniente en el Hospedaje* al Admin del Hotel y escalamiento en 1 clic a Superadmin; solo lectura al cancelar) y **Canal B (`SOPORTE_PLATAFORMA`)** con Superadministración.
- **`analytics` y `audit`:** Lectura sobre las 6 vistas BI (`vista_analitica_*`) y registro inmutable en `bitacora_auditoria` y `log_errores_sistema`.

---

### 4. METODOLOGÍA DE PAGOS B2C, ESQUEMAS COMERCIALES B2B Y COMPROBANTES

| Modalidad / Esquema | Funcionamiento Técnico y Regla de Negocio |
| :--- | :--- |
| **Cobro al Huésped (B2C)** | 1) **Pasarela Digital (*Hosted Checkout*):** Tarjetas Visa/Mastercard (Datafast / Kushki / PlacetoPay), PayPhone y DeUna sin almacenar PAN ni CVV; confirmación vía webhook firmado `HMAC-SHA256` e `idempotency_key`.<br>2) **Transferencia Bancaria:** Comprobante subido a bucket privado en **Supabase Storage** y validado en recepción.<br>3) **Pago en Recepción:** Registro presencial completo en mostrador (efectivo o POS del hotel). |
| **Liquidación al Hotel (B2B)** | Configurable por establecimiento en `hotel.modelo_cobro_plataforma`: **`CONVENIO_SIN_COBRO` (0 %)**, **`COMISION_POR_RESERVA` (%)**, **`MENSUAL_POR_HABITACION`** o **`HIBRIDO`** (`liquidacion_mensual_hotel`). Para cobros digitales, emisión de **Tarjeta Virtual B2B (`tarjeta_virtual_vcc`)** por el monto neto del hotel para cobro en POS físico Datafast/Medianet con auditoría obligatoria. |
| **Vouchers y Facturación** | **AlojaManta no emite ni valida facturas SRI.** Emite al instante el **Voucher Oficial PDF en 1 hoja** (`RES-XXXXX` + `PIN`). Cada hotel entrega directamente al huésped su factura comercial desde su propio sistema y anota la referencia en recepción. |

---

### 5. MODELO DE BASE DE DATOS EN SUPABASE POSTGRESQL 16+ (27 TABLAS Y 6 VISTAS BI)

![Diagrama Entidad-Relación AlojaManta (27 Tablas)](diagrama_er_alojamanta_27_tablas.png)

| Dominio | Tablas Exactas en `schema_database_alojamanta_postgresql.sql` | Propósito |
| :--- | :--- | :--- |
| **1. Catálogos y Parámetros (4)** | `parroquia_manta` (7), `tipo_alojamiento`, `categoria_hotel`, `parametro_sistema` | 7 parroquias oficiales de Manta, modalidades, estrellas y parámetros globales (IVA 15 %/8 %, tasa GAD). |
| **2. Seguridad RBAC (4)** | `rol` (6), `permiso` (12), `rol_permiso`, `usuario` | Identidad Argon2id, 6 roles jerárquicos y 12 permisos granulares. |
| **3. Empresas y Hoteles (3)** | `empresa_propietaria` (`id_empresa` `1..111`), `hotel` (`id_hotel` `1..116`), `usuario_hotel_acceso` | 111 empresas reales por RUC operando 116 hoteles reales (relación `1:N`, 0 % datos ficticios) y acceso multi-hotel. |
| **4. Inventario y Tarifas (4)** | `tipo_habitacion` (348), `cupo_diario_habitacion`, `temporada` (348), `plan_tarifa` (348) | Ofertas de habitación, control diario ACID con *Stop-Sell*, temporadas y planes tarifarios. |
| **5. Huéspedes y Reservas (5)** | `huesped`, `reserva`, `reserva_detalle_item`, `reserva_servicio_adicional`, `comentario_calificacion` | Titular con consentimiento LOPDP, reservas (`RES-XXXXX`), extras y reseñas verificadas. |
| **6. Pagos y Liquidación (3)** | `pago_pasarela`, `tarjeta_virtual_vcc`, `liquidacion_mensual_hotel` | Pagos idempotentes, Tarjetas Virtuales B2B para POS y liquidaciones mensuales. |
| **7. Auditoría y Errores (2)** | `bitacora_auditoria`, `log_errores_sistema` | Trazabilidad forense inmutable de accesos/cambios y registro de fallos. |
| **8. Mensajería y Soporte (2)** | `conversacion_mensajeria`, `mensaje_chat` | Canal Reserva (con alerta y escalamiento) y Canal Soporte de Plataforma. |
| **9. Vistas Analíticas BI (6)** | `vista_analitica_kpis_hotel`, `vista_analitica_demografia_turistas`, `vista_analitica_demanda_parroquias_manta`, `vista_analitica_liquidacion_pagos_hotel`, `vista_analitica_auditoria_y_errores`, `vista_analitica_desempeno_usuarios` | ADR, ALOS, Lead Time, demanda por las 7 parroquias, demografía, liquidaciones y auditoría. |

---

### 6. MANUAL TÉCNICO DEL PROTOTIPO EJECUTABLE Y DESPLIEGUE DE LA BASE DE DATOS

#### 6.1. Requisitos de Software para Ejecución Local y Despliegue de BD

| Componente | Requisito Técnico Verificado |
| :--- | :--- |
| **Sistema Operativo Local** | Windows 10/11 (64 bits), macOS 13+ o Linux (Ubuntu/Debian) |
| **Node.js y npm (Prototipo)** | **Node.js v22 LTS** (`>= 22.12.0 < 23`, definido en `package.json`) y **npm v10.x** |
| **Base de Datos (Nube o Local)** | Cuenta en **Supabase** (PostgreSQL 16+) o instalación local de **PostgreSQL 16+** |
| **Navegador Web** | Google Chrome 120+, Microsoft Edge 120+, Firefox 120+ o Safari 17+ |

#### 6.2. Estructura Técnica del Código Fuente del Prototipo (`src/`)

| Ruta en el Repositorio / ZIP | Responsabilidad Técnica |
| :--- | :--- |
| `src/main.tsx` e `index.html` | Punto de entrada de React 19, montaje del DOM y carga de estilos globales (`src/index.css`). |
| `src/GuestPage.tsx` | Portal Público de Huéspedes: buscador multicriterio, mapa interactivo (`MantaMapModal.tsx`), checkout en 3 pasos, desglose fiscal y Voucher PDF (`@media print` en 1 hoja). |
| `src/App.tsx` | Consola Administrativa (Superadmin) y Panel para Hoteles (PMS): barra lateral fija, conmutador global IVA `15 % / 8 %`, CRUD de los 116 hoteles con autocompletado inteligente por RUC de las 111 empresas propietarias y gestión RBAC. |
| `src/AuthPage.tsx` | Autenticación multi-rol de demostración (Huésped, Superadmin, Admin Hotel, Revenue, Recepcionista y Auditor). |
| `src/mantaHotels.ts` | Catálogo tipado con los **116 establecimientos reales de Manta** y **348 ofertas de habitación** (cruce real Catastro 2025–2026). |
| `src/features/reservations/` | Lógica operativa de reservas, disponibilidad, recepción y estados (`OperationsViews.tsx`, `operations.ts`, `types.ts`). |
| `src/features/messaging/` | Centro de Mensajería estilo Messenger (`messagingStore.ts` y `MessagingComponents.tsx`) con separación de Canal Reserva y Canal Soporte. |
| `src/i18n.ts` | Diccionario bilingüe (`ES` / `EN`) con **1.765 claves verificadas**. |
| `vite.config.ts` y `.figma/make/site.json` | Configuración del empaquetador Vite 8 (puerto local `8443` y ruta base para despliegue). |
| `tests/` y `vitest.config.ts` / `playwright.config.ts` | Suite de pruebas unitarias (Vitest) y End-to-End (Playwright). |

#### 6.3. Guía Paso a Paso: Instalación y Ejecución del Prototipo

```powershell
# 1. Descomprimir el ZIP del código fuente o clonar desde GitHub:
git clone https://github.com/lenekerc98/Prototipo_BookingHotelero.git
cd Prototipo_BookingHotelero

# 2. Instalar las dependencias exactas definidas en package-lock.json
npm install

# 3. Iniciar el servidor de desarrollo local (abre en http://127.0.0.1:8443)
npm run dev

# 4. Verificación técnica, pruebas unitarias y compilación optimizada (carpeta dist/)
npm run typecheck
npm test
npm run build
```

#### 6.4. Guía Paso a Paso: Despliegue de la Base de Datos Inicial en Supabase (o PostgreSQL Local)

**Opción A — En Supabase (Recomendada para Producción):**
1. Crear un proyecto en [supabase.com](https://supabase.com/) seleccionando región cercana (ej. `us-east-1`).
2. En el menú lateral izquierdo de Supabase, abrir **SQL Editor → New Query**.
3. Copiar y pegar el contenido de `schema_database_alojamanta_postgresql.sql` (o subirlo desde el botón *Import / Open file*) y pulsar **Run**.
4. Obtener la cadena de conexión **Transaction / Session Pooler** (`DATABASE_URL`) desde *Project Settings → Database* para conectarla al Backend en Python (FastAPI en Render).

**Opción B — En PostgreSQL 16+ Local (`psql`):**
```powershell
createdb -U postgres -E UTF8 alojamanta_db
psql -U postgres -d alojamanta_db -f schema_database_alojamanta_postgresql.sql
```

**Consulta SQL de Verificación Post-Despliegue (válida en Supabase y en PostgreSQL local):**
```sql
SELECT
    (SELECT COUNT(*) FROM parroquia_manta)      AS total_parroquias,       -- Esperado: 7
    (SELECT COUNT(*) FROM rol)                  AS total_roles_rbac,       -- Esperado: 6
    (SELECT COUNT(*) FROM empresa_propietaria)  AS total_empresas_ruc,     -- Esperado: 111
    (SELECT COUNT(*) FROM hotel)                AS total_hoteles_manta,    -- Esperado: 116
    (SELECT COUNT(*) FROM tipo_habitacion)      AS total_tipos_habitacion; -- Esperado: 348
```
