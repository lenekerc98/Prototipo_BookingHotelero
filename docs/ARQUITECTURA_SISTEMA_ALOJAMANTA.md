# Documento de Arquitectura del Sistema y Metodología de Pagos · AlojaManta

**Proyecto:** Sistema de gestión de servicios operativos en establecimientos de alojamiento para la sostenibilidad turística del cantón Manta, Ecuador (CUP: `91880000.0000.390820`)  
**Plataforma:** AlojaManta · Motor de Reservas Web, Panel Hotelero y Administración Cantonal  
**Estándar de Referencia:** Arquitectura en N-Capas (N-Tier) + ISO/IEC 25010 + IEEE 1016  
**Cobertura de Datos:** 116 establecimientos (111 empresas propietarias por RUC, 7 parroquias de Manta, 348 tipos de habitación) en PostgreSQL 16+  

---

## 1. Visión General de la Arquitectura en Producción

El sistema productivo de **AlojaManta** se estructura bajo una arquitectura de **monolito modular en 6 capas jerárquicas** más una **capa transversal de seguridad, auditoría y cumplimiento LOPDP**, diseñada para garantizar aislamiento multi-hotel (*Multi-Tenant*), disponibilidad transaccional sin sobreventa (ACID) y trazabilidad financiera entre huéspedes, establecimientos y la plataforma cantonal.

```mermaid
flowchart TD
    subgraph C1["CAPA 1: PRESENTACION (Frontend Web React 19 + TypeScript + Vite)"]
        U1["Portal Publico de Huespedes (Buscador, Mapa por Zonas/POIs, Checkout, Voucher PDF, Messenger)"]
        U2["Panel Operativo Hotelero (Recepcion, Cupos/Tarifas, Cobros VCC/POS, Mensajeria)"]
        U3["Consola Superadmin Cantonal (Catastro 116 Hoteles, Usuarios RBAC, Liquidaciones, BI)"]
    end

    subgraph C2["CAPA 2: API GATEWAY Y CONTROL DE ACCESO (Node.js 22 + TypeScript REST API)"]
        G1["Enrutador RESTHTTPS + Rate Limiting + Cabeceras CSP"]
        G2["Autenticacion Argon2id + Sesiones HttpOnly + Guardias RBAC Multi-Hotel"]
        G3["Validacion Estricta de Esquemas (DTOs) e Idempotencia"]
    end

    subgraph C3["CAPA 3: LOGICA DE NEGOCIO (Dominio Hotelero y Financiero)"]
        B1["Motor de Disponibilidad y Reserva Atomica Anti-Sobreventa (FOR UPDATE)"]
        B2["Motor Tributario y Tarifario (IVA 15%/8%, 10% Servicio, Tasa GAD USD 2.50)"]
        B3["Motor de Pagos B2C y Liquidacion Comercial B2B (Convenio 0%, Comision %, Cuota Mensual, VCC)"]
        B4["Motor de Mensajeria Interna (Canal Reserva Hotel + Canal Soporte App + Escalamiento)"]
    end

    subgraph C4["CAPA 4: ADAPTADORES E INTEGRACIONES EXTERNAS"]
        E1["Pasarelas de Pago Locales (PayPhone, Kushki, QR DeUna) + Webhooks HMAC"]
        E2["Servicio de Correo Transaccional (SMTP/API) y Mapas Interactivos (Leaflet/Esri)"]
    end

    subgraph C5["CAPA 5: ACCESO A DATOS Y AISLAMIENTO MULTI-TENANT"]
        D1["Repositorios Tipados + Transacciones ACID"]
        D2["Contexto Row-Level Security (RLS por id_hotel y rol)"]
    end

    subgraph C6["CAPA 6: PERSISTENCIA RELACIONAL (PostgreSQL 16+)"]
        P1[("27 Tablas Relacionales + 6 Vistas Analiticas BI + 116 Hoteles del Catastro de Manta")]
    end

    subgraph CT["CAPA TRANSVERSAL: SEGURIDAD, AUDITORIA INMUTABLE Y LOPDP"]
        T1["Bitacora de Auditoria (bitacora_auditoria) + Log Tecnico de Errores (log_errores_sistema)"]
    end

    C1 --> C2
    C2 --> C3
    C3 --> C4
    C3 --> C5
    C5 --> C6
    C2 -.-> CT
    C3 -.-> CT
    C5 -.-> CT
```

---

## 2. Descripción Detallada de las Capas

### 2.1. Capa 1 · Presentación (*Frontend Web Productivo*)
* **Tecnologías:** React 19, TypeScript 5, Tailwind CSS v4, Vite, Leaflet (cartografía interactiva).
* **Módulos de Interfaz:**
  1. **Portal del Huésped:** Buscador unificado por **zonas y puntos de interés de Manta** (Aeropuerto MEC, Terminal Terrestre, Mall del Pacífico, Playa El Murciélago, Barbasquillo, Tarqui, Los Esteros, Santa Marianita, San Mateo, San Lorenzo, Eloy Alfaro), filtro rápido *"Viajo por trabajo"*, mapa interactivo con agrupación dinámica (*clustering*) de precios, ficha detallada del hotel, flujo de reserva en 3 pasos, generación de **Voucher Oficial PDF en 1 hoja**, panel *Mi cuenta* y **mensajería flotante estilo Facebook Messenger**.
  2. **Panel Operativo del Establecimiento:** Barra lateral fija al alto de pantalla con selector de hotel (para usuarios con acceso multi-hotel), **Bandeja de Reservas** (aceptar, rechazar, validar código de llegada), **Tipos de Habitación y Tarifas** (con interruptor *Stop Sell*), **Recepción y Cobros**, **Directorio de Huéspedes**, **Comprobantes y Vouchers**, **Centro de Mensajes y Soporte** y **Métricas e Ingresos**.
  3. **Consola Cantonal (Superadministrador):** Gestión integral del catastro de 116 establecimientos (formulario en 4 pestañas con soporte para sucursales que comparten RUC mediante `codigo_sucursal`), administración de usuarios y permisos RBAC, conmutador global de IVA 15% / 8% por feriado turístico, supervisión de liquidaciones y bitácoras de auditoría y errores.
* **Internacionalización y Accesibilidad:** Soporte bilingüe completo (**Español / Inglés**) y modo visual **Claro / Oscuro**.

### 2.2. Capa 2 · Servicios, API Gateway y Seguridad RBAC
* **Tecnologías:** Node.js 22 + TypeScript (Fastify / NestJS), validación de esquemas y sesiones seguras.
* **Autenticación y Sesiones:** Hashing de contraseñas con **Argon2id**, cookies `HttpOnly; Secure; SameSite=Lax`, control de intentos fallidos (`intentos_fallidos`, `bloqueado_hasta`) y registro de IP y fecha de último acceso.
* **Control de Acceso Basado en Roles (RBAC) y Multi-Hotel:**
  * `SUPERADMIN`: gobierno cantonal del catastro, usuarios, convenios, soporte de plataforma y mediaciones escaladas.
  * `ADMIN_HOTEL`: administración integral de sus establecimientos asignados, tarifas, personal y atención prioritaria de inconvenientes en el hospedaje.
  * `REVENUE_MANAGER`: gestión de disponibilidad, tarifas por temporada, *Stop Sell* y analítica (ADR, ALOS, Lead Time).
  * `RECEPCIONISTA`: validación de reservas y vouchers a la llegada, registro de cobros presenciales/VCC, registro del comprobante comercial del hotel y atención de consultas de huéspedes con reserva.
  * `AUDITOR_CONTABLE`: perfil **estrictamente de solo lectura** para auditar reservas, pagos, liquidaciones, conversaciones y bitácoras sin permisos de escritura.
  * `HUESPED`: titular de reservas en el portal público.

### 2.3. Capa 3 · Lógica de Negocio y Motor Anti-Sobreventa
* **Reserva Atómica (*Anti-Overbooking*):** Cada solicitud o confirmación bloquea de forma pesimista (`SELECT ... FOR UPDATE`) los registros de `cupo_diario_habitacion` para cada noche del intervalo `[fecha_check_in, fecha_check_out)`. Si una sola noche carece de cupo o tiene `parada_de_ventas = TRUE`, la transacción se revierte íntegramente.
* **Vencimiento y Llegadas Próximas:** Las solicitudes ordinarias tienen ventana de atención del hotel (24 horas con liberación automática del cupo apartado si expira); las llegadas próximas se gestionan bajo política de horario de arribo configurada por establecimiento.

---

## 3. Metodología Completa de Pagos, Impuestos y Liquidación Comercial

La arquitectura financiera de AlojaManta separa claramente la **recaudación al huésped (B2C)**, el **cálculo tributario en servidor** y la **liquidación comercial hacia el hotel (B2B)**.

```mermaid
flowchart LR
    H["1. Huesped Reserva"] --> P["2. Cobro B2C (Pasarela Online o Recepcion)"]
    P --> T["3. Calculo Fiscal en Servidor (Subtotal + IVA 15%/8% + 10% Serv. + Tasa GAD)"]
    T --> L["4. Regla Comercial del Hotel (Convenio 0% | Comision % | Cuota Mensual)"]
    L --> V["5. Liquidacion al Hotel (Tarjeta Virtual VCC en POS o Cobro Directo)"]
    V --> C["6. Voucher AlojaManta + Comprobante Propio del Hotel"]
```

### 3.1. Metodología de Cobro al Huésped (B2C)
1. **Canales y Métodos de Pago Soportados:**
   * **Pasarela Digital en el Portal (*Hosted Checkout* / Tokenización PCI-DSS):**
     * **Tarjetas de crédito y débito** (Visa / Mastercard vía pasarela certificada).
     * **PayPhone** (billetera y link de cobro).
     * **DeUna (QR bancario instantáneo)**.
     * **Transferencia bancaria verificada**.
   * **Cobro Presencial Registrado en Recepción:**
     * **Efectivo en mostrador** o **Tarjeta externa en datáfono físico del hotel**, registrando monto completo, método, referencia, fecha y operador responsable.
2. **Seguridad e Idempotencia en Pagos:**
   * El sistema **nunca almacena números de tarjeta (PAN) ni CVV en claro** del huésped.
   * Las confirmaciones de pasarela ingresan vía `POST /api/webhooks/payments` con verificación de firma HMAC y clave de idempotencia (`idempotency_key` en `pago_pasarela`) para impedir cargos o confirmaciones duplicadas.
   * Se exige **pago completo** de la reserva (sin abonos parciales).

### 3.2. Metodología de Cálculo Tributario en Servidor
Todo importe se calcula y verifica en el backend antes de generar el cobro:
* **Subtotal de Hospedaje y Extras:** `(tarifa_noche × noches) + servicios_adicionales`.
* **Servicio Turístico (10% opcional — Art. 41 Ley de Turismo):** Se aplica únicamente si el establecimiento tiene `aplica_servicio_10 = TRUE` (hoteles de categoría superior que lo gravan; hostales exentos marcan `FALSE`).
* **IVA Vigente (15% ordinario u 8% reducido en feriados turísticos):** Parametrizado en `parametro_sistema` (`IVA_PORCENTAJE_VIGENTE` e `IVA_FERIADO_ACTIVO`) para activar en 1 clic la reducción decretada en feriados nacionales.
* **Tasa Municipal de Pernoctación (GAD Manta):** Cargo fijo municipal de **USD 2.50 por noche** (`tasa_pernoctacion_gad`), sumado de forma transparente al total pero exento de base imponible de IVA y de comisión de plataforma.

### 3.3. Metodología de Liquidación Comercial entre AlojaManta y el Hotel (B2B)
Cada establecimiento en la tabla `hotel` define su esquema comercial (`modalidad_cobro_plataforma`):

| Modalidad en Base de Datos | Regla de Cálculo en el Sistema | Cuándo se Utiliza |
| :--- | :--- | :--- |
| **`CONVENIO_SIN_COBRO` (Convenio 0%)** | `comision_plataforma_pct = 0%`. El hotel recibe el **100% del total de la estancia** sin ninguna retención (`en_convenio_activo = TRUE`). | Periodo de convenio institucional de impulso turístico en Manta. |
| **`COMISION_POR_RESERVA` (Retención %)** | La plataforma retiene el porcentaje acordado con el hotel (ej. 8% o 10% sobre subtotal) y calcula el **`monto_neto_hotel`** a transferir o liberar en VCC. | Establecimientos fuera de convenio que operan por comisión sobre reserva efectiva. |
| **`MENSUAL_POR_HABITACION` (Suscripción)** | Sin retención por reserva (`0%`), pero genera un estado de cuenta mensual en `liquidacion_mensual_hotel`: `total_habitaciones_activas × tarifa_mensual_por_habitacion_usd` (ej. USD 2.50/hab). | Hoteles que prefieren una cuota fija mensual predecible por habitación publicada. |
| **`HIBRIDO`** | Combina una comisión reducida por reserva con una cuota base mensual por habitación en `liquidacion_mensual_hotel`. | Acuerdos corporativos especiales. |

### 3.4. Liquidación mediante Tarjeta Virtual B2B (VCC — `tarjeta_virtual_vcc`)
Para las reservas cobradas digitalmente a través de la pasarela del portal:
1. Al confirmarse el pago del huésped, el sistema genera un registro en `tarjeta_virtual_vcc` por el **`monto_autorizado_usd` equivalente al monto neto que le corresponde al hotel** (`total - retención_comisión`).
2. La VCC permanece en estado `PENDIENTE_ACTIVACION` hasta la fecha de entrada (`disponible_desde` a las `14:00` del día de check-in), momento en que pasa a `ACTIVA_PARA_COBRO`.
3. En recepción, el operador autorizado (`vcc:ver_datos_sensibles`) revela los dígitos de la tarjeta virtual (acción que queda grabada obligatoriamente en `bitacora_auditoria`), realiza el cobro en su propio datáfono físico (**Datafast o Medianet**) y registra el **código de autorización POS** (`codigo_autorizacion_pos`), pasando la VCC a `COBRADA_EN_POS`.

### 3.5. Emisión de Vouchers y Comprobantes Comerciales
* **AlojaManta no emite ni valida facturas tributarias.**
* AlojaManta emite al instante el **Voucher Oficial de Reserva y Pago** (con código `RES-XXXXX`, `PIN de seguridad` y exportación limpia a PDF en una sola página).
* **El establecimiento hotelero emite directamente al huésped su factura o comprobante comercial** desde su propio sistema de facturación con los datos registrados del titular (Cédula, RUC o Pasaporte), y recepción anota el número y fecha de dicho comprobante en AlojaManta para mantener la trazabilidad completa (conservando historial de correcciones y usuario responsable).

---

## 4. Arquitectura del Módulo de Mensajería Interna y Soporte

Para evitar la pérdida de acuerdos operativos en chats personales externos cuando rota el personal de recepción y proteger contra spam previo a la reserva, el sistema implementa un centro de mensajería en dos canales (`conversacion_mensajeria` y `mensaje_chat`):

1. **Canal A · Chat de Reserva (`RESERVA_HOTEL` — Huésped ↔ Hotel):**
   * **Regla de activación:** Se habilita **únicamente cuando el huésped ya tiene una reserva registrada** (`id_reserva NOT NULL UNIQUE`). No existe chat público previo a la reserva.
   * **Enrutamiento inteligente dentro del hotel:**
     * **Consulta a Recepción (`NORMAL`):** coordinación de llegada, parqueadero, horarios o servicios; atendido por `RECEPCIONISTA` o `ADMIN_HOTEL`.
     * **Inconveniente en el Hospedaje (`INCONVENIENTE_HOSPEDAJE`):** si el huésped tiene un problema durante su estancia (aire acondicionado, limpieza, ruido, servicios), marca el mensaje como inconveniente, lo cual activa `tiene_inconveniente_hospedaje = TRUE` y alerta con prioridad visual roja al **Administrador del Hotel**.
   * **Escalamiento a Mediación Cantonal (`ESCALAMIENTO`):** Si un inconveniente en el hospedaje no es resuelto oportunamente, el huésped o el hotel pueden escalar el hilo (`escalado_superadmin = TRUE`) para que el **Superadministrador de AlojaManta** revise el historial completo e intervenga.
   * **Continuidad de turnos y ciclo de vida:** Cada mensaje registra nombre y cargo del operador que responde (`Recepción del Hotel`, `Administrador del Hotel`, `Superadministrador`). Si la reserva pasa a `CANCELADA` o `RECHAZADA`, el hilo pasa automáticamente a **solo lectura** como respaldo histórico.

2. **Canal B · Soporte de Plataforma (`SOPORTE_PLATAFORMA` — Huésped o Hotel ↔ Superadmin):**
   * Canal independiente y siempre disponible para reportar **novedades técnicas de la aplicación**, dudas sobre cobros en pasarela, acceso a cuenta o consultas B2B del hotel sobre su convenio/catálogo.
   * Es atendido directamente por el **Superadministrador de AlojaManta**.

---

## 5. Modelo de Datos Relacional en PostgreSQL 16+ (27 Tablas + 6 Vistas BI)

El archivo maestro [schema_database_alojamanta_postgresql.sql](../schema_database_alojamanta_postgresql.sql) contiene tanto el esquema completo como la **carga íntegra de los 116 establecimientos del Catastro de Manta**:

| Dominio | Tablas en PostgreSQL 16+ | Propósito |
| :--- | :--- | :--- |
| **1. Catálogos y Parámetros (4)** | `parroquia_manta` (7 parroquias), `tipo_alojamiento`, `categoria_hotel`, `parametro_sistema` | Configuración territorial y parámetros globales (IVA 15%/8%, tasa GAD USD 2.50, convenio). |
| **2. Seguridad RBAC (4)** | `rol`, `permiso`, `rol_permiso`, `usuario` | Identidad Argon2id, 6 roles y catálogo de permisos granulares. |
| **3. Catastro Multi-Sucursal (3)** | `empresa_propietaria` (111 RUCs), `hotel` (116 establecimientos), `usuario_hotel_acceso` | Permite que una misma empresa/RUC opere múltiples sucursales (`codigo_sucursal`) y que un usuario administre varios hoteles. |
| **4. Inventario y Tarifas (4)** | `tipo_habitacion` (348 ofertas), `cupo_diario_habitacion`, `temporada`, `plan_tarifa` | Disponibilidad diaria con bloqueo ACID, *Stop Sell* y multiplicadores estacionales. |
| **5. Huéspedes y Reservas (5)** | `huesped`, `reserva`, `reserva_detalle_item`, `reserva_servicio_adicional`, `comentario_calificacion` | Titular con consentimiento LOPDP, motivo de viaje (incluyendo `OTRO` + `motivo_viaje_otro`), desglose financiero y reseñas verificadas. |
| **6. Pagos y Liquidación B2B (3)** | `pago_pasarela`, `tarjeta_virtual_vcc`, `liquidacion_mensual_hotel` | Pagos idempotentes, tarjetas virtuales para cobro en POS del hotel y estados de cuenta mensuales. |
| **7. Auditoría y Errores (2)** | `bitacora_auditoria`, `log_errores_sistema` | Trazabilidad forense inmutable de accesos/cambios y registro técnico de fallos por módulo. |
| **8. Mensajería y Soporte (2)** | `conversacion_mensajeria`, `mensaje_chat` | Comunicación Huésped ↔ Hotel ligada a reserva, alerta a Admin Hotel y tickets de soporte de plataforma. |
| **9. Vistas Analíticas BI (6)** | `vista_analitica_kpis_hotel`, `vista_analitica_origen_turistas`, `vista_analitica_rendimiento_parroquias`, `vista_analitica_liquidaciones_plataforma`, `vista_analitica_auditoria_accesos`, `vista_analitica_desempeno_usuarios` | Cálculo en tiempo real de ADR, ALOS, Lead Time, ocupación, procedencia, comisiones y auditoría. |
