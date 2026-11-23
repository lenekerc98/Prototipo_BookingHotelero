# Documento de Arquitectura del Sistema y Metodología de Pagos · AlojaManta

**Proyecto:** Sistema de gestión de servicios operativos en establecimientos de alojamiento para la sostenibilidad turística del cantón Manta, Ecuador (CUP: `91880000.0000.390820`)  
**Plataforma:** AlojaManta · Motor de Reservas Web, Panel Hotelero y Administración Cantonal  
**Stack Productivo Definido:** **Dominio Propio (HTTPS/TLS 1.3)** + **Frontend React/TypeScript en Vercel o Render** + **Backend Python (FastAPI) en Render** + **Supabase (PostgreSQL 16+ y Storage)**  
**Cobertura de Datos:** 27 tablas, 6 vistas BI, 111 empresas propietarias (`id_empresa` `1..111`), 116 establecimientos reales (`id_hotel` `1..116`) y 348 tipos de habitación

---

## 1. Visión General de la Arquitectura en Producción

El sistema productivo de **AlojaManta** se estructura bajo una arquitectura cloud desacoplada en **6 capas jerárquicas** más una **capa transversal de seguridad, auditoría y cumplimiento LOPDP**, diseñada para maximizar rendimiento, reducir costos de mantenimiento de servidores y garantizar aislamiento multi-hotel (*Multi-Tenant*) y cero sobreventas (*ACID*).

![Diagrama de Arquitectura en Producción AlojaManta](diagrama_arquitectura_alojamanta.png)

```mermaid
flowchart TD
    U["Usuarios: Turistas, Personal de 116 Hoteles y Superadmin"] --> DNS["Dominio Propio (alojamanta.ec) + DNS / TLS 1.3"]
    DNS -->|"https://alojamanta.ec"| FE["CAPA 1 · Frontend SPA en Vercel / Render (React 19 + TypeScript + Vite)"]
    DNS -->|"https://api.alojamanta.ec"| BE["CAPAS 2 y 3 · Backend API en Python (FastAPI + Pydantic v2 en Render)"]
    FE -->|"REST JSON + JWT / Cookies HttpOnly"| BE
    BE -->|"SQL Pooler SSL (asyncpg / SQLAlchemy)"| SB[("CAPAS 5 y 6 · Supabase PostgreSQL 16+ (27 Tablas + 6 Vistas BI + RLS)")]
    BE -->|"Buckets Privados / Publicos"| ST["Supabase Storage (Fotos y Comprobantes de Transferencia)"]
    BE -->|"Webhooks HMAC-SHA256"| PAY["CAPA 4 · Pasarelas de Pago (Datafast / Kushki / PayPhone / DeUna) y SMTP"]
```

---

## 2. Infraestructura Cloud, Dominio Propio y Stack Tecnológico

| Componente de Infraestructura | Proveedor / Tecnología Definida | Rol Técnico en Producción |
| :--- | :--- | :--- |
| **Dominio Propio y DNS/SSL** | Compra de dominio personalizado (ej. `alojamanta.ec` o `alojamanta.com`) + DNS gestionado (Cloudflare / Registrador) | Enruta `alojamanta.ec` / `www.alojamanta.ec` al Frontend (Vercel/Render) y `api.alojamanta.ec` al Backend Python (Render), con certificados SSL/TLS 1.3 automáticos y protección perimetral HTTPS. |
| **Frontend Web (Capa 1)** | **Vercel** *(recomendado por CDN global)* o **Render Static Site** · React 19, TypeScript 5, Vite 8, Tailwind CSS v4, Leaflet | Despliegue automático (CI/CD) al hacer `push` a `main` en GitHub. Sirve el Portal Público de Huéspedes, el Panel Hotelero (PMS) y la Consola Cantonal de Superadministración. |
| **Backend API (Capas 2 y 3)** | **Python 3.12+ con FastAPI** + Pydantic v2 + SQLAlchemy 2 / `asyncpg` + Uvicorn/Gunicorn desplegado en **Render** | Expone la API REST documentada (OpenAPI/Swagger), autenticación Argon2id + JWT, control RBAC de 6 roles, motor transaccional ACID anti-sobreventa, cálculo tributario, liquidaciones B2B, mensajería interna y recepción de webhooks. |
| **Base de Datos Relacional (Capas 5 y 6)** | **Supabase (PostgreSQL 16+ gestionado)** | Ejecuta el script maestro `schema_database_alojamanta_postgresql.sql` (27 tablas, 345 columnas, 46 FKs y 6 vistas BI), con **Connection Pooler (Supavisor)**, políticas **Row-Level Security (RLS)** y respaldos automáticos diarios. |
| **Almacenamiento de Archivos** | **Supabase Storage** (compatible con S3) | Almacena fotografías optimizadas de hoteles/habitaciones en bucket público y comprobantes de transferencia bancaria en bucket privado con URLs firmadas temporales. |
| **Integraciones Externas (Capa 4)** | Pasarelas locales (Datafast / Kushki / PayPhone / DeUna), Correo transaccional (Resend / SMTP), WhatsApp y Mapas Leaflet | Cobros digitales PCI-DSS SAQ-A, envío de vouchers/notificaciones y cartografía interactiva de Manta. |

### 2.1. Estimación Referencial de Recursos Cloud (Arranque Productivo)

| Servicio | Plan Inicial Recomendado | Costo Estimado Referencial |
| :--- | :--- | :--- |
| **Dominio propio (`.com` o `.ec`)** | Registro anual (`alojamanta.com` / `alojamanta.ec`) | ~USD 12 – USD 45 / año |
| **Frontend (Vercel o Render Static)** | Plan Hobby / Pro según tráfico y dominio personalizado | USD 0 – USD 20 / mes |
| **Backend Python FastAPI (Render)** | Render Web Service Starter / Standard (siempre encendido, sin *cold start*) | USD 7 – USD 25 / mes |
| **Base de Datos y Storage (Supabase)** | Supabase Free (pruebas/piloto) → Supabase Pro (producción con backups diarios y 8 GB+) | USD 0 (piloto) → USD 25 / mes (producción) |

---

## 3. Descripción Detallada de las Capas del Software

### 3.1. Capa 1 · Presentación (*Frontend Web en Vercel / Render*)
* **Portal del Huésped:** Buscador unificado por zonas y puntos de interés de Manta, filtro rápido *«Viajo por trabajo»*, mapa interactivo con agrupación dinámica de precios, ficha detallada con datos reales del catastro, flujo de reserva en 3 pasos, **Voucher Oficial PDF en 1 hoja** y **mensajería flotante estilo Messenger**.
* **Panel Operativo del Establecimiento (PMS):** Barra lateral fija con selector multi-hotel, bandeja de reservas, tipos de habitación y cupos (*Stop-Sell*), recepción y cobros, directorio de huéspedes, comprobantes, centro de mensajes y métricas.
* **Consola Cantonal (Superadministrador):** Gestión de los 116 establecimientos (`id_hotel` `1..116`) y 111 empresas propietarias por RUC (`id_empresa` `1..111`) con autocompletado inteligente por RUC, administración RBAC, conmutador global de IVA `15 % / 8 %`, liquidaciones y auditoría.
* **Internacionalización:** Bilingüe completo (**Español / Inglés**, 1.765 claves) y tema **Claro / Oscuro**.

### 3.2. Capas 2 y 3 · Backend Python (FastAPI), Seguridad RBAC y Motor ACID
* **Arquitectura Modular en Python (`app/modules/`):**
  * `auth`: hashing **Argon2id**, tokens JWT + cookies `HttpOnly; Secure; SameSite=Lax`, control de intentos fallidos y bloqueo temporal.
  * `rbac`: dependencias FastAPI (`Depends(require_permission(...))`) validando los **6 roles** (`SUPERADMIN`, `ADMIN_HOTEL`, `REVENUE_MANAGER`, `RECEPCIONISTA`, `AUDITOR_CONTABLE`, `HUESPED`), **12 permisos** y tabla `usuario_hotel_acceso`.
  * `catalog`: endpoints para `empresa_propietaria` (búsqueda y alta automática por RUC 13 dígitos) y `hotel` (`1:N`).
  * `availability_booking`: motor de reserva atómica con bloqueo pesimista `SELECT ... FOR UPDATE` sobre `cupo_diario_habitacion` en Supabase PostgreSQL para cada noche `[fecha_check_in, fecha_check_out)`, garantizando **cero sobreventas (*zero overbooking*)**.
  * `pricing_tax`: cálculo en servidor del subtotal, IVA (`15 %` u `8 %`), `10 %` servicio turístico y tasa GAD Manta (`USD 2.50/noche`).
  * `payments_direct`: lectura de `hotel_metodo_pago` (credenciales cifradas AES-256 / Supabase Vault por comercio del hotel), registro de cobros directos en `pago_pasarela`, verificación de webhooks `HMAC-SHA256` por hotel y generación de `liquidacion_mensual_hotel`.
  * `messaging`: API REST y eventos en tiempo real para `conversacion_mensajeria` y `mensaje_chat`.
  * `analytics`: consultas sobre las 6 vistas BI (`vista_analitica_*`) filtradas por rol y hotel.

---

## 4. Metodología Completa de Pagos, Impuestos y Liquidación Comercial

### 4.1. Cobro Directo al Huésped (B2C hacia el Comercio del Hotel)
1. **Pasarela Digital Propia del Hotel (*Hosted Checkout* PCI-DSS SAQ-A):** Tarjetas Visa/Mastercard (Datafast / Kushki / PlacetoPay), PayPhone y DeUna configurados con las credenciales de comercio propias de cada hotel en `hotel_metodo_pago`. El backend Python nunca almacena PAN ni CVV; el dinero ingresa directamente a la cuenta del hotel y las confirmaciones entran vía `POST /api/v1/webhooks/payments` validando firma `HMAC-SHA256` por hotel e `idempotency_key` en `pago_pasarela`.
2. **Transferencia Bancaria Directa al Hotel:** El huésped transfiere directamente a la cuenta bancaria configurada por el establecimiento en `hotel_metodo_pago`, sube su comprobante a un bucket privado de **Supabase Storage** y recepción/administración del hotel valida la acreditación en su panel.
3. **Pago Presencial en Recepción:** Registro de cobro completo en mostrador (efectivo o datáfono físico del hotel) con referencia, fecha y operador responsable.

### 4.2. Cálculo Tributario en el Backend Python
* **Subtotal:** `(tarifa_noche × noches) + servicios_adicionales`.
* **Servicio Turístico (10 % opcional — Art. 41 Ley de Turismo):** Aplicado solo cuando `hotel.aplica_servicio_10 = TRUE`.
* **IVA Vigente (`15 %` ordinario u `8 %` feriado turístico):** Leído desde `parametro_sistema` (`IVA_PORCENTAJE_VIGENTE`, `IVA_FERIADO_ACTIVO`).
* **Tasa Municipal de Pernoctación (GAD Manta):** Cargo fijo de **USD 2.50 por noche**, exento de base de IVA y de comisión.

### 4.3. Pago Directo al Hotel (`hotel_metodo_pago`) y Esquemas Comerciales B2B
**AlojaManta no retiene fondos de los huéspedes ni emite tarjetas virtuales (VCC).** El 100 % de cada pago ingresa directamente a la pasarela o cuenta bancaria configurada por cada hotel en `hotel_metodo_pago` (Tarjeta propia Datafast/Kushki/PlacetoPay, PayPhone Comercio, DeUna, Transferencia Bancaria directa o Pago en Recepción).

Para la relación comercial post-convenio, cada establecimiento define en `hotel.modelo_cobro_plataforma` su modalidad de facturación mensual en `liquidacion_mensual_hotel`:

| Modalidad en Base de Datos | Regla de Cálculo en el Backend Python | Operación Comercial |
| :--- | :--- | :--- |
| **`CONVENIO_SIN_COBRO` (0 %)** | `porcentaje_comision_convenio = 0 %`. El hotel no paga cuota ni comisión. | Periodo de convenio institucional de impulso turístico en Manta. |
| **`COMISION_POR_RESERVA`** | Calcula el % acordado sobre reservas confirmadas y lo consolida al cierre del mes. | Facturación mensual directa de AlojaManta al hotel (sin retención al huésped). |
| **`MENSUAL_POR_HABITACION`** | `0 %` por reserva + cuota fija mensual en `liquidacion_mensual_hotel`. | Suscripción mensual predecible según `cantidad_habitaciones_registradas`. |
| **`HIBRIDO`** | Comisión reducida mensual + cuota base fija por habitación. | Acuerdos corporativos especiales. |

* **Configuración Segura por Hotel (`hotel_metodo_pago`):** Las claves secretas (`credenciales_cifradas` y `webhook_secret_cifrado`) se almacenan cifradas en el backend Python (AES-256 / Supabase Vault) y nunca viajan al navegador; al huésped solo se le muestran los métodos activos y datos públicos (banco/cuenta en transferencias) del hotel elegido.
* **Comprobantes y Facturación:** **AlojaManta no emite ni valida facturas SRI.** AlojaManta emite el **Voucher Oficial PDF (`RES-XXXXX` + PIN)** y, como el dinero ingresa directo al hotel, cada establecimiento entrega directamente al huésped su factura comercial desde su propio sistema.

---

## 5. Arquitectura del Módulo de Mensajería Interna y Soporte

Implementado sobre `conversacion_mensajeria` y `mensaje_chat`:
1. **Canal A · Chat de Reserva (`RESERVA_HOTEL`):** Habilitado únicamente cuando existe una reserva (`id_reserva NOT NULL UNIQUE`). Soporta consultas normales a **Recepción** o reporte de **Inconveniente en el Hospedaje** con alerta prioritaria al **Administrador del Hotel** y escalamiento en 1 clic al **Superadministrador**. Si la reserva se cancela o rechaza, el hilo pasa automáticamente a solo lectura.
2. **Canal B · Soporte de Plataforma (`SOPORTE_PLATAFORMA`):** Canal directo entre huéspedes u hoteles y el **Superadministrador** para novedades técnicas, pagos o convenios.

---

## 6. Modelo de Datos Relacional en Supabase PostgreSQL 16+ (27 Tablas + 6 Vistas BI)

El script maestro [schema_database_alojamanta_postgresql.sql](../schema_database_alojamanta_postgresql.sql) se despliega directamente en **Supabase (PostgreSQL 16+)** con toda la estructura y el catastro real de Manta:

| Dominio | Tablas Exactas en Supabase PostgreSQL 16+ | Propósito e Integridad |
| :--- | :--- | :--- |
| **1. Catálogos y Parámetros (4)** | `parroquia_manta` (7), `tipo_alojamiento`, `categoria_hotel`, `parametro_sistema` | División territorial de Manta, modalidades, estrellas e interruptores globales (IVA 15 %/8 %, tasa GAD). |
| **2. Seguridad RBAC (4)** | `rol` (6), `permiso` (12), `rol_permiso`, `usuario` | Autenticación Argon2id, 6 roles jerárquicos y 12 permisos granulares. |
| **3. Empresas y Hoteles (3)** | `empresa_propietaria` (`1..111`), `hotel` (`1..116`), `usuario_hotel_acceso` | Relación normalizada `1:N` por RUC real (111 RUCs operando 116 hoteles reales, 0 % datos ficticios) y acceso multi-hotel. |
| **4. Inventario y Tarifas (4)** | `tipo_habitacion` (348), `cupo_diario_habitacion`, `temporada` (348), `plan_tarifa` (348) | Ofertas de habitación, control ACID diario con *Stop-Sell*, temporadas y planes tarifarios. |
| **5. Huéspedes y Reservas (5)** | `huesped`, `reserva`, `reserva_detalle_item`, `reserva_servicio_adicional`, `comentario_calificacion` | Titular LOPDP, ciclo de vida de reserva (`RES-XXXXX`), extras y reseñas verificadas. |
| **6. Pagos Directos y Liquidación (3)** | `hotel_metodo_pago`, `pago_pasarela`, `liquidacion_mensual_hotel` | Métodos de pago propios por hotel (sin retención ni VCC), cobros directos idempotentes y facturación mensual B2B. |
| **7. Auditoría y Errores (2)** | `bitacora_auditoria`, `log_errores_sistema` | Trazabilidad forense inmutable y registro técnico de fallos por módulo. |
| **8. Mensajería y Soporte (2)** | `conversacion_mensajeria`, `mensaje_chat` | Canal Reserva (con alerta y escalamiento) y Canal Soporte de Plataforma. |
| **9. Vistas Analíticas BI (6)** | `vista_analitica_kpis_hotel`, `vista_analitica_demografia_turistas`, `vista_analitica_demanda_parroquias_manta`, `vista_analitica_liquidacion_pagos_hotel`, `vista_analitica_auditoria_y_errores`, `vista_analitica_desempeno_usuarios` | Cálculo en vivo de ADR, ALOS, Lead Time, demanda por las 7 parroquias, demografía, liquidaciones y auditoría. |
