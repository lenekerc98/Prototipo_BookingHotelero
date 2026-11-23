# Plan para la Implementación de la Siguiente Fase (Horizonte de 4 Meses)

**Proyecto:** Sistema de gestión de servicios operativos en establecimientos de alojamiento para la sostenibilidad turística del cantón Manta, Ecuador (CUP: `91880000.0000.390820`)  
**Plataforma:** AlojaManta · Sistema de Reservas Hoteleras (Cantón Manta, Ecuador)  
**Entregable:** Plan para la implementación de la siguiente fase (Entregable 12)  
**Horizonte estimado:** 4 meses (16 semanas relativas — sin fechas fijas de calendario)  
**Versión:** 1.0  

---

## 1. Propósito y Alcance de la Siguiente Fase

El prototipo navegable actual cumple el rol de **referencia funcional, visual y estructural validada** (Portal de Huéspedes, Panel Hotelero, Panel Administrativo Cantonal y esquema inicial de base de datos).

El objetivo de la siguiente fase, planificada a **4 meses (16 semanas)**, es **construir e implementar el producto real completo** —**Frontend productivo**, **Backend API** y **Base de Datos PostgreSQL 16+**—, ejecutar pruebas integrales de calidad y seguridad, validar la operación mediante un piloto controlado con establecimientos reales de Manta y efectuar la **subida a producción**.

> **Nota sobre calendarización:** El cronograma se presenta exclusivamente en **meses y semanas relativas (Mes 1 a Mes 4 / Semanas 1 a 16)**, sin fechas de calendario fijas, con el fin de adaptarse al inicio efectivo del desarrollo, los tiempos de validación con hoteles piloto y la ventana acordada de salida a producción.

> **Alcance de comprobantes y tributación:** AlojaManta **no emite ni valida facturas tributarias**. La plataforma genera vouchers/comprobantes internos de reserva y cobro, mientras que cada establecimiento emite su propia factura o comprobante comercial al huésped mediante su sistema propio, pudiendo registrar la referencia del documento dentro de AlojaManta para control y trazabilidad.

---

## 2. Cronograma Estimado (4 Meses · 16 Semanas)

```mermaid
flowchart LR
    M1["Mes 1 (Sem 1-4): Arquitectura, BD PostgreSQL, Auth y Admin (Back + Front)"] --> M2["Mes 2 (Sem 5-8): Portal Huesped, Motor de Reservas, Hotel y Pagos (Back + Front)"]
    M2 --> M3["Mes 3 (Sem 9-12): Analitica BI, Mensajeria Interna y QA Integral"]
    M3 --> M4["Mes 4 (Sem 13-16): Piloto con Hoteles y Subida a Produccion"]
```

| Mes | Semanas | Fase | Alcance Principal (Frontend + Backend + Infraestructura) | Prioridad |
| :---: | :---: | :--- | :--- | :---: |
| **Mes 1** | Sem 1 – 2 | **Fase 1** | Arquitectura productiva, entornos, PostgreSQL 16+, RLS y carga ETL de 116 hoteles | **P0 · Crítica** |
| **Mes 1** | Sem 3 – 4 | **Fase 2** | **Back + Front:** Autenticación real (Argon2id), RBAC multi-hotel, Panel Admin, CRUD hoteles y auditoría | **P0 · Crítica** |
| **Mes 2** | Sem 5 – 6 | **Fase 3** | **Back + Front:** Portal de huéspedes, mapa por zonas/POIs, motor ACID de cupos, tarifas e impuestos | **P0 · Crítica** |
| **Mes 2** | Sem 7 – 8 | **Fase 4** | **Back + Front:** Operación hotelera (recepción), pasarela real de pagos, liquidación B2B y vouchers PDF | **P0 · Crítica** |
| **Mes 3** | Sem 9 – 10 | **Fase 5** | **Back + Front:** Analítica BI en vivo, correos transaccionales, mensajería interna y optimización | **P1 · Alta** |
| **Mes 3** | Sem 11 – 12 | **Fase 6** | **QA Integral:** pruebas unitarias, integración API, E2E Playwright, carga/concurrencia y seguridad | **P0 · Crítica** |
| **Mes 4** | Sem 13 – 14 | **Fase 7** | **Piloto (UAT):** validación con hoteles reales de Manta, datos/fotos verificadas y capacitación | **P1 · Alta** |
| **Mes 4** | Sem 15 – 16 | **Fase 8** | **Subida a Producción:** despliegue Front + Back + BD, HTTPS/CSP, backups, monitoreo y *hypercare* | **P0 · Crítica** |

---

## 3. Desglose Detallado por Fases y Actividades

### Mes 1 (Semanas 1 – 4) · Arquitectura, Base de Datos e Identidad (Back + Front)

#### Fase 1 · Definiciones Técnicas, Infraestructura Base y PostgreSQL 16+ (Semanas 1 – 2)
* **Prioridad:** P0 (Crítica)
* **Actividades:**
  1. Cerrar definiciones de arranque: stack productivo definitivo (recomendado: **Frontend React + TypeScript + Vite** modular y **Backend Node.js 22 + TypeScript + Fastify/NestJS + Prisma/Drizzle**), proveedor de pasarela ecuatoriana (PayPhone / Kushki / Datafast), política de cancelación y horario de llegada por hotel.
  2. Configurar repositorios, estructura productiva de Frontend y Backend, flujo Git, pipeline de CI (lint, tipado, pruebas y compilación) y entornos aislados de **Desarrollo** y **Staging** con Docker.
  3. Desplegar **PostgreSQL 16+** con migraciones versionadas basadas en [schema_database_alojamanta_postgresql.sql](../schema_database_alojamanta_postgresql.sql) (7 parroquias de Manta, multi-sucursal por `empresa_propietaria` + `codigo_sucursal`, convenio 0% / retención de comisión, cuota mensual por habitación y `motivo_viaje_otro`).
  4. Habilitar políticas **Row-Level Security (RLS)** multi-tenant por establecimiento y ejecutar la carga inicial ETL del catastro de **116 establecimientos** desde [seed_116_hoteles_manta.sql](../seed_116_hoteles_manta.sql).
* **Dependencias:** Aprobación del alcance, definición del servidor/nube y validación del catastro inicial por la contraparte.
* **Resultados esperados:** Entornos Desarrollo/Staging operativos, proyectos base de Frontend y Backend inicializados y PostgreSQL poblado con aislamiento multi-tenant.
* **Criterios de aceptación:**
  * Migraciones ejecutables en limpio sin errores de clave duplicada en sucursales con mismo RUC.
  * 116 establecimientos, 7 parroquias, roles, permisos y tipos de habitación consultables vía SQL con respaldo inicial verificado.

#### Fase 2 · Identidad Real (RBAC), Administración Cantonal y Auditoría (Semanas 3 – 4)
* **Prioridad:** P0 (Crítica)
* **Actividades:**
  1. **Backend:** Desarrollar API de autenticación segura (`login`, `logout`, `session`, recuperación de contraseña) con hashing **Argon2id**, cookies `HttpOnly; Secure; SameSite=Lax` y bloqueo temporal ante intentos fallidos.
  2. **Backend:** Implementar autorización RBAC en servidor para los 5 roles (**Superadministrador Cantonal**, **Administrador de Hotel**, **Recepción**, **Revenue Manager** y **Auditor de solo lectura**) con asignación multi-hotel (`usuario_hotel_acceso`), CRUD de hoteles/usuarios y escritura inmutable en `bitacora_auditoria` (IP real + consentimiento LOPDP) y `log_errores_sistema`.
  3. **Frontend:** Construir la arquitectura productiva del cliente web (enrutamiento real por vistas, manejo de sesión y estado de servidor, tema claro/oscuro, bilingüe ES/EN) y las pantallas productivas de **Inicio de Sesión**, **Gestión de Hoteles (4 pestañas)**, **Usuarios y Accesos Multi-Hotel** y **Auditoría / Log de Errores**, eliminando credenciales de prueba del navegador.
* **Dependencias:** Fase 1 finalizada.
* **Resultados esperados:** Módulo de identidad, permisos y administración cantonal operando de extremo a extremo contra PostgreSQL.
* **Criterios de aceptación:**
  * Un usuario del Hotel A recibe `403 Forbidden` al intentar consultar o modificar recursos del Hotel B vía API.
  * El rol `Auditor` solo puede leer; cualquier operación de escritura es rechazada por el servidor.

---

### Mes 2 (Semanas 5 – 8) · Producto Core: Portal de Huéspedes, Reservas, Hotel y Pagos (Back + Front)

#### Fase 3 · Portal Público, Mapa Interactivo y Motor Transaccional de Reservas (Semanas 5 – 6)
* **Prioridad:** P0 (Crítica)
* **Actividades:**
  1. **Backend:** Desarrollar API de catálogo público, búsqueda y filtrado por **zonas y puntos de interés de Manta**, disponibilidad noche a noche (`cupo_diario_habitacion`), gestión de habitaciones, tarifas por temporada y *Stop Sell*.
  2. **Backend:** Desarrollar creación atómica de reservas (`POST /api/reservations`) con bloqueo pesimista transaccional (`SELECT ... FOR UPDATE`), recálculo obligatorio en servidor de **IVA (15% u 8% en feriado)**, **10% de servicio turístico** cuando aplique, **Tasa de Pernoctación GAD Manta (USD 2.50/noche)**, y reglas de vencimiento de solicitudes (24h con liberación de cupo y atención directa en llegadas menores a 24h).
  3. **Frontend:** Construir el **Portal de Huéspedes productivo** (buscador unificado, mapa interactivo con agrupación y puntos de interés, ficha del alojamiento, flujo completo de reserva paso a paso, sección *Mi cuenta* y consulta de reservas) y el módulo hotelero de **Tipos de Habitación y Tarifas por Temporada**.
* **Dependencias:** Fase 2 finalizada y reglas comerciales de vencimiento/cancelación ratificadas.
* **Resultados esperados:** Portal público y motor de reservas operando sobre inventario real en base de datos, sin dependencia de `localStorage`.
* **Criterios de aceptación:**
  * Con 10 solicitudes simultáneas sobre el último cupo disponible de una fecha, exactamente 1 se registra/aparta y 9 reciben rechazo controlado.
  * Cualquier intento de alterar precios o impuestos desde el cliente es ignorado y recalculado en el servidor.

#### Fase 4 · Panel de Recepción, Pasarela de Pagos Real, Liquidación B2B y Vouchers (Semanas 7 – 8)
* **Prioridad:** P0 (Crítica)
* **Actividades:**
  1. **Backend:** Integrar la pasarela ecuatoriana seleccionada (*Hosted Checkout* / tokenización) y endpoint `POST /api/webhooks/payments` con verificación criptográfica de firma e idempotencia (`idempotency_key`).
  2. **Backend:** Implementar la gestión operativa de recepción (aceptar, rechazar, validar llegada, registrar cobro presencial y número de comprobante comercial propio del hotel con historial), además del ciclo de **liquidación B2B** (convenio 0%, comisión retenida, cuota mensual por habitación y Tarjeta Virtual VCC con auditoría de acceso).
  3. **Frontend:** Construir el **Checkout conectado a la pasarela**, la **Bandeja de Reservas**, **Modal de Recepción y Cobros**, **Directorio de Huéspedes**, **Comprobantes y Vouchers** (con impresión/descarga PDF limpia en 1 hoja) y vista de conciliación financiera del establecimiento.
* **Dependencias:** Fase 3 finalizada y credenciales de ambiente *sandbox* (pruebas) de la pasarela entregadas.
* **Resultados esperados:** Flujo financiero completo (reserva → pago → validación en recepción → comprobante/liquidación) operando en Staging.
* **Criterios de aceptación:**
  * Webhooks duplicados o sin firma válida son rechazados sin duplicar cobros ni reservas.
  * El huésped nunca recibe en las respuestas del API datos internos de liquidación o conciliación B2B del hotel.

---

### Mes 3 (Semanas 9 – 12) · Analítica BI, Comunicación Interna, Optimización y QA Integral

#### Fase 5 · Analítica BI Real, Notificaciones, Mensajería Interna y Rendimiento (Semanas 9 – 10)
* **Prioridad:** P1 (Alta)
* **Actividades:**
  1. **Backend:** Construir API de analítica conectado a las vistas SQL de PostgreSQL (**ADR**, **ALOS**, **Lead Time**, ocupación, ingresos cobrados vs. pendientes, procedencia, motivo de viaje incluyendo `Otro` y desempeño por parroquia).
  2. **Backend:** Implementar envío de correos transaccionales (confirmación, voucher, cambios de estado, recordatorios y alertas al hotel) y el módulo de **mensajería interna del portal** (comunicación Huésped ↔ Hotel / Soporte) con persistencia en base de datos y estado de lectura.
  3. **Frontend:** Construir los **Tableros BI (Panel General y Métricas e Ingresos)**, la interfaz de **Mensajería Interna** (notificaciones de no leídos + bandeja/chat en portal y panel) y optimizar rendimiento con *code splitting* (`React.lazy`), caché de peticiones y carga diferida de imágenes y mapas.
* **Dependencias:** Fases 3 y 4 finalizadas; servicio de correo transaccional (SMTP/API) y almacenamiento de imágenes habilitados.
* **Resultados esperados:** Producto funcionalmente completo (Front + Back + BD) listo para certificación QA.
* **Criterios de aceptación:**
  * Todos los indicadores BI reflejan exactamente los movimientos reales de PostgreSQL respetando el alcance de cada rol.
  * El peso de carga inicial del Frontend productivo queda optimizado por módulos y los mensajes internos se sincronizan correctamente entre portal y panel.

#### Fase 6 · QA Integral, Pruebas de Concurrencia, Seguridad y Estabilización (Semanas 11 – 12)
* **Prioridad:** P0 (Crítica)
* **Actividades:**
  1. Ejecutar pruebas automatizadas integrales: **unitarias** (reglas de negocio, impuestos, disponibilidad), **integración API** (endpoints, transacciones, webhooks) y **E2E con Playwright** cubriendo los recorridos reales sobre Front + Back + PostgreSQL (portal, mapa, reserva, pago *sandbox*, voucher PDF, recepción, usuarios, hoteles, mensajería, ES/EN y móvil).
  2. Ejecutar **pruebas de carga y concurrencia** (picos de consultas y reservas simultáneas en feriados) para verificar tiempos de respuesta y ausencia de sobreventa.
  3. Ejecutar **pruebas negativas de seguridad**: aislamiento multi-tenant, escalación de roles, inyección, *rate limiting*, validación de sesiones y verificación LOPDP.
  4. Corregir todos los hallazgos P0 y P1 detectados y generar la versión candidata a piloto (*Release Candidate*).
* **Dependencias:** Fases 1 a 5 integradas en Staging.
* **Resultados esperados:** Producto estable, verificado y auditado, sin defectos críticos ni altos pendientes.
* **Criterios de aceptación:**
  * 0 hallazgos P0/P1 abiertos en seguridad, integridad de datos o pagos.
  * 100% de la suite crítica automatizada (lint, tipado, unitarias, integración y E2E) en verde.

---

### Mes 4 (Semanas 13 – 16) · Piloto Controlado con Hoteles y Subida a Producción

#### Fase 7 · Piloto Controlado (UAT), Datos Reales y Capacitación (Semanas 13 – 14)
* **Prioridad:** P1 (Alta)
* **Actividades:**
  1. Incorporar un grupo piloto representativo de establecimientos de Manta (5 a 10 hoteles/hostales de distintas parroquias y categorías) en el ambiente de preproducción.
  2. Cargar información comercial verificada de los hoteles piloto: fotografías reales, descripciones, horarios de llegada, tarifas vigentes, políticas y datos comerciales.
  3. Ejecutar pruebas de aceptación de usuario (**UAT**) junto con administradores, recepcionistas y supervisión cantonal; impartir capacitación práctica y entregar el **Manual Técnico** y **Manual de Usuario** actualizados del producto final.
  4. Aplicar ajustes menores de usabilidad y correcciones derivadas del piloto antes de congelar la versión de producción.
* **Dependencias:** Fase 6 aprobada y coordinación con los establecimientos piloto por la contraparte.
* **Resultados esperados:** Validación real por usuarios finales del sector hotelero y actas de conformidad UAT.
* **Criterios de aceptación:**
  * Los establecimientos piloto operan de forma autónoma el ciclo completo (configurar tarifas/cupos, gestionar reservas, validar llegadas, registrar cobros/comprobantes y revisar reportes).

#### Fase 8 · Subida a Producción (*Go-Live*), Monitoreo y *Hypercare* (Semanas 15 – 16)
* **Prioridad:** P0 (Crítica)
* **Actividades:**
  1. Preparar y endurecer el servidor/nube de producción: configuración de dominio, certificado **HTTPS/TLS**, proxy inverso Nginx con política **CSP** compatible con mapas y pasarela, *rate limiting*, firewall y secretos fuera del código.
  2. Desplegar el **Frontend compilado**, el **Backend API** y la **Base de Datos PostgreSQL** en producción con credenciales reales de pasarela y correo transaccional.
  3. Configurar **respaldos automáticos diarios cifrados** de PostgreSQL y ejecutar un **simulacro documentado de restauración** previo a la apertura pública.
  4. Activar monitoreo de disponibilidad, alertas de rendimiento y revisión de `log_errores_sistema`, habilitando la salida progresiva (*go-live*) con los hoteles piloto verificados y sumando gradualmente al resto del catastro.
  5. Ejecutar una ventana de soporte intensivo post-lanzamiento (*hypercare*) durante la última semana para estabilizar la operación real y suscribir el acta de cierre.
* **Dependencias:** Aprobación UAT de Fase 7, credenciales productivas de pasarela/correo y dominio/infraestructura productiva habilitados.
* **Resultados esperados:** AlojaManta (Frontend + Backend + PostgreSQL) operando en vivo en producción, monitoreado y respaldado.
* **Criterios de aceptación:**
  * Plataforma publicada y verificada vía HTTPS con monitoreo activo y prueba de restauración de backup exitosa.
  * Operación real estable con primeras reservas atendidas sin incidentes críticos durante el período de *hypercare*.

---

## 4. Responsables y Recursos Requeridos

### Roles y Responsabilidades

| Rol | Responsabilidad Principal | Fases Clave |
| :--- | :--- | :--- |
| **Líder Técnico / Arquitecto** | Arquitectura Front/Back/BD, seguridad RLS/RBAC, revisiones técnicas y control de entregas | Fases 1, 2, 3, 6, 8 |
| **Desarrollador Backend** | API REST, PostgreSQL, transacciones ACID, pasarela/webhooks, liquidaciones, BI y mensajería | Fases 1, 2, 3, 4, 5 |
| **Desarrollador Frontend** | Construcción productiva del portal, mapa, panel hotelero, panel admin, BI, mensajería y PDF | Fases 2, 3, 4, 5, 7 |
| **Especialista QA / Seguridad** | Plan de pruebas, automatización Vitest/Playwright, pruebas de carga y pruebas negativas RBAC | Fases 3, 6, 7 |
| **DevOps / Infraestructura** | Docker, CI/CD, entornos Staging/Producción, HTTPS/CSP, monitoreo, backups y despliegue | Fases 1, 6, 8 |
| **Contraparte Institucional / Hoteles Piloto** | Decisiones de negocio, gestión ante pasarela, convocatoria de piloto, UAT y aprobación final | Fases 1, 4, 7, 8 |

### Recursos Técnicos Requeridos
* **Infraestructura:** Ambientes separados de **Staging** (mín. 2 vCPU / 4 GB RAM) y **Producción** (mín. 4 vCPU / 8 GB RAM, almacenamiento SSD y PostgreSQL 16+ dedicado o gestionado).
* **Servicios de terceros:** Pasarela de pagos ecuatoriana (*sandbox* y producción), servicio de correo transaccional con dominio autenticado (SPF/DKIM), dominio + SSL/TLS, almacenamiento de imágenes (bucket S3 o equivalente) y almacenamiento externo para respaldos cifrados.
* **Herramientas de ingeniería:** Repositorio Git con ramas protegidas, CI/CD automatizado y monitoreo de disponibilidad y errores.

---

## 5. Gestión de Riesgos y Plan de Mitigación

| Riesgo | Probabilidad | Impacto | Plan de Mitigación |
| :--- | :---: | :---: | :--- |
| **Atraso en habilitación de credenciales productivas de la pasarela** | Alta | Alto | Iniciar el trámite en la **Semana 1**; desarrollar y certificar todo el flujo sobre *sandbox* y mantener habilitada la operación con cobro presencial en recepción como respaldo inicial. |
| **Información o fotos desactualizadas en el catastro de 116 hoteles** | Alta | Medio | Lanzamiento progresivo: publicar en producción primero a los hoteles piloto verificados y mantener el resto en estado `PAUSADO`/`PENDIENTE` hasta validar sus datos reales. |
| **Sobreventa bajo alta concurrencia (feriados en Manta)** | Media | Crítico | Bloqueo pesimista transaccional (`SELECT ... FOR UPDATE`) noche a noche en PostgreSQL y pruebas obligatorias de concurrencia en Fase 6. |
| **Curva de adopción en establecimientos pequeños** | Media | Medio | Piloto guiado en Semanas 13–14, capacitación práctica por rol, manuales claros y acompañamiento *hypercare* en la Semana 16. |
| **Riesgos de acceso cruzado entre hoteles o datos personales (LOPDP)** | Baja | Crítico | Hashing Argon2id, cookies `HttpOnly`, políticas RLS en PostgreSQL, pruebas negativas de seguridad en Fase 6 y auditoría inmutable en servidor. |
| **Crecer el alcance durante el desarrollo sin control** | Media | Alto | Congelar el alcance por fase; cualquier nueva funcionalidad no prevista se registra para una iteración posterior (V1.1) para proteger el horizonte de 4 meses. |

---

## 6. Entregables de Salida (Cierre del Mes 4)

1. **Producto AlojaManta en Producción:** Frontend productivo (Portal de Huéspedes, Panel Hotelero y Panel Cantonal), Backend API y Base de Datos PostgreSQL 16+ desplegados y operativos.
2. **Repositorio Productivo y Migraciones:** Código fuente completo de Frontend y Backend, migraciones SQL, scripts ETL y configuración de despliegue (Docker/Nginx).
3. **Reporte de QA, Seguridad y Respaldos:** Evidencia de pruebas automatizadas, prueba de concurrencia, validación de permisos multi-tenant y simulacro de restauración de backups.
4. **Documentación Definitiva y Cierre:** Manual Técnico productivo, Manual de Usuario por rol, evidencia de capacitación piloto y actas de aceptación UAT y *go-live*.
