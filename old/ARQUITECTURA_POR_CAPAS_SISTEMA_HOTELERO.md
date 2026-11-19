# Arquitectura por Capas del Sistema de Reservas Hoteleras
## Plataforma de Gestión y Comercialización Hotelera (Cantón Manta, Ecuador)
**Código Único de Proyecto (CUP):** 91880000.0000.390820  
**Estándar Arquitectónico:** N-Tier Layered Architecture (Arquitectura por Capas Estrictas)  
**Alcance:** 116 establecimientos de hospedaje adscritos al Catastro Turístico Oficial del Cantón Manta (2026)

---

> [!NOTE]
> Este documento técnico define la arquitectura de software estructurada en **capas jerárquicas e independientes**, diseñada específicamente para un **Motor de Reservas Web y Extranet Operativa (No-PMS)**. Su propósito es garantizar alta disponibilidad, aislamiento multi-tenant estricto entre establecimientos, transacciones ACID para evitar sobreventas de cupos web y pleno cumplimiento del marco tributario del SRI y la Ley Orgánica de Protección de Datos Personales (LOPDP Ecuador).

---

## 1. Principios de Diseño de la Arquitectura por Capas

El sistema adopta el patrón de **Arquitectura en N-Capas (N-Tier)** bajo las siguientes directrices de ingeniería:

1. **Separación de Responsabilidades (*Separation of Concerns - SoC*):** Cada capa resuelve un conjunto delimitado y homogéneo de problemas (presentación visual, enrutamiento API, reglas de negocio hotelero, integraciones externas, acceso a datos y almacenamiento).
2. **Acoplamiento Débil y Alta Cohesión (*Loose Coupling & High Cohesion*):** Las capas interactúan a través de interfaces y contratos de datos bien definidos (DTOs - *Data Transfer Objects*). Ninguna capa superior depende de los detalles de implementación de las capas inferiores.
3. **Flujo Unidireccional Estricto (*Top-Down Execution*):** Las peticiones fluyen de forma descendente. La Capa de Presentación invoca a la Capa de Servicios/API; esta delega a la Capa de Negocio, la cual coordina la persistencia a través de la Capa de Acceso a Datos.
4. **Componentes Transversales (*Cross-Cutting Concerns*):** La seguridad (autenticación JWT y RBAC), la auditoría de eventos inalterable (LOPDP) y el manejo centralizado de excepciones operan como módulos transversales aplicables a todas las capas.

---

## 2. Diagrama General de la Arquitectura por Capas

```mermaid
graph TD
    subgraph CAPA_1 ["CAPA 1: PRESENTACIÓN (Frontend UI)"]
        UI_GUEST["Portal Web Huéspedes<br/>(Búsqueda, Tarifas, Guest Checkout)"]
        UI_HOTEL["Extranet Operativa Hotel<br/>(Bandeja Reservas, Cupos, Vouchers)"]
        UI_ADMIN["Consola Superadmin Cantonal<br/>(Catastro 116 Hoteles, Métricas)"]
    end

    subgraph CAPA_2 ["CAPA 2: SERVICIOS Y API GATEWAY (Service Layer)"]
        API_GATEWAY["API Gateway & Enrutador RESTful<br/>(HTTPS / JSON / OpenAPI)"]
        MW_AUTH["Middleware Autenticación & RBAC<br/>(Tokens JWT Bearer)"]
        MW_VALID["Middleware Validación de Esquemas<br/>(DTOs & Sanitización)"]
    end

    subgraph CAPA_3 ["CAPA 3: LÓGICA DE NEGOCIO (Business Logic Layer - BLL)"]
        BIZ_RES["Gestor de Reservas & Disponibilidad"]
        BIZ_CUPOS["Control Atómico de Cupos (Anti-Sobreventa)"]
        BIZ_TAX["Motor Fiscal SRI (IVA 15%/8% + 10% Servicio)"]
        BIZ_HUESPED["Validador Identidad (Cédula / RUC / Pasaporte)"]
        BIZ_VOUCHER["Generador & Validador de Vouchers"]
    end

    subgraph CAPA_4 ["CAPA 4: INTEGRACIONES EXTERNAS (External Integration Layer)"]
        INT_PAY["Adaptador Pasarelas Digitales<br/>(PayPhone, DeUna, Kushki)"]
        INT_NOTIF["Adaptador Notificaciones<br/>(WhatsApp Cloud API, Email SMTP)"]
    end

    subgraph CAPA_5 ["CAPA 5: ACCESO A DATOS (Data Access Layer - DAL)"]
        DAL_REPO["Repositorios Tipados & Unit of Work"]
        DAL_RLS["Filtro Multi-Tenant Automático (Tenant Context)"]
        DAL_TX["Gestor de Transacciones ACID & Bloqueos Pesimistas"]
    end

    subgraph CAPA_6 ["CAPA 6: PERSISTENCIA (Database Tier)"]
        DB_PG[("PostgreSQL 16+ Relacional<br/>(Row Level Security, Índices B-Tree, Constraints)")]
    end

    subgraph TRANSVERSAL ["CAPA TRANSVERSAL: SEGURIDAD, AUDITORÍA Y LOPDP"]
        SEC_AUDIT["Bitácora Inalterable LOPDP (Auditoría Forense)"]
        SEC_CRYPTO["Cifrado AES-256 & Hashing BCrypt"]
    end

    %% Conexiones entre capas descendentes
    UI_GUEST -->|HTTPS / REST| API_GATEWAY
    UI_HOTEL -->|HTTPS / REST + JWT| API_GATEWAY
    UI_ADMIN -->|HTTPS / REST + JWT| API_GATEWAY

    API_GATEWAY --> MW_AUTH
    MW_AUTH --> MW_VALID
    MW_VALID --> BIZ_RES
    MW_VALID --> BIZ_CUPOS
    MW_VALID --> BIZ_TAX
    MW_VALID --> BIZ_HUESPED
    MW_VALID --> BIZ_VOUCHER

    BIZ_RES --> INT_PAY
    BIZ_RES --> INT_NOTIF
    BIZ_RES --> DAL_REPO
    BIZ_CUPOS --> DAL_TX
    BIZ_HUESPED --> DAL_REPO
    BIZ_VOUCHER --> DAL_REPO

    DAL_REPO --> DAL_RLS
    DAL_TX --> DAL_REPO
    DAL_RLS --> DB_PG

    %% Integraciones transversales
    MW_AUTH -.-> SEC_CRYPTO
    BIZ_RES -.-> SEC_AUDIT
    BIZ_VOUCHER -.-> SEC_AUDIT
    DAL_TX -.-> SEC_AUDIT
```

---

## 3. Desglose Detallado de Cada Capa

### 3.1 Capa 1: Capa de Presentación (*Presentation Tier / Frontend UI*)

Es la interfaz responsable de capturar la interacción de los usuarios y renderizar la información de manera responsiva, clara y sin recargas de página.

* **Tecnología Implementada:** React 19, TypeScript 5.7, Tailwind CSS v4, Vite 8.
* **Componentes Principales:**
  1. **Portal Web para Huéspedes (`GuestPage.tsx`):**
     * Selector de fechas de entrada/salida y aforo de huéspedes.
     * Catálogo visual de establecimientos y tipos de habitación por parroquias de Manta.
     * Selector dinámico condicional de documento oficial: **Cédula (10 dígitos)**, **RUC (13 dígitos + Razón Social obligatoria)** o **Pasaporte (alfanumérico de 6 a 20 caracteres + país emisor)**.
     * Desglose transparente de tarifas: Subtotal, recargo por planes de tarifa, desglose de IVA (15% u 8% por Decreto) y 10% de Servicio Turístico (si el hotel lo grava).
     * Módulo de *Guest Checkout* o acceso con cuenta propia.
     * Generación y visualización del **Voucher Digital Oficial** con Código de Reserva y PIN de autenticación.
  2. **Extranet Operativa del Hotel (`App.tsx`):**
     * **Bandeja de Reservas:** Tablero Kanban/listado de reservas en tiempo real con alertas sonoras inmediatas ante nuevas reservas web (`reproducirSonidoNuevaReserva`).
     * **Validación de Vouchers:** Módulo de canje inmediato por Código de Reserva cuando el huésped arriba al hotel.
     * **Control de Cupos Web:** Matriz ágil (`+` / `-`) para abrir o cerrar cupos disponibles para venta web sin fricción.
     * **Revenue & Tarifas:** Configuración de precios base, temporadas (Baja, Media, Alta) y conmutador rápido de emergencia para IVA 8% ante feriados decretados.
     * **Directorio de Huéspedes:** Fichas de registro con historial de estancias, contacto de emergencia y cumplimiento de privacidad.
  3. **Módulo Superadministrador Cantonal:**
     * Catastro oficial de los 116 establecimientos de Manta clasificados por modalidad (Hostal, Hotel, Hostería) y categoría de estrellas.
     * Conmutador global de sugerencia de IVA al 8% para feriados cantonales o nacionales.
     * Auditoría general y métricas consolidadas de demanda turística cantonal.

---

### 3.2 Capa 2: Capa de Servicios y API Gateway (*Service Tier / API Gateway*)

Constituye la puerta de entrada segura y unificada a todos los servicios del backend. Recibe las peticiones HTTP/REST, las valida sintácticamente y autentica las credenciales antes de reenviarlas a la lógica de negocio.

* **Tecnología Base:** ASP.NET Core 8/9 Web API / Node.js Express/NestJS estructurado sobre protocolo HTTP/2 y TLS 1.3.
* **Funciones Clave:**
  1. **Enrutamiento y Controladores REST:**
     * `POST /api/v1/reservas`: Solicitud y registro de reserva web.
     * `POST /api/v1/reservas/{id}/validar-voucher`: Validación y canje en mostrador.
     * `GET  /api/v1/hoteles/{id}/disponibilidad`: Consulta de cupos por fechas.
     * `PUT  /api/v1/hoteles/{id}/cupos`: Actualización de inventario web diario.
     * `POST /api/v1/pagos/intencion`: Generación de token y orden de cobro digital.
  2. **Autenticación y Autorización Basada en Roles (RBAC):**
     * Emisión y validación de tokens criptográficos **JSON Web Tokens (JWT)** con tiempo de expiración configurable.
     * Verificación estricta de los 5 roles del sistema (`Superadmin`, `Admin Hotel`, `Revenue Manager`, `Operador Reservas`, `Cliente Web`).
  3. **Validación de Esquemas y DTOs:**
     * Validación de tipos, formatos y longitudes de campos en los payloads de entrada antes de alcanzar la capa de dominio.
  4. **Políticas de Seguridad de Red:**
     * Restricción de orígenes cruzados (**CORS**) limitados a los dominios autorizados de la plataforma.
     * Limitación de tasa de solicitudes (**Rate Limiting**) para mitigar ataques de denegación de servicio (DDoS) o escaneos automáticos de disponibilidad.

---

### 3.3 Capa 3: Capa de Lógica de Negocio (*Business Logic Layer - BLL*)

Es el núcleo (*core*) del sistema. Contiene las reglas operativas, tributarias y comerciales del sector hotelero de Manta, completamente aisladas de la base de datos y de la interfaz de usuario.

```mermaid
flowchart TD
    A[Petición Validada en Capa 2] --> B{Tipo de Operación}

    B -->|Crear Reserva Web| C[Gestor de Reservas]
    B -->|Validar Documento| D[Validador de Identidad]
    B -->|Calcular Liquidación| E[Motor Fiscal Ecuatoriano]
    B -->|Ajustar Disponibilidad| F[Controlador de Cupos Web]
    B -->|Canje en Mostrador| G[Validador de Voucher]

    C --> C1[Verifica Cupos en Fechas]
    C1 --> C2[Ejecuta Bloqueo Transaccional]
    C2 --> C3[Calcula Importes con Motor Fiscal]
    C3 --> C4[Genera Código RES-XXXXX y PIN]

    D --> D1{Tipo Documento}
    D1 -->|CÉDULA| D2[Algoritmo Módulo 10 - 10 dígitos numéricos]
    D1 -->|RUC| D3[Algoritmo Módulo 11 - 13 dígitos + Razón Social Obligatoria]
    D1 -->|PASAPORTE| D4[Alfanumérico 6-20 carácteres + País emisor]

    E --> E1[Aplica Tarifa Base x Noches x Temporada]
    E1 --> E2[Determina IVA: 15% Ordinario u 8% Decreto Feriado]
    E2 --> E3[Evalúa Switch 10% Servicio Art. 41 Ley Turismo]
```

#### Módulos de la Capa de Negocio:
1. **Control de Cupos y Prevención de Sobreventas (*Anti-Sobreventa Engine*):**
   * El sistema no gestiona asignaciones físicas de habitaciones en el motor web; comercializa **Cupos por Tipo de Habitación** (*Allotments*).
   * Al procesar una reserva, la lógica descuenta atómicamente el cupo disponible para cada fecha del rango (`fecha_entrada` hasta `fecha_salida - 1 día`).
2. **Motor Fiscal SRI Ecuador:**
   * Aplica la tarifa general del **15% de IVA** o conmuta al **8% de IVA** de forma automática cuando el rango de fechas coincide con un feriado turístico decretado por el Ejecutivo.
   * Evalúa el parámetro `aplica_servicio_10` de cada hotel: si está activo, añade el recargo de propina legal del 10% regulado por el Art. 41 de la Ley de Turismo; si el hotel es un hostal o decide no cobrarlo, dicho valor se emite estrictamente en $0.00$.
3. **Validador de Documentación de Huéspedes:**
   * **Cédula:** Valida longitud exacta de 10 dígitos numéricos y algoritmo de dígito verificador.
   * **RUC:** Valida 13 dígitos numéricos terminados en `001` y exige de forma obligatoria la **Razón Social** del contribuyente para fines de facturación corporativa.
   * **Pasaporte:** Valida estructura alfanumérica de 6 a 20 caracteres y registra la nacionalidad del turista extranjero para el catastro estadístico cantonal.
4. **Motor de Vouchers Digitales:**
   * Genera el identificador único oficial (`RES-XXXXX`), un código PIN aleatorio de seguridad y la fecha límite de cancelación conforme a las políticas del plan de tarifa contratado.

---

### 3.4 Capa 4: Capa de Integraciones Externas (*External Integration Layer*)

Aísla las dependencias con servicios y APIs de terceros mediante adaptadores e interfaces (*Adapter Pattern*), permitiendo cambiar de proveedor tecnológico sin tocar la lógica de negocio.

* **Conectores Implementados:**
  1. **Pasarelas de Cobro Digital Local:**
     * **PayPhone Ecuador:** Procesamiento con tarjeta de crédito/débito nacional e internacional en dólares estadounidenses (USD) bajo estándar 3D Secure.
     * **DeUna (Banco Pichincha):** Procesamiento de cobros directos interbancarios mediante código QR dinámico y débito inmediato.
     * **Kushki Pagos:** Liquidación de pagos digitales alternativos.
     * *Norma de Seguridad:* Cumplimiento estricto de **PCI-DSS**. El sistema jamás almacena números completos de tarjeta ni códigos CVV en la base de datos; opera exclusivamente con tokens de pago efímeros (*single-use tokens*).
  2. **Servicio de Mensajería y Notificaciones:**
     * **WhatsApp Cloud API:** Envío automático del resumen de reserva garantizada y enlace del Voucher Digital al número registrado del huésped.
     * **Servicio SMTP / Email Transaccional:** Envío del comprobante de confirmación en PDF al correo electrónico.

---

### 3.5 Capa 5: Capa de Acceso a Datos (*Data Access Layer - DAL*)

Encapsula todas las interacciones con la base de datos relacional. Garantiza que la lógica de negocio no escriba SQL directo ni gestione conexiones físicas manualmente.

* **Patrones Empleados:** Repositorio (*Repository Pattern*) y Unidad de Trabajo (*Unit of Work*).
* **Responsabilidades Clave:**
  1. **Aislamiento Multi-Tenant Automático:**
     * Inyecta de manera automática en todas las consultas de selección, inserción y actualización el identificador del hotel autenticado (`id_hotel`), garantizando que los usuarios de un hotel jamás accedan a registros de otro establecimiento adscrito.
  2. **Gestión de Transacciones ACID con Bloqueos Pesimistas:**
     * Para reservar cupos de habitaciones, el repositorio ejecuta sentencias con bloqueo a nivel de fila (`SELECT ... FOR UPDATE` sobre la tabla `cupo_fecha_tipo_habitacion`). Esto asegura que si dos turistas intentan reservar el último cupo en el mismo milisegundo, la base de datos atienda una solicitud y rechace ordenadamente la otra sin sobreventa.
  3. **Mapeo Objeto-Relacional:**
     * Mapeo fuertemente tipado de entidades de dominio a tablas relacionales mediante Entity Framework Core / Dapper.

---

### 3.6 Capa 6: Capa de Persistencia y Base de Datos (*Database Tier*)

Corresponde al motor de base de datos relacional donde reside toda la información estructurada, histórica y transaccional del sistema.

* **Motor:** **PostgreSQL 16+**.
* **Estructura y Capacidades de Almacenamiento:**
  * **Integridad Referencial:** Claves foráneas con restricciones estrictas de borrado (`ON DELETE RESTRICT` en reservas y pagos para auditoría contable).
  * **Restricciones de Dominio (*CHECK Constraints*):**
    * `chk_documento_cedula`: Verifica 10 dígitos numéricos en cédulas.
    * `chk_documento_ruc`: Verifica 13 dígitos numéricos y presencia obligatoria de razón social.
    * `chk_documento_pasaporte`: Verifica formato alfanumérico limpio de 6 a 20 caracteres.
  * **Seguridad a Nivel de Fila (*Row Level Security - RLS*):**
    * Políticas activas en PostgreSQL que impiden físicamente a una conexión de inquilino leer filas de otros hoteles, incluso si el query careciera de filtro explícito.
  * **Optimización de Índices:**
    * Índices B-Tree compuestos sobre `(id_hotel, fecha_entrada, fecha_salida)` para cotizaciones ultra rápidas (< 25 ms).
    * Índice único sobre `(tipo_documento, numero_documento)` en el directorio de huéspedes.

---

### 3.7 Capa Transversal: Seguridad, Auditoría y LOPDP (*Cross-Cutting Concerns*)

Esta capa no se ubica en un nivel jerárquico específico, sino que cruza transversalmente a todas las capas del sistema.

* **Componentes:**
  1. **Bitácora Inalterable de Auditoría LOPDP (`bitacora_auditoria`):**
     * Registra cada evento sensible: inicios de sesión, cambios de tarifas, conmutación de IVA 8%, emisión de reservas y validación de vouchers.
     * Almacena: `id_usuario`, `rol`, `modulo`, `accion`, `direccion_ip`, `fecha_hora` y `detalles`.
     * Las filas de auditoría son de solo inserción (*Append-Only*); no se permite modificación ni borrado lógico.
  2. **Criptografía y Protección de Datos:**
     * Contraseñas de usuarios protegidas con algoritmos de hashing adaptativos (**BCrypt** con factor de costo 12 o **Argon2id**).
     * Cifrado en reposo para datos sensibles de contacto del huésped.
  3. **Cumplimiento Normativo LOPDP:**
     * Gestión explícita del consentimiento del huésped en el momento de la reserva.
     * Procedimiento de anonimización de datos personales para solicitudes de derecho de supresión/olvido que no violen la custodia contable legal de 7 años dictaminada por el Código Tributario ecuatoriano.

---

## 4. Diagrama de Secuencia Transaccional entre Capas

A continuación se ilustra el flujo de una reserva garantizada atravesando todas las capas del sistema:

```mermaid
sequenceDiagram
    autonumber
    actor Huesped as Turista / Huésped
    participant UI as Capa 1: Presentación (React)
    participant API as Capa 2: API Gateway (REST)
    participant BLL as Capa 3: Negocio (Reservas/Tarifas)
    participant INT as Capa 4: Integración (PayPhone/DeUna)
    participant DAL as Capa 5: Acceso a Datos (DAL/RLS)
    participant DB as Capa 6: PostgreSQL 16
    participant AUD as Transversal: Auditoría LOPDP

    Huesped->>UI: Selecciona Fechas, Habitación y Completa Datos
    UI->>API: POST /api/v1/reservas (Payload JSON)
    
    activate API
    API->>API: Valida Token / DTO / Sanitización
    API->>BLL: CrearReservaWeb(DatosReservaDTO)
    
    activate BLL
    BLL->>BLL: Valida Cédula / RUC / Pasaporte
    BLL->>BLL: Aplica Motor Fiscal (IVA 15%/8% + Servicio 10%)
    
    BLL->>DAL: VerificarYBloquearCupos(idHotel, fechas, cantidad)
    activate DAL
    DAL->>DB: SELECT cupos FROM cupo_fecha WHERE ... FOR UPDATE
    DB-->>DAL: Cupos disponibles confirmados
    DAL-->>BLL: Disponibilidad bloqueada temporalmente
    deactivate DAL

    BLL->>INT: CrearOrdenCobro(MontoTotal, DatosTitular)
    activate INT
    INT-->>BLL: TokenTransaccionAprobada (Auth-ID)
    deactivate INT

    BLL->>DAL: PersistirReservaYDescontarCupos(ReservaEntity)
    activate DAL
    DAL->>DB: INSERT INTO reserva, UPDATE cupo_fecha (Transacción ACID)
    DB-->>DAL: Commit Transaccional Exitoso
    DAL-->>BLL: ID Reserva (RES-10482) Generado
    deactivate DAL

    BLL->>AUD: RegistrarEventoAuditoria("RESERVA_WEB_CONFIRMADA", RES-10482)
    AUD->>DB: INSERT INTO bitacora_auditoria

    BLL-->>API: ResultadoReservaDTO (Voucher, Totales, PIN)
    deactivate BLL

    API-->>UI: 201 Created (JSON con Voucher Digital)
    deactivate API

    UI->>Huesped: Muestra Voucher Oficial de Reserva Garantizada
```

---

## 5. Diagrama de Despliegue Físico por Capas (*Deployment View*)

La arquitectura por capas se despliega en infraestructura contenerizada mediante **Docker** y orquestación con **Docker Compose** o **Kubernetes**:

```mermaid
graph TB
    subgraph CLIENT_TIER ["Nivel de Clientes (Dispositivos)"]
        BROWSER_DESK["Navegador Web Escritorio<br/>(Recepción / Admin / Revenue)"]
        BROWSER_MOB["Navegador Móvil / Smartphone<br/>(Turistas y Huéspedes)"]
    end

    subgraph EDGE_TIER ["Nivel Perimetral y Proxy Inverso"]
        NGINX_PROXY["Nginx Reverse Proxy / Load Balancer<br/>• Terminación SSL/TLS 1.3<br/>• Compresión Gzip/Brotli<br/>• Caché de estáticos"]
    end

    subgraph APP_CONTAINERS ["Nivel de Contenedores de Aplicación (Docker)"]
        subgraph FRONTEND_NODE ["Contenedor 1: frontend-service"]
            WEB_SERVER["Nginx Alpine (Servidor Web Estáticos)<br/>Bundle SPA React 19 optimizado"]
        end

        subgraph BACKEND_NODE ["Contenedor 2: backend-api-service"]
            API_APP["ASP.NET Core 8 Web API / Node.js Runtime<br/>Kestrel / PM2 Cluster Mode<br/>Workers concurrentes"]
        end
    end

    subgraph DATA_TIER ["Nivel de Persistencia y Almacenamiento"]
        subgraph DB_NODE ["Contenedor 3: postgres-database"]
            PG_ENGINE["PostgreSQL 16 Engine<br/>• Puerto 5432 aislado en red privada Docker<br/>• Max Connections: 150<br/>• Shared Buffers: 2GB"]
            STORAGE_VOL[("Volumen Persistente NVMe SSD<br/>/var/lib/postgresql/data")]
            PG_ENGINE --- STORAGE_VOL
        end
    end

    subgraph EXTERNAL_SERVICES ["Servicios Externos en la Nube"]
        GATEWAY_PAY["Pasarelas de Pago<br/>(API PayPhone / DeUna)"]
        GATEWAY_MAIL["Servidor SMTP / WhatsApp Cloud API"]
    end

    BROWSER_DESK -->|HTTPS 443| NGINX_PROXY
    BROWSER_MOB -->|HTTPS 443| NGINX_PROXY

    NGINX_PROXY -->|Rutas /| WEB_SERVER
    NGINX_PROXY -->|Rutas /api/*| API_APP

    API_APP -->|Red Interna Docker| PG_ENGINE
    API_APP -->|HTTPS Externo| GATEWAY_PAY
    API_APP -->|HTTPS Externo| GATEWAY_MAIL
```

---

## 6. Especificación de Requisitos de Hardware y Software por Capa

Con base en la cobertura del universo hotelero cantonal (116 establecimientos y picos de 150 usuarios concurrentes en feriados de alta demanda como Carnaval o Fiestas de Manta), se establecen los siguientes requisitos de capacidad:

| Capa / Nivel | Componente Tecnológico | Requisito Mínimo Recomendado | Propósito Operativo |
| :--- | :--- | :--- | :--- |
| **Capa de Presentación** | Navegadores Web Modernos (Chrome, Edge, Firefox, Safari) | 2 GB RAM, pantalla responsiva (móvil o desktop) | Carga ágil de la SPA compilada (< 300 ms). |
| **Capa Perimetral / Web** | Nginx 1.25+ en contenedor Alpine Linux | 1 vCPU, 1 GB RAM, certificado SSL Let's Encrypt | Terminación TLS, compresión y distribución estática. |
| **Capa de API y Negocio** | ASP.NET Core 8 / Node.js LTS en contenedor Linux | 2 vCPU, 4 GB RAM, .NET 8 Runtime / Node 20 LTS | Procesamiento de peticiones REST y lógica fiscal/tributaria. |
| **Capa de Base de Datos** | PostgreSQL 16+ en contenedor con volumen persistente | 2 vCPU, 4 GB RAM (2 GB dedicados a `shared_buffers`), SSD NVMe 50 GB | Transacciones ACID concurrentes y consultas indexadas. |
| **Entorno de Red** | Red privada virtual (VPC / Docker Bridge Network) | Ancho de banda 100 Mbps simétrico | Comunicación interna de baja latencia (< 5 ms) entre API y BD. |

---

## 7. Ventajas Estratégicas de la Arquitectura por Capas para el Proyecto

1. **Mantenibilidad y Evolución sin Riesgo:**  
   Si en el futuro se incorpora una aplicación móvil nativa (Android/iOS) para los huéspedes o recepcionistas, esta simplemente consumirá la **Capa 2 (API Gateway)** sin alterar ni una sola línea de la **Capa 3 (Negocio)** ni de la base de datos.
2. **Independencia de Proveedores de Pago:**  
   Al aislar las pasarelas locales (*PayPhone*, *DeUna*, *Kushki*) en la **Capa 4 (Integraciones)**, cualquier cambio de comisiones o APIs bancarias se resuelve actualizando un único adaptador, sin tocar el gestor de reservas.
3. **Erradicación de Sobreventas:**  
   La estricta coordinación entre la regla de negocio de cupos (Capa 3) y los bloqueos pesimistas en el acceso a datos (Capa 5) garantiza consistencia transaccional absoluta frente a alta concurrencia turística.
4. **Cumplimiento y Auditoría Inalterable:**  
   La capa transversal de seguridad audita cada evento de negocio y protege los datos personales de acuerdo con la LOPDP, asegurando un sistema formal, seguro y auditable para el cantón Manta.

