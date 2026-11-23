# COMPLEMENTO DE AJUSTES PARA EL DOCUMENTO 1 (`FRPB-DAS`)
## Correcciones exactas (sin QR, sin habitaciones físicas/camareras y sin JBoss/RedHat) listas para copiar y pegar manualmente en tu `FRPB-DAS-PLANTILLA-ESPECIFICACION-DISENO_MODIFICADO.docx`

> **Instrucción rápida:** Este archivo contiene únicamente las correcciones puntuales para alinear tu Documento 1 al 100 % con el alcance real de AlojaManta (Prototipo + Arquitectura + Base de Datos de 27 tablas). No modifica tu archivo original; solo copia y pega cada bloque en la tabla o sección indicada.

---

## BLOQUE 1 — Reemplazo / Corrección de los Requisitos Funcionales (`RF`) que NO se van a crear o mencionaban QR / Habitaciones Físicas / Camareras

| RF (y CU) | Qué tenía antes (FUERA DE ALCANCE) | Texto exacto corregido para pegar en tu tabla `RF` (y ajustar su `CU`) |
| :---: | :--- | :--- |
| **`RF-4`** *(CU-04)* | Mencionaba *«cuenta de Google (OAuth 2.0)»*. | **Título:** Autenticación por correo/contraseña, Guest Checkout y Consentimiento LOPDP.<br>**Texto:** Registro e inicio de sesión mediante correo electrónico y contraseña, además de modo *Guest Checkout* (reserva rápida como invitado) con aceptación explícita de tratamiento de datos personales (LOPDP). |
| **`RF-10`** *(CU-10)* | Decía *«voucher digital con código QR escaneable»*. | **Título:** Emisión de Voucher Oficial de Reserva PDF en 1 Página (`RES-XXXXX` + PIN).<br>**Texto:** Al confirmarse la reserva se emite un comprobante oficial descargable/imprimible en PDF optimizado en 1 sola hoja (`@media print`) con código alfanumérico único (`RES-XXXXX`), `PIN` de seguridad, fechas, habitación contratada, desglose tributario e indicación de que la factura comercial la entrega el hotel directamente. |
| **`RF-13`** *(CU-13)* | Decía *«habitaciones físicas listas, limpias e inspeccionadas»*. | **Título:** Validación de Llegada (Check-in) y Registro de Cobro/Comprobante en Recepción.<br>**Texto:** El recepcionista valida el arribo del huésped mediante el código `RES-XXXXX` y `PIN` de seguridad, registra el cobro presencial o mediante Tarjeta Virtual (VCC) si corresponde, y anota el número de comprobante comercial emitido por el hotel en su propio sistema. |
| **`RF-14`** *(CU-14)* | **ELIMINAR / REEMPLAZAR:** decía *«Asignación manual de habitación física (ej. 204)»* (NO se creará). | **REEMPLAZAR POR — Título:** Gestión Normalizada de Empresas Propietarias por RUC (`1:N` hacia Hoteles).<br>**Texto:** El sistema separa la entidad fiscal `empresa_propietaria` (`id_empresa` 1..111, RUC único de 13 dígitos y Razón Social) de la entidad `hotel` (`id_hotel` 1..116). Al registrar o editar un hotel e ingresar un RUC existente, el formulario autocompleta automáticamente los datos fiscales de la empresa propietaria vinculada. |
| **`RF-15`** *(CU-15)* | Decía *«generación de código QR en pantalla»*. | **Título:** Cobro Seguro mediante Pasarela Externa y Validación de Transferencias.<br>**Texto:** Redirección hacia checkout hospedado de pasarelas externas certificadas (Tarjeta, PayPhone, DeUna) o carga de comprobante de transferencia bancaria para validación manual en el panel del hotel, sin generar códigos QR propios ni almacenar datos sensibles de tarjetas (PAN/CVV). |
| **`RF-16`** *(CU-16)* | **ELIMINAR / REEMPLAZAR:** decía *«entrega de llaves y liberación a estado LIMPIEZA para camareras»* (NO se creará). | **REEMPLAZAR POR — Título:** Esquemas Comerciales B2B y Liquidación al Hotel (Convenio, Comisión, Mensualidad y VCC).<br>**Texto:** Cada hotel configura su modalidad comercial (`CONVENIO_SIN_COBRO` 0 %, `COMISION_POR_RESERVA`, `MENSUAL_POR_HABITACION` o `HIBRIDO`) y su liquidación en `liquidacion_mensual_hotel`, incluyendo la generación y redención en POS físico (Datafast/Medianet) de Tarjeta Virtual B2B (`tarjeta_virtual_vcc`) por el monto neto del hotel. |
| **`RF-23`** *(CU-23)* | Decía *«cobro instantáneo mediante lectura de código QR generado»*. | **Título:** Registro y Validación de Transferencias Bancarias y Billeteras Locales.<br>**Texto:** Soporte para pagos mediante billeteras locales integradas en pasarela externa (PayPhone / DeUna) y transferencia bancaria directa con verificación y aprobación o rechazo desde la bandeja operativa del establecimiento. |
| **`RF-29`** *(CU-29)* | Decía *«e Inventario Físico (número ej. 101, piso, estados: Disponible, Ocupada, Limpieza)»*. | **Título:** CRUD de Tipos de Habitación, Tarifas Base y Cupos Web Diarios.<br>**Texto:** El Administrador del Hotel y el Revenue Manager administran categorías comerciales (`tipo_habitacion`), precios base en USD, cupos diarios asignados a la web (`cupo_diario_habitacion`) y el interruptor de parada de ventas (*Stop-Sell*), sin gestionar inventario físico de llaves ni limpieza. |
| **`RF-30`** *(CU-30)* | Decía *«vouchers con QR vía WhatsApp y correo»*. | **Título:** Centro de Mensajería Interna en Dos Canales, Escalamiento y Tablero BI Cantonal.<br>**Texto:** Mensajería interna (`conversacion_mensajeria` y `mensaje_chat`) dividida en Canal A (habilitado solo con reserva activa: Huésped ↔ Recepción, alerta prioritaria de *Inconveniente en el Hospedaje* al Admin del Hotel y escalamiento en 1 clic a Superadmin; solo lectura si la reserva se cancela) y Canal B (Soporte de Plataforma con Superadmin), complementado con coordinación vía WhatsApp y las 6 vistas analíticas BI cantonales. |

---

## BLOQUE 2 — Corrección de `RNF-03`, `RNF-04` y `RNF-05` (Quitar mención a QR y notas de revisión)
*(Dónde colocarlo: Sección **REQUISITOS → No funcionales**, reemplazando los párrafos 153, 154 y 155)*

- **RNF-03 (Latencia en Generación de Vouchers PDF):** La confirmación de la reserva y generación del Voucher Oficial imprimible en PDF en 1 hoja (con código `RES-XXXXX` y `PIN` de seguridad) debe completarse en menos de 2 segundos bajo condiciones normales de red.
- **RNF-04 (Usabilidad y Eficiencia Operativa en Recepción):** La consola administrativa y el panel de recepción deben permitir localizar una reserva, validar códigos `RES-XXXXX`, gestionar cupos (*Stop-Sell*) y atender mensajes de huéspedes en un máximo de 3 clics, manteniendo la barra lateral de navegación, el selector de idioma (`ES`/`EN`), el selector de tema y el perfil activo siempre visibles en pantalla.
- **RNF-05 (Diseño Responsivo Multidispositivo Mobile-First):** La interfaz pública del motor de reservas, el mapa interactivo de Manta, el flujo de checkout, el comprobante PDF y el centro de mensajería deben adaptarse de forma fluida a teléfonos móviles, tabletas y escritorios sin desbordamiento horizontal ni pérdida de legibilidad.

---

## BLOQUE 3 — Reemplazar el resumen desactualizado de `Vista de Datos`
*(Dónde colocarlo: Sección **Vista de Datos → Definiciones / Diseño de Base de Datos**, reemplazando los párrafos 419 a 436 que listaban 8 tablas antiguas incluyendo `habitacion` física)*

El modelo físico relacional de **AlojaManta** está implementado en **PostgreSQL 16+** bajo Tercera Forma Normal (**3FN**) en el script maestro unificado `schema_database_alojamanta_postgresql.sql`, integrado por **27 tablas físicas**, **351 columnas tipadas**, **45 llaves foráneas** y **6 vistas analíticas BI**, poblado con los datos reales del cruce oficial del Catastro Turístico de Manta 2025–2026 (**111 empresas propietarias por RUC**, **116 establecimientos**, **7 parroquias** y **348 tipos de habitación**, sin registros ficticios):

| Módulo del Esquema SQL | Tablas Exactas en PostgreSQL 16+ (Total: 27 tablas) | Propósito Funcional |
| :--- | :--- | :--- |
| **1. Catálogos y Parámetros (4)** | `parroquia_manta`, `tipo_alojamiento`, `categoria_hotel`, `parametro_sistema` | 7 parroquias oficiales de Manta, modalidades, estrellas y parámetros globales (IVA 15 % / 8 %, tasa GAD USD 2.50). |
| **2. Seguridad RBAC (4)** | `rol`, `permiso`, `rol_permiso`, `usuario` | 6 roles jerárquicos, 12 permisos granulares y cuentas con hash Argon2id. |
| **3. Empresas y Hoteles (3)** | `empresa_propietaria` (111 RUCs), `hotel` (116 locales), `usuario_hotel_acceso` | Relación `1:N` por RUC con IDs numéricos ascendentes (`1..111` y `1..116`) y aislamiento multi-hotel. |
| **4. Inventario y Tarifas (4)** | `tipo_habitacion`, `cupo_diario_habitacion`, `temporada`, `plan_tarifa` | 348 ofertas de habitación, cupo diario con bloqueo `SELECT ... FOR UPDATE`, *Stop-Sell* y temporadas. |
| **5. Huéspedes y Reservas (5)** | `huesped`, `reserva`, `reserva_detalle_item`, `reserva_servicio_adicional`, `comentario_calificacion` | Titulares con consentimiento LOPDP, reservas (`RES-XXXXX`), desglose fiscal y reseñas verificadas. |
| **6. Pagos y Liquidación (3)** | `pago_pasarela`, `tarjeta_virtual_vcc`, `liquidacion_mensual_hotel` | Pagos idempotentes, Tarjetas Virtuales B2B para POS del hotel y liquidaciones mensuales. |
| **7. Auditoría y Errores (2)** | `bitacora_auditoria`, `log_errores_sistema` | Trazabilidad forense inmutable de accesos/acciones y bitácora técnica de fallos. |
| **8. Mensajería y Soporte (2)** | `conversacion_mensajeria`, `mensaje_chat` | Chat de reserva Huésped ↔ Hotel (con alerta y escalamiento) y canal de soporte de plataforma. |
| **9. Vistas Analíticas BI (6)** | `vista_analitica_kpis_hotel`, `vista_analitica_demografia_turistas`, `vista_analitica_demanda_parroquias_manta`, `vista_analitica_liquidacion_pagos_hotel`, `vista_analitica_auditoria_y_errores`, `vista_analitica_desempeno_usuarios` | Cálculo en tiempo real de ADR, ALOS, Lead Time, demanda por parroquias, demografía, liquidaciones y auditoría. |

---

## BLOQUE 4 — Reemplazar `Requisitos de Software/Hardware`, `Calidad` y `Observaciones`
*(Dónde colocarlo: Al final del documento, reemplazando por completo los párrafos 439 a 464 donde aparecían `RedHat 5.4`, `JBoss AS 6.0.0`, `JDK 1.6` y los 3 placeholders `<...>`)*

### Requisitos de Software y Hardware

**Entorno de Despliegue en Producción (Servidor Cloud / VPS):**
- **Sistema Operativo:** Ubuntu Server 24.04 LTS o Debian 12 (64 bits) con Docker Engine y Nginx (TLS 1.3).
- **Runtime y Backend:** Node.js 22 LTS + TypeScript (API REST modular con Fastify / NestJS).
- **Frontend Web:** React 19 + TypeScript 5 + Vite 8 + Tailwind CSS v4 (servido detrás de Nginx / CDN).
- **Base de Datos y Caché:** PostgreSQL 16+ (extensiones `uuid-ossp`, `pgcrypto`) y Redis 7 (bloqueo temporal TTL en checkout y rate-limiting).
- **Hardware Mínimo Recomendado:** 4 vCPU (2.5 GHz+), 8 GB a 16 GB de memoria RAM, 120 GB SSD NVMe con respaldos diarios cifrados y conectividad simétrica con certificado SSL/TLS.

**Entorno de Ejecución Local del Prototipo (Estación de Desarrollo / Evaluación):**
- **Sistema Operativo:** Windows 10/11, macOS o Linux.
- **Software Requerido:** Node.js v22 LTS (`>= 22.12.0 < 23`), npm v10.x y navegador web moderno (Chrome, Edge, Firefox o Safari).

### Calidad (Atributos ISO/IEC 25010)
La arquitectura en capas de **AlojaManta** asegura el cumplimiento de los principales atributos de calidad de software:
- **Integridad y Confiabilidad:** Transacciones ACID con bloqueo pesimista (`SELECT ... FOR UPDATE`) en `cupo_diario_habitacion` que eliminan el riesgo de sobreventa (*zero overbooking*), respaldadas por claves de idempotencia en pasarela (`pago_pasarela`).
- **Seguridad y Cumplimiento Normativo:** Contraseñas con hash Argon2id, control de acceso estricto basado en roles (RBAC de 6 roles y 12 permisos), aislamiento multi-hotel (`usuario_hotel_acceso`), bitácora forense inmutable (`bitacora_auditoria`) y registro de consentimiento LOPDP Ecuador.
- **Mantenibilidad y Escalabilidad:** Diseño modular por dominios (*Feature-Sliced Design* en frontend y esquema 3FN en PostgreSQL) que permite escalar el portal público e incorporar nuevos alojamientos del cantón sin modificar el código.
- **Usabilidad e Internacionalización:** Interfaz responsiva con soporte bilingüe completo (`ES`/`EN`, 1.765 claves verificadas), modo Claro/Oscuro y generación de comprobantes PDF en una sola hoja.

### Observaciones
El presente documento de especificaciones funcionales y diseño se complementa con los demás entregables del proyecto: **Arquitectura del Sistema y Metodología de Pagos (`2.`)**, **Código Fuente y Prototipo Navegable (`3-4-5-7-11.`)**, **Modelo y Diccionario de la Base de Datos (`6.`)**, **Script SQL Maestro (`8.`)**, **Manual Técnico (`9.`)**, **Manual de Usuario del Prototipo (`10.`)** y **Plan / Cronograma de 4 Meses (`12.`)**.
