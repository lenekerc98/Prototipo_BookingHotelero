# CRONOGRAMA DE DESARROLLO E IMPLEMENTACIÓN (4 MESES / 16 SEMANAS)
## Sistema de Reservas Hoteleras del Cantón Manta — AlojaManta

---

### 1. RESUMEN GENERAL POR MES (SIN FECHAS DE CALENDARIO)

| Mes | Semanas | Sprints | Fase del Cronograma | Entregable Principal del Mes |
| :-: | :-: | :-: | :--- | :--- |
| **Mes 1** | Semanas 1 – 4 | Sprint 1 y Sprint 2 | **Base de Datos, Backend Core, Seguridad RBAC y Catastro Oficial** | Esquema PostgreSQL desplegado (27 tablas, 111 empresas RUC, 116 hoteles), API de Autenticación/RBAC y CRUD Maestro de Empresas y Hoteles conectado entre Frontend y Backend. |
| **Mes 2** | Semanas 5 – 8 | Sprint 3 y Sprint 4 | **Motor de Disponibilidad ACID, Portal de Reservas y Operación PMS** | Motor de inventario sin sobreventa (PostgreSQL + Redis), Portal Público de Huéspedes conectado a base de datos real, Tarifas/Impuestos y Módulo de Recepción (Check-in / Check-out / Walk-in). |
| **Mes 3** | Semanas 9 – 12 | Sprint 5 y Sprint 6 | **Pasarela de Pagos, Transferencias, Liquidaciones y Mensajería** | Integración de Pagos en Línea (Tarjeta + Webhook HMAC), Validación de Transferencias Bancarias, Motor de Convenios/Liquidaciones y Centro de Mensajería en Tiempo Real. |
| **Mes 4** | Semanas 13 – 16 | Sprint 7 y Sprint 8 | **Inteligencia Turística (BI), Auditoría de Seguridad, QA y Producción** | Dashboards BI (ADR, RevPAR, Parroquias), Auditoría OWASP, Pruebas Automatizadas E2E y de Carga, Despliegue en Producción y Cierre Documental. |

---

### 2. DIAGRAMA DE GANTT / MAPA VISUAL DE 16 SEMANAS (S1 – S16)

| Nº | Actividad / Bloque de Trabajo | S1 | S2 | S3 | S4 | S5 | S6 | S7 | S8 | S9 | S10 | S11 | S12 | S13 | S14 | S15 | S16 |
| :-: | :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| **1** | Infraestructura Docker, CI/CD y Base de Datos PostgreSQL (27 tablas) | ██ | ██ | | | | | | | | | | | | | | |
| **2** | Autenticación JWT, Argon2id, RBAC (6 roles) y Aislamiento Multi-Hotel | | ██ | ██ | | | | | | | | | | | | | |
| **3** | API y Frontend del Catastro Oficial (111 Empresas RUC y 116 Hoteles) | | | ██ | ██ | | | | | | | | | | | | |
| **4** | Motor de Disponibilidad ACID, Cupos Web, Bloqueo Redis y Tarifas | | | | | ██ | ██ | | | | | | | | | | |
| **5** | Integración Full-Stack del Portal Público, Mapa, Checkout y Voucher PDF | | | | | | ██ | ██ | | | | | | | | | |
| **6** | Consola Operativa PMS: Calendario, Recepción, Check-in/Out y Walk-in | | | | | | | ██ | ██ | | | | | | | | |
| **7** | Pasarela de Pagos con Tarjeta, Webhooks HMAC y Validación de Transferencias | | | | | | | | | ██ | ██ | | | | | | |
| **8** | Motor de Convenios, Retenciones, Cánones por Habitación y Liquidaciones | | | | | | | | | | ██ | ██ | | | | | |
| **9** | Centro de Mensajería Bidireccional (Huésped ↔ Hotel ↔ Superadmin) | | | | | | | | | | | ██ | ██ | | | | |
| **10** | Reportes BI (ADR, RevPAR, 7 Parroquias) y Exportación Ejecutiva | | | | | | | | | | | | | ██ | ██ | | |
| **11** | Auditoría de Seguridad OWASP, Pruebas E2E Playwright y Pruebas de Carga | | | | | | | | | | | | | | ██ | ██ | |
| **12** | Puesta en Producción (Go-Live), Monitoreo y Capacitación por Roles | | | | | | | | | | | | | | | ██ | ██ |

---

### 3. CRONOGRAMA DETALLADO SEMANA POR SEMANA (SEMANAS 1 A 16)

#### 3.1. MES 1 — Base de Datos, Backend Core, Seguridad y Catastro (Semanas 1 a 4)

| Semana | Sprint | Área Técnica | Actividades Programadas | Entregable Verificable |
| :-: | :-: | :--- | :--- | :--- |
| **Semana 1** | Sprint 1 | Base de Datos e Infraestructura | Configuración de contenedores Docker (`PostgreSQL 16`, `Redis 7`, `API Node.js`), pipeline CI/CD y ejecución del esquema maestro (`27 tablas`, `6 vistas BI`, `triggers` e índices). | Base de datos operativa con las 111 empresas (`id_empresa` 1..111), 116 hoteles (`id_hotel` 1..116) y 348 tipos de habitación. |
| **Semana 2** | Sprint 1 | Backend y Seguridad RBAC | Implementación de autenticación con `Argon2id`, `JWT` + `Refresh Tokens`, guardias de autorización para los 6 roles y tabla `usuario_hotel_acceso`. | Módulo de login, cierre de sesión, protección de rutas en Frontend y aislamiento multi-hotel funcionando. |
| **Semana 3** | Sprint 2 | Backend Catastro (Empresas y Hoteles) | Construcción de endpoints REST para `empresa_propietaria` (búsqueda y validación por RUC de 13 dígitos) y `hotel` (relación `1:N` donde 1 RUC opera 1 o varios hoteles). | API REST documentada en OpenAPI/Swagger para gestión de empresas propietarias, hoteles y tipos de habitación. |
| **Semana 4** | Sprint 2 | Integración Frontend + Backend | Conexión del formulario administrativo de Hoteles en React con autocompletado inteligente por RUC, filtros por las 7 parroquias y persistencia real en PostgreSQL. | **Hito H1 (Cierre Mes 1):** CRUD completo de Empresas y Hoteles conectado a base de datos real. |

#### 3.2. MES 2 — Motor de Reservas, Portal del Huésped y Recepción PMS (Semanas 5 a 8)

| Semana | Sprint | Área Técnica | Actividades Programadas | Entregable Verificable |
| :-: | :-: | :--- | :--- | :--- |
| **Semana 5** | Sprint 3 | Motor de Disponibilidad ACID y Redis | Implementación de control de cupos diarios (`inventario_diario_cupo`), bloqueo temporal en Redis (`TTL 15 min`) durante el checkout y bloqueo pesimista `SELECT ... FOR UPDATE`. | Motor transaccional anti-sobreventa (*zero overbooking*) validado con pruebas concurrentes. |
| **Semana 6** | Sprint 3 | Motor Tributario y Portal Público | Conexión del buscador público, mapa interactivo de Manta y cálculo automático de impuestos (IVA 15 % u 8 % en feriados, 10 % servicio en hoteles y tasa GAD US$ 2.50/noche). | Búsqueda pública y cotización dinámica de estadías consumiendo datos reales del backend. |
| **Semana 7** | Sprint 4 | Checkout de Reserva y Voucher PDF | Integración del flujo de creación de reserva (`RES-XXXXX`), registro de huéspedes/acompañantes y generación del Voucher PDF optimizado en 1 página (`@media print`). | Emisión real de reservas desde el portal del turista con descarga e impresión de comprobante PDF. |
| **Semana 8** | Sprint 4 | Operación PMS y Recepción | Conexión del Calendario de Disponibilidad, cierre de ventas (*Stop-Sell*), panel de Recepción (*Check-in*, *Check-out*, *No-Show*) y registro de reservas presenciales (*Walk-in*). | **Hito H2 (Cierre Mes 2):** Ciclo operativo completo Huésped → Reserva → Check-in → Check-out en tiempo real. |

#### 3.3. MES 3 — Pasarela de Pagos, Liquidaciones y Mensajería Interna (Semanas 9 a 12)

| Semana | Sprint | Área Técnica | Actividades Programadas | Entregable Verificable |
| :-: | :-: | :--- | :--- | :--- |
| **Semana 9** | Sprint 5 | Pasarela de Pagos WebCheckout | Integración con pasarela de tarjetas (`Datafast` / `Kushki` / `PlacetoPay` / `PayPhone`), claves de idempotencia y receptor de Webhooks firmados con `HMAC-SHA256`. | Cobro en línea con tarjeta en entorno Sandbox/Certificación y confirmación automática de reserva. |
| **Semana 10** | Sprint 5 | Transferencias Bancarias y Conciliación | Subida segura de comprobantes de transferencia a almacenamiento privado y bandeja de aprobación/rechazo en el panel del hotel con expiración automática por SLA. | Flujo completo de pago por transferencia bancaria y pago directo en recepción del hotel. |
| **Semana 11** | Sprint 6 | Convenios, Retenciones y Liquidación | Implementación de las reglas financieras por hotel (`CONVENIO_SIN_COBRO`, `COMISION_POR_RESERVA`, `MENSUAL_POR_HABITACION`, `HIBRIDO`) y generación de `liquidacion_comision_hotel`. | Módulo financiero de cálculo de comisiones, vigencias de convenio y liquidaciones netas por hotel. |
| **Semana 12** | Sprint 6 | Centro de Mensajería y Notificaciones | Conexión en tiempo real (`conversacion_mensajeria` y `mensaje_chat`) del Canal A (Huésped con reserva ↔ Recepción / Admin Hotel / Escalamiento) y Canal B (Soporte AlojaManta). | **Hito H3 (Cierre Mes 3):** Pagos, liquidaciones y mensajería estilo Messenger 100 % operativos. |

#### 3.4. MES 4 — Inteligencia de Negocios (BI), Seguridad, QA y Producción (Semanas 13 a 16)

| Semana | Sprint | Área Técnica | Actividades Programadas | Entregable Verificable |
| :-: | :-: | :--- | :--- | :--- |
| **Semana 13** | Sprint 7 | Dashboards BI y Analítica Turística | Conexión de las 6 vistas analíticas SQL (`ADR`, `RevPAR`, ocupación por las 7 parroquias, origen de turistas y embudo de pagos) con exportación a PDF/CSV/Excel. | Panel de Inteligencia de Negocios para Hoteles y Superadministrador con métricas reales. |
| **Semana 14** | Sprint 7 | Auditoría Forense y Seguridad OWASP | Verificación de bitácora inmutable `auditoria_sistema` (`JSONB`), pruebas de seguridad OWASP Top 10, cabeceras HTTP seguras, rate-limiting y cumplimiento LOPDP. | Informe de auditoría de seguridad sin vulnerabilidades críticas ni altas. |
| **Semana 15** | Sprint 8 | Pruebas E2E y Pruebas de Carga | Ejecución de la suite automatizada End-to-End con Playwright, auditoría bilingüe (`ES`/`EN`) y pruebas de estrés concurrentes simulando feriados de alta demanda. | Reporte de QA aprobado con 100 % de pruebas críticas superadas y tiempos de respuesta dentro de SLA. |
| **Semana 16** | Sprint 8 | Despliegue en Producción (Go-Live) | Aprovisionamiento del entorno productivo con SSL/TLS 1.3, respaldos automáticos de PostgreSQL, monitoreo activo y entrega final de manuales de usuario y técnico. | **Hito H4 (Cierre Mes 4):** Sistema AlojaManta desplegado en producción y entregado formalmente. |

---

### 4. HITOS DE CONTROL Y ENTREGABLES DE CIERRE POR MES

| Código | Hito de Control | Momento de Evaluación | Criterio de Aceptación |
| :-: | :--- | :-: | :--- |
| **H1** | **Base de Datos, Seguridad y Catastro Oficial** | Fin del **Mes 1** (Semana 4) | 27 tablas en PostgreSQL, login RBAC de 6 roles y CRUD de las 111 empresas (RUC) y 116 hoteles funcionando extremo a extremo. |
| **H2** | **Motor de Reservas ACID y Operación Hotelera PMS** | Fin del **Mes 2** (Semana 8) | Portal de huéspedes creando reservas reales sin sobreventa, Voucher PDF en 1 página y panel de Recepción operando Check-in/Check-out. |
| **H3** | **Pagos, Liquidaciones y Mensajería en Plataforma** | Fin del **Mes 3** (Semana 12) | 3 modalidades de pago operativas, motor de convenios/comisiones liquidando montos exactos y chat interno Huésped ↔ Hotel ↔ Superadmin activo. |
| **H4** | **Inteligencia Turística (BI), QA y Puesta en Producción** | Fin del **Mes 4** (Semana 16) | Reportes BI verificados, pruebas Playwright E2E y de carga superadas, y plataforma desplegada en servidor de producción. |
