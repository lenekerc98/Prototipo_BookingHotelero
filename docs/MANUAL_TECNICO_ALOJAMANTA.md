# MANUAL TÉCNICO DEL SISTEMA — PLATAFORMA ALOJAMANTA
## Arquitectura de Software, Modelo de Base de Datos Relacional, Metodología de Pagos y Guía de Despliegue Técnico

---

### 1. FICHA TÉCNICA Y ALCANCE DEL DOCUMENTO

| Atributo | Especificación Técnica |
| :--- | :--- |
| **Nombre del Sistema** | **AlojaManta** — Plataforma Centralizada de Reservas Hoteleras, Gestión Operativa (PMS) e Inteligencia Turística del Cantón Manta |
| **Código del Documento** | `MT-ALOJAMANTA-V1.0` |
| **Alcance del Manual** | Especificación técnica integral del **Prototipo Funcional Ejecutable (Frontend SPA)**, **Esquema Físico de Base de Datos Relacional (PostgreSQL 16)** y **Arquitectura Objetivo de Producción (Backend, Pasarela de Pagos y DevOps)** |
| **Estándares de Referencia** | ISO/IEC/IEEE 12207 (Ciclo de Vida del Software), IEEE 1016 (Diseño de Software), OWASP ASVS v4.0, Ley Orgánica de Protección de Datos Personales (LOPDP) |
| **Catastro Oficial Integrado** | **116 Establecimientos de Alojamiento** y **111 Empresas Propietarias (RUC)** de las 7 parroquias de Manta (Cruce oficial Catastro Turístico 2025–2026, 0 % datos ficticios) |

---

### 2. REQUISITOS TÉCNICOS DE HARDWARE Y SOFTWARE

#### 2.1. Requisitos de Servidor (Entorno de Producción / Cloud VPS)

| Componente | Requisito Mínimo (Despliegue Inicial) | Requisito Recomendado (Alta Demanda / Feriados) |
| :--- | :--- | :--- |
| **Procesador (vCPU)** | 4 vCPU x86_64 / ARM64 (2.5 GHz+) | 8 vCPU dedicados con balanceo de carga |
| **Memoria RAM** | 8 GB DDR4/DDR5 | 16 GB – 32 GB DDR5 (App + PostgreSQL + Redis) |
| **Almacenamiento** | 120 GB SSD NVMe (RAID-1 / Snapshots diarios) | 250 GB SSD NVMe + Object Storage S3/R2 para fotos y comprobantes |
| **Sistema Operativo** | Ubuntu Server 24.04 LTS / Debian 12 (64 bits) | Ubuntu Server 24.04 LTS con Kernel endurecido y Docker Engine |
| **Conectividad y Red** | 1 Gbps simétrico, IPv4/IPv6 estática, Firewall L4/L7 | CDN Global (Cloudflare) + WAF + Certificados TLS 1.3 (Let's Encrypt) |

#### 2.2. Requisitos para Entorno de Desarrollo y Ejecución Local

| Componente | Especificación Mínima para Desarrollador / Evaluador |
| :--- | :--- |
| **Sistema Operativo** | Windows 10/11 (64 bits), macOS 13+ o Linux (Ubuntu 22.04+) |
| **Runtime JavaScript** | **Node.js v20.x LTS** o **v22.x LTS** + gestor de paquetes **npm v10+** |
| **Motor de Base de Datos** | **PostgreSQL 16+** con extensiones nativas `uuid-ossp` y `pgcrypto` |
| **Herramientas de Prueba y Build** | **Vite v8.x**, **TypeScript v5.x**, **Playwright** (pruebas End-to-End automatizadas) |
| **Navegadores Soportados** | Google Chrome 120+, Microsoft Edge 120+, Mozilla Firefox 120+, Safari 17+ |

---

### 3. ARQUITECTURA GENERAL DEL SOFTWARE (5 CAPAS)

El sistema AlojaManta implementa una **Arquitectura Modular en 5 Capas** que desacopla la interfaz de usuario, la lógica transaccional de reservas y pagos, y la persistencia relacional:

| Capa Arquitectónica | Tecnologías | Responsabilidad Técnica Principal |
| :--- | :--- | :--- |
| **1. Capa de Presentación (Cliente Web & PWA)** | React 19, TypeScript, Vite 8, Tailwind CSS, Lucide Icons, Sistema i18n (`ES` / `EN`) | Portal Público del Huésped (búsqueda multicriterio, mapa interactivo por parroquias, checkout, voucher imprimible PDF, centro de mensajes Messenger) y Consola PMS/Backoffice (calendario, recepción, tarifas, auditoría y CRUD de hoteles con autocompletado por RUC). |
| **2. Capa de Borde y Seguridad (API Gateway / WAF)** | Nginx / Cloudflare WAF, TLS 1.3, Rate Limiting, CORS estricto | Terminación SSL/TLS, mitigación DDoS, protección de rutas administrativas y enrutamiento hacia la API REST y servidor de eventos en tiempo real. |
| **3. Capa de Aplicación y Dominio (Backend API)** | Node.js LTS + NestJS / Fastify (TypeScript), JWT + Refresh Tokens, Argon2id, RBAC | Reglas de negocio en 8 módulos: Auth/RBAC (6 roles), Catálogo de Empresas y Hoteles, Motor de Disponibilidad ACID, Motor Tributario, Orquestador de Pagos y Liquidaciones, Mensajería Interna, Auditoría y BI. |
| **4. Capa de Persistencia y Caché Transaccional** | PostgreSQL 16 (`schema_database_alojamanta_postgresql.sql`) + Redis 7 | Almacenamiento relacional normalizado (3FN) en **27 tablas** y **6 vistas analíticas**, bloqueos pesimistas (`SELECT ... FOR UPDATE`) para evitar sobreventa (*overbooking*) y bloqueo temporal TTL (15 min) durante el checkout. |
| **5. Capa de Integraciones Externas** | Pasarela WebCheckout (Datafast / Kushki / PlacetoPay / PayPhone), SMTP/WhatsApp, Object Storage S3 | Procesamiento de tarjetas con tokenización PCI-DSS SAQ-A, recepción de webhooks firmados (`HMAC-SHA256`), almacenamiento cifrado de comprobantes de transferencia y notificaciones transaccionales. |

---

### 4. ESTRUCTURA TÉCNICA DEL CÓDIGO FUENTE DEL PROTOTIPO (`src/`)

El repositorio cuenta con una arquitectura limpia basada en funcionalidades (*Feature-Sliced Design*):

| Ruta / Archivo en el Proyecto | Descripción Técnica y Responsabilidad |
| :--- | :--- |
| `src/main.tsx` | Punto de entrada de la aplicación React 19, montaje del DOM e inyección de estilos globales. |
| `src/App.tsx` | Consola Administrativa (PMS / Backoffice / Superadmin): barra lateral fija con sesión persistente, dashboard de KPIs, CRUD de los 116 hoteles con autocompletado inteligente por RUC de las 111 empresas propietarias, gestión de usuarios RBAC y reportes BI. |
| `src/GuestPage.tsx` | Portal Público del Turista: buscador por parroquia/fechas/huéspedes, mapa interactivo de Manta con puntos de referencia (Aeropuerto MEC, Terminal, Playas, Mall del Pacífico), modal de reserva en 3 pasos, desglose dinámico de impuestos y generación de Voucher PDF (`@media print`). |
| `src/mantaHotels.ts` | Catálogo oficial tipado de los **116 establecimientos de Manta** y sus **348 tipos de habitación**, sincronizado con los catastros oficiales 2025–2026 (RUC, Razón Social, Número de Registro Turístico, Parroquia, Dirección Real, Referencia y Teléfono Real). |
| `src/i18n.ts` | Motor de internacionalización bilingüe (`Español` / `Inglés`) con **1.765 claves verificadas** y formateadores de moneda/fechas. |
| `src/features/reservations/reservationStore.ts` | Máquina de estados de reservas (`PENDIENTE_PAGO`, `PENDIENTE_VALIDACION_TRANSFERENCIA`, `CONFIRMADA`, `CHECKED_IN`, `CHECKED_OUT`, `CANCELADA`, `NO_SHOW`, `EXPIRADA`), cálculo tributario y persistencia reactiva. |
| `src/features/reservations/OperationsViews.tsx` | Vistas operativas del hotel: Calendario de Disponibilidad y Cupos Web, Panel de Recepción (Check-in / Check-out / Walk-in), Verificación de Transferencias y Consola de Mensajería Interna. |
| `src/features/messaging/messagingStore.ts` | Motor de mensajería bidireccional con separación estricta de canales: **Canal A (`reservation`)** exclusivo para huéspedes con reserva activa (consultas a Recepción, reportes de problemas al Admin del Hotel y escalamiento 1-clic a Superadmin) y **Canal B (`support`)** para soporte técnico de la plataforma. |
| `src/features/messaging/MessagingComponents.tsx` | Componentes visuales de mensajería: burbuja flotante estilo Facebook Messenger con contador de no leídos para el huésped y bandeja de entrada filtrable para Recepción, Admin de Hotel y Superadministrador. |
| `schema_database_alojamanta_postgresql.sql` | Script DDL + DML unificado de PostgreSQL (**2.148 líneas**): 27 tablas, 6 vistas BI, triggers, funciones PL/pgSQL y carga completa de 7 parroquias, 111 empresas propietarias (`id_empresa` `1..111`), 116 hoteles (`id_hotel` `1..116`) y 348 tipos de habitación. |
| `tests/e2e/reservations.spec.ts` | Suite de pruebas automatizadas End-to-End con Playwright para validar flujos de reserva, roles y vistas operativas. |

---

### 5. ARQUITECTURA DE LA BASE DE DATOS RELACIONAL (27 TABLAS Y 6 VISTAS BI)

#### 5.1. Separación Normalizada `empresa_propietaria` (1) : (N) `hotel`

Para cumplir con la realidad tributaria y catastral de Manta —donde un mismo RUC y Razón Social puede operar 1, 2 o más establecimientos hoteleros (por ejemplo, RUC `0200508570001` con *Hostal El Náufrago* y *Hostal El Náufrago 2*, o RUC `0802757294001` con *Black & White* y *Hostal Zambayas*)—, el modelo separa estrictamente:

1. **Tabla `empresa_propietaria` (`id_empresa SERIAL PRIMARY KEY` del `1` al `111`):**
   - Almacena por única vez los datos fiscales del contribuyente: `ruc` (`CHAR(13) UNIQUE`), `razon_social`, `representante_legal_nombres`, `representante_legal_identificacion` (cédula de 10 dígitos únicamente para personas naturales; `NULL` en sociedades donde no fue publicado), `representante_legal_email`, `representante_legal_telefono` y `direccion_matriz`.
2. **Tabla `hotel` (`id_hotel SERIAL PRIMARY KEY` del `1` al `116`):**
   - Se vincula mediante llave foránea `id_empresa INT NOT NULL REFERENCES empresa_propietaria(id_empresa)` y almacena los datos propios de cada local: `nombre_comercial`, `registro_mintur` (`UNIQUE`), `id_tipo_alojamiento` (`HOTEL`, `HOSTAL`, `HOSTERIA`), `id_categoria` (`1_ESTRELLA` a `5_ESTRELLAS`), `id_parroquia`, `direccion_completa`, `referencia_ubicacion`, coordenadas GPS, reglas de impuestos (`aplica_servicio_10`, `tarifa_iva_defecto`, `aplica_tasa_pernoctacion_gad`), convenio comercial y datos de contacto del establecimiento.

#### 5.2. Catálogo Completo de las 27 Tablas del Esquema SQL

| Módulo del Sistema | Tablas Físicas en PostgreSQL (`schema_database_alojamanta_postgresql.sql`) | Cantidad |
| :--- | :--- | :---: |
| **1. Catálogos Territoriales y Normativos** | `parroquia_manta`, `categoria_hotel`, `tipo_alojamiento`, `feriado_decreto_iva`, `parametro_sistema` | 5 |
| **2. Seguridad, Identidad y RBAC** | `rol`, `usuario`, `usuario_hotel_acceso` | 3 |
| **3. Empresas Propietarias y Hoteles** | `empresa_propietaria` (111 RUCs), `hotel` (116 establecimientos) | 2 |
| **4. Inventario, Cupos Web y Revenue** | `tipo_habitacion` (348 ofertas), `habitacion_fisica`, `inventario_diario_cupo`, `regla_tarifa_temporada`, `promocion_hotel` | 5 |
| **5. Huéspedes y Motor de Reservas** | `huesped`, `reserva`, `reserva_habitacion`, `reserva_noche_detalle`, `huesped_acompanante` | 5 |
| **6. Pagos, Conciliación y Liquidaciones** | `transaccion_pago`, `comprobante_pago`, `liquidacion_comision_hotel` | 3 |
| **7. Reseñas y Auditoría Forense** | `resena_huesped`, `auditoria_sistema` | 2 |
| **8. Mensajería Interna y Soporte** | `conversacion_mensajeria`, `mensaje_chat` | 2 |
| **TOTAL DE TABLAS FÍSICAS** | **Esquema 3FN con Integridad Referencial, Índices B-Tree/GIN y Triggers** | **27** |

#### 5.3. Vistas Analíticas para Inteligencia de Negocios (BI)

1. `vw_kpis_ocupacion_ingresos_hotel`: cálculo de **ADR** (Tarifa Promedio Diaria), **RevPAR** (Ingreso por Habitación Disponible), noches vendidas e impuestos recaudados por hotel.
2. `vw_kpis_turismo_parroquia_gad`: consolidación de reservas, turistas e ingresos agrupados por las 7 parroquias de Manta.
3. `vw_origen_turistas_alojamanta`: segmentación demográfica de huéspedes nacionales y extranjeros.
4. `vw_auditoria_retenciones_convenios_hotel`: control de vigencias de convenios, comisiones post-convenio y cánones mensuales por habitación.
5. `vw_estado_inventario_tiempo_real`: semáforo de disponibilidad diaria (`DISPONIBLE`, `ULTIMOS_CUPOS`, `AGOTADO_WEB`, `STOP_SELL`).
6. `vw_embudo_conversion_pagos`: análisis de conversión por método de pago (`TARJETA_CREDITO_DEBITO`, `TRANSFERENCIA_BANCARIA`, `PAGO_EN_HOTEL`).

---

### 6. METODOLOGÍA TÉCNICA DE PAGOS, CONCILIACIÓN Y LIQUIDACIÓN

#### 6.1. Flujo Transaccional de las 3 Modalidades de Pago

| Modalidad | Flujo Técnico en el Sistema | Estados de Reserva y Transacción |
| :--- | :--- | :--- |
| **1. Tarjeta de Crédito / Débito en Línea** | El backend bloquea el cupo en Redis (`TTL = 15 min`), crea la orden con `idempotency_key` único y redirige a la pasarela (Datafast / Kushki / PlacetoPay / PayPhone). La confirmación se ejecuta exclusivamente vía **Webhook HTTPS** verificando la firma criptográfica `HMAC-SHA256`. | `PENDIENTE_PAGO` → Webhook `APROBADA` → `CONFIRMADA` (emisión automática de `comprobante_pago`). |
| **2. Transferencia o Depósito Bancario** | El huésped visualiza la cuenta bancaria del hotel y sube su comprobante (`referencia_bancaria`, imagen/PDF). El recepcionista o administrador del hotel valida la acreditación en su panel. | `PENDIENTE_VALIDACION_TRANSFERENCIA` → Validación manual en PMS → `CONFIRMADA` (o `CANCELADA` si se rechaza/expira). |
| **3. Pago Directo en Recepción del Hotel** | El huésped confirma su reserva con garantía de hora límite de llegada (`hora_corte_llegada_mismo_dia`, por defecto `18:00`). El cobro se efectúa en el POS físico del hotel (Datafast / Medianet) o efectivo durante el Check-in. | `CONFIRMADA` (con saldo pendiente) → Cobro en Front-Desk → `CHECKED_IN`. |

#### 6.2. Modelos de Convenio y Liquidación Financiera (`liquidacion_comision_hotel`)

- **Parametrización individual por hotel:** cada establecimiento en la tabla `hotel` define su `modelo_cobro_plataforma` (`CONVENIO_SIN_COBRO`, `COMISION_POR_RESERVA`, `MENSUAL_POR_HABITACION` o `HIBRIDO`) y su `modelo_liquidacion` (`DISPERSION_PASARELA`, `TRANSFERENCIA_BANCARIA` o `TARJETA_VIRTUAL_VCC`).
- **Fórmula de liquidación por corte:**
  $$	ext{Monto Neto Hotel} = 	ext{Ventas Brutas Cobradas Online} - 	ext{Comisión Pasarela} - 	ext{Retención Plataforma} - 	ext{Canon Mensual por Habitaciones}$$

---

### 7. GUÍA PASO A PASO DE INSTALACIÓN, COMPILACIÓN Y DESPLIEGUE

#### 7.1. Instalación y Ejecución del Prototipo Funcional (Frontend React + TypeScript)

```powershell
# 1. Clonar o ubicarse en el directorio raíz del proyecto
cd "Prototipo_Sistema de reservas hoteleras"

# 2. Instalar dependencias del proyecto (React 19, Vite 8, Tailwind, Lucide, Playwright)
npm install

# 3. Iniciar el servidor de desarrollo interactivo con Hot-Module Replacement (HMR)
npm run dev

# 4. Verificar tipado estático TypeScript y generar el paquete optimizado de producción (carpeta dist/)
npm run build

# 5. Previsualizar localmente el compilado de producción
npm run preview
```

#### 7.2. Despliegue del Esquema y Catastro Oficial en PostgreSQL 16

```powershell
# 1. Crear la base de datos con codificación UTF-8 en PostgreSQL 16+
createdb -U postgres -E UTF8 alojamanta_db

# 2. Ejecutar el script maestro unificado (27 tablas, 6 vistas BI, 111 empresas y 116 hoteles reales)
psql -U postgres -d alojamanta_db -f schema_database_alojamanta_postgresql.sql
```

#### 7.3. Verificación Post-Instalación en Base de Datos

Una vez ejecutado `schema_database_alojamanta_postgresql.sql`, se puede comprobar la integridad del catastro con la siguiente consulta SQL:

```sql
SELECT
    (SELECT COUNT(*) FROM parroquia_manta)      AS total_parroquias,       -- Resultado esperado: 7
    (SELECT COUNT(*) FROM empresa_propietaria)  AS total_empresas_ruc,     -- Resultado esperado: 111
    (SELECT COUNT(*) FROM hotel)                AS total_hoteles_manta,    -- Resultado esperado: 116
    (SELECT COUNT(*) FROM tipo_habitacion)      AS total_tipos_habitacion; -- Resultado esperado: 348
```

#### 7.4. Ejecución de Pruebas Automatizadas (Auditoría i18n y Pruebas E2E)

```powershell
# Auditar integridad del diccionario bilingüe ES/EN (1.765 claves, 0 claves faltantes)
node audit_i18n.cjs .

# Ejecutar suite de pruebas End-to-End con Playwright
npx playwright test
```

---

### 8. SEGURIDAD, AUDITORÍA FORENSE Y CUMPLIMIENTO NORMATIVO

1. **Autenticación y Control de Acceso Basado en Roles (RBAC):**
   - Contraseñas almacenadas exclusivamente con hash **Argon2id** (`m=65536, t=3, p=1`).
   - Segregación estricta en 6 roles (`SUPERADMIN`, `ADMIN_HOTEL`, `REVENUE_MANAGER`, `RECEPCIONISTA`, `AUDITOR_CONTABLE`, `HUESPED`) vinculada a la tabla `usuario_hotel_acceso` para aislar la información de cada empresa y hotel (*Multi-Tenant Isolation*).
2. **Trazabilidad e Inmutabilidad Forense (`auditoria_sistema`):**
   - Cada inserción o modificación crítica en tarifas, estados de reserva, validación de transferencias o datos fiscales de empresas registra `id_usuario`, `direccion_ip`, `user_agent`, `datos_anteriores (JSONB)` y `datos_nuevos (JSONB)`.
3. **Protección de Datos Personales (LOPDP Ecuador) y Seguridad de Tarjetas:**
   - El sistema **nunca** almacena números completos de tarjeta (PAN) ni códigos CVV; la tabla `transaccion_pago` solo guarda `ultimos_4_digitos`, `marca_tarjeta` y el token/referencia de la pasarela certificada PCI-DSS.
