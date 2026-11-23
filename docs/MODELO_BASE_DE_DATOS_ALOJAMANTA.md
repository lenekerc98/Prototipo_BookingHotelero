# MODELO DE LA BASE DE DATOS Y DICCIONARIO DE DATOS — ALOJAMANTA
## Esquema Relacional PostgreSQL 16+ (3ra Forma Normal · 27 Tablas · 351 Columnas · 45 Llaves Foráneas · 6 Vistas BI)

---

### 1. FICHA TÉCNICA DEL MODELO DE BASE DE DATOS

| Parámetro | Especificación Exacta (`schema_database_alojamanta_postgresql.sql`) |
| :--- | :--- |
| **Motor de Base de Datos** | **PostgreSQL 16+** (extensiones `uuid-ossp` y `pgcrypto`) |
| **Script SQL Maestro Unificado** | `schema_database_alojamanta_postgresql.sql` (2.148 líneas, DDL + Triggers + Vistas + Carga Inicial Real) |
| **Grado de Normalización** | **Tercera Forma Normal (3FN)** con integridad referencial estricta y restricciones `CHECK` / `UNIQUE` |
| **Total de Entidades (Tablas)** | **27 tablas físicas** organizadas en 8 módulos funcionales |
| **Total de Atributos (Columnas)** | **351 columnas tipadas** |
| **Total de Relaciones (Llaves Foráneas)** | **45 llaves foráneas (`FOREIGN KEY`)** (`1:N` y puentes `N:M`) |
| **Vistas Analíticas (BI)** | **6 vistas SQL** (`vista_analitica_*`) para KPIs hoteleros, turismo parroquial, liquidaciones y auditoría |
| **Catastro Oficial Cargado** | **7 parroquias**, **111 empresas propietarias (`id_empresa` `1..111`)**, **116 establecimientos hoteleros (`id_hotel` `1..116`)**, **348 tipos de habitación**, **348 planes tarifarios** y **348 temporadas** (0 % datos ficticios) |

---

### 2. DIAGRAMA ENTIDAD-RELACIÓN (MER)

![Diagrama Entidad-Relación AlojaManta (27 Tablas)](diagrama_er_alojamanta_27_tablas.png)

```mermaid
erDiagram
    empresa_propietaria ||--o{ hotel : "opera (1:N por RUC)"
    parroquia_manta ||--o{ hotel : "ubica"
    tipo_alojamiento ||--o{ hotel : "clasifica"
    categoria_hotel ||--o{ hotel : "categoriza"
    rol ||--o{ rol_permiso : "asigna"
    permiso ||--o{ rol_permiso : "otorga"
    rol ||--o{ usuario : "define"
    usuario ||--o{ usuario_hotel_acceso : "accede"
    hotel ||--o{ usuario_hotel_acceso : "habilita"
    hotel ||--o{ tipo_habitacion : "ofrece"
    tipo_habitacion ||--o{ cupo_diario_habitacion : "controla_cupo_ACID"
    hotel ||--o{ temporada : "configura"
    hotel ||--o{ plan_tarifa : "define"
    hotel ||--o{ reserva : "recibe"
    huesped ||--o{ reserva : "realiza"
    reserva ||--o{ reserva_detalle_item : "detalla"
    reserva ||--o{ reserva_servicio_adicional : "incluye"
    reserva ||--o| comentario_calificacion : "califica"
    reserva ||--o{ pago_pasarela : "registra_pago"
    reserva ||--o| tarjeta_virtual_vcc : "emite_vcc_b2b"
    hotel ||--o{ liquidacion_mensual_hotel : "liquida"
    reserva ||--o| conversacion_mensajeria : "habilita_chat"
    conversacion_mensajeria ||--o{ mensaje_chat : "contiene"
    usuario ||--o{ bitacora_auditoria : "audita"
    usuario ||--o{ log_errores_sistema : "traza"
```

---

### 3. REGLA DE NORMALIZACIÓN EMPRESA PROPIETARIA (RUC) 1:N HOTEL

El catastro oficial turístico del cantón Manta evidencia que una misma **Razón Social / RUC de 13 dígitos** puede administrar múltiples establecimientos con distinto nombre comercial (existen **5 grupos de RUC repetidos** que operan 2 locales cada uno, resultando en **111 empresas únicas** para **116 establecimientos**):

- **`empresa_propietaria` (`id_empresa SERIAL PRIMARY KEY` del `1` al `111`):** almacena una sola vez el `ruc` (`UNIQUE`), `razon_social`, `representante_legal_nombres`, `representante_legal_identificacion` (cédula de 10 dígitos únicamente en Personas Naturales; `NULL` en sociedades donde el catastro no publicó la cédula personal), correo, teléfono y dirección matriz reales.
- **`hotel` (`id_hotel SERIAL PRIMARY KEY` del `1` al `116`):** referencia a `empresa_propietaria(id_empresa)` y guarda los datos específicos de cada establecimiento (`nombre_comercial`, `registro_mintur UNIQUE`, parroquia, dirección real, referencia de ubicación, teléfono real, correo real, sitio web real, reglas tributarias y convenio comercial).
- **Integridad de Datos Reales (0 % datos ficticios):** Todos los correos autogenerados, teléfonos secuenciales, direcciones simuladas y códigos LUAF ficticios fueron eliminados; se inyectaron los datos reales del cruce oficial entre `Consolidado-Nacional-2026-publico-8.xlsx` y `1era-quincena-febrero-catastro-nacional-2025-banecuador.xlsx`, dejando en `NULL` aquellos atributos no publicados en los catastros oficiales.

---

### 4. MATRIZ COMPLETA DE RELACIONES Y LLAVES FORÁNEAS (45 FKs)

| Nº | Tabla Hija (Origen FK) | Columna FK | Cardinalidad | Tabla Padre (Destino PK) | Columna PK |
| :-: | :--- | :--- | :-: | :--- | :--- |
| 1 | `parametro_sistema` | `actualizado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 2 | `rol_permiso` | `id_rol` | `N : 1` | `rol` | `id_rol` |
| 3 | `rol_permiso` | `id_permiso` | `N : 1` | `permiso` | `id_permiso` |
| 4 | `usuario` | `id_rol_predeterminado` | `N : 1` | `rol` | `id_rol` |
| 5 | `empresa_propietaria` | `creado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 6 | `hotel` | `id_empresa` | `N : 1` | `empresa_propietaria` | `id_empresa` |
| 7 | `hotel` | `id_tipo_alojamiento` | `N : 1` | `tipo_alojamiento` | `id_tipo_alojamiento` |
| 8 | `hotel` | `id_categoria` | `N : 1` | `categoria_hotel` | `id_categoria` |
| 9 | `hotel` | `id_parroquia` | `N : 1` | `parroquia_manta` | `id_parroquia` |
| 10 | `hotel` | `creado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 11 | `hotel` | `actualizado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 12 | `usuario_hotel_acceso` | `id_usuario` | `N : 1` | `usuario` | `id_usuario` |
| 13 | `usuario_hotel_acceso` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 14 | `usuario_hotel_acceso` | `id_rol_en_hotel` | `N : 1` | `rol` | `id_rol` |
| 15 | `tipo_habitacion` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 16 | `cupo_diario_habitacion` | `id_tipo_habitacion` | `N : 1` | `tipo_habitacion` | `id_tipo_habitacion` |
| 17 | `temporada` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 18 | `plan_tarifa` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 19 | `reserva` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 20 | `reserva` | `id_huesped` | `N : 1` | `huesped` | `id_huesped` |
| 21 | `reserva` | `validado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 22 | `reserva_detalle_item` | `id_reserva` | `N : 1` | `reserva` | `id_reserva` |
| 23 | `reserva_detalle_item` | `id_tipo_habitacion` | `N : 1` | `tipo_habitacion` | `id_tipo_habitacion` |
| 24 | `reserva_detalle_item` | `id_plan_tarifa` | `N : 1` | `plan_tarifa` | `id_plan_tarifa` |
| 25 | `reserva_servicio_adicional` | `id_reserva` | `N : 1` | `reserva` | `id_reserva` |
| 26 | `comentario_calificacion` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 27 | `comentario_calificacion` | `id_huesped` | `N : 1` | `huesped` | `id_huesped` |
| 28 | `comentario_calificacion` | `id_reserva` | `N : 1` | `reserva` | `id_reserva` |
| 29 | `comentario_calificacion` | `respondido_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 30 | `hotel_metodo_pago` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 31 | `hotel_metodo_pago` | `configurado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 32 | `pago_pasarela` | `id_reserva` | `N : 1` | `reserva` | `id_reserva` |
| 33 | `pago_pasarela` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 34 | `pago_pasarela` | `id_hotel_metodo_pago` | `N : 1` | `hotel_metodo_pago` | `id_hotel_metodo_pago` |
| 35 | `pago_pasarela` | `validado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 36 | `liquidacion_mensual_hotel` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 37 | `liquidacion_mensual_hotel` | `creado_por_usuario_id` | `N : 1` | `usuario` | `id_usuario` |
| 38 | `bitacora_auditoria` | `id_usuario` | `N : 1` | `usuario` | `id_usuario` |
| 39 | `bitacora_auditoria` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 40 | `log_errores_sistema` | `id_usuario` | `N : 1` | `usuario` | `id_usuario` |
| 41 | `log_errores_sistema` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 42 | `conversacion_mensajeria` | `id_reserva` | `N : 1` | `reserva` | `id_reserva` |
| 43 | `conversacion_mensajeria` | `id_hotel` | `N : 1` | `hotel` | `id_hotel` |
| 44 | `conversacion_mensajeria` | `id_huesped` | `N : 1` | `huesped` | `id_huesped` |
| 45 | `mensaje_chat` | `id_conversacion` | `N : 1` | `conversacion_mensajeria` | `id_conversacion` |
| 46 | `mensaje_chat` | `id_usuario_remitente` | `N : 1` | `usuario` | `id_usuario` |

---

### 5. DICCIONARIO DE DATOS COMPLETO DE LAS 27 TABLAS (351 COLUMNAS)

#### Módulo 1. Catálogos Territoriales y Parámetros

##### Tabla `parroquia_manta` (7 columnas)
*Catálogo oficial de las 7 parroquias urbanas y rurales del cantón Manta (Manta, Tarqui, Los Esteros, Eloy Alfaro, San Mateo, Santa Marianita y San Lorenzo).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_parroquia` | `SERIAL` | PK, NOT NULL | Atributo del esquema |
| `nombre` | `VARCHAR(80)` | UNIQUE, NOT NULL | Atributo del esquema |
| `tipo_zona` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NULL | Atributo del esquema |
| `codigo_postal` | `VARCHAR(10)` | NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `tipo_alojamiento` (4 columnas)
*Modalidades turísticas de hospedaje registradas (Hotel, Hostal, Hostería, Apart-Hotel, Cabañas y Resort).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_tipo_alojamiento` | `VARCHAR(30)` | PK, NOT NULL | 'HOTEL', 'HOSTAL', 'HOSTERIA', 'APART_HOTEL', 'CABANAS', 'RESORT' |
| `denominacion` | `VARCHAR(80)` | NOT NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |

##### Tabla `categoria_hotel` (3 columnas)
*Clasificación oficial por estrellas (1 a 5 estrellas).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_categoria` | `VARCHAR(30)` | PK, NOT NULL | '1_ESTRELLA' .. '5_ESTRELLAS' |
| `estrellas` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `denominacion` | `VARCHAR(50)` | NOT NULL | Atributo del esquema |

##### Tabla `parametro_sistema` (7 columnas)
*Parámetros globales configurables en tiempo real (IVA ordinario 15 % o feriado 8 %, tasa GAD USD 2.50, comisiones de convenio).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_parametro` | `VARCHAR(60)` | PK, NOT NULL | Atributo del esquema |
| `valor` | `VARCHAR(200)` | NOT NULL | Atributo del esquema |
| `tipo_dato` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NOT NULL | Atributo del esquema |
| `es_editable` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `actualizado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

#### Módulo 2. Seguridad, Identidad y Control RBAC

##### Tabla `rol` (6 columnas)
*Catálogo jerárquico de los 6 roles RBAC (SUPERADMIN, ADMIN_HOTEL, REVENUE_MANAGER, RECEPCIONISTA, AUDITOR_CONTABLE y HUESPED).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_rol` | `VARCHAR(30)` | PK, NOT NULL | 'SUPERADMIN', 'ADMIN_HOTEL', 'REVENUE_MANAGER', 'RECEPCIONISTA', 'AUDITOR_CONTABLE', 'HUESPED' |
| `nombre` | `VARCHAR(60)` | NOT NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NULL | Atributo del esquema |
| `nivel_jerarquia` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `permiso` (3 columnas)
*Catálogo de los 12 permisos granulares del sistema por módulo.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_permiso` | `VARCHAR(60)` | PK, NOT NULL | Atributo del esquema |
| `modulo` | `VARCHAR(40)` | NOT NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NOT NULL | Atributo del esquema |

##### Tabla `rol_permiso` (3 columnas)
*Tabla puente N:M que asigna los permisos autorizados a cada rol del sistema.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_rol` | `VARCHAR(30)` | PK, FK, NOT NULL | Ref. `rol.id_rol` |
| `id_permiso` | `VARCHAR(60)` | PK, FK, NOT NULL | Ref. `permiso.id_permiso` |
| `asignado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `usuario` (18 columnas)
*Cuentas de personal administrativo, hotelero y operadores del sistema con hash Argon2id, control de intentos fallidos y trazabilidad de último acceso.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_usuario` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_rol_predeterminado` | `VARCHAR(30)` | FK, NOT NULL | Ref. `rol.id_rol` |
| `email` | `VARCHAR(150)` | UNIQUE, NOT NULL | Atributo del esquema |
| `password_hash` | `VARCHAR(255)` | NOT NULL | Argon2id / bcrypt |
| `nombres` | `VARCHAR(100)` | NOT NULL | Atributo del esquema |
| `apellidos` | `VARCHAR(100)` | NOT NULL | Atributo del esquema |
| `identificacion` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `telefono_whatsapp` | `VARCHAR(30)` | NULL | Atributo del esquema |
| `es_superadmin` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `mfa_habilitado` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `mfa_secreto` | `VARCHAR(120)` | NULL | Atributo del esquema |
| `ultimo_login_at` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `ultimo_login_ip` | `INET` | NULL | Atributo del esquema |
| `intentos_fallidos` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `bloqueado_hasta` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

#### Módulo 3. Empresas Propietarias (RUC) y Catastro de Hoteles

##### Tabla `empresa_propietaria` (11 columnas)
*Entidad jurídica o persona natural titular del RUC (111 empresas reales, id_empresa 1..111). Permite que un mismo RUC y Razón Social opere 1 o múltiples hoteles sin duplicar datos fiscales.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_empresa` | `SERIAL` | PK, NOT NULL | Identificador numérico ascendente (1..111+) |
| `ruc` | `CHAR(13)` | UNIQUE, NOT NULL | Atributo del esquema |
| `razon_social` | `VARCHAR(200)` | NOT NULL | Atributo del esquema |
| `representante_legal_nombres` | `VARCHAR(150)` | NULL | Atributo del esquema |
| `representante_legal_identificacion` | `VARCHAR(20)` | NULL | Atributo del esquema |
| `representante_legal_email` | `VARCHAR(120)` | NULL | Atributo del esquema |
| `representante_legal_telefono` | `VARCHAR(30)` | NULL | Atributo del esquema |
| `direccion_matriz` | `VARCHAR(255)` | NULL | Atributo del esquema |
| `creado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `hotel` (51 columnas)
*Catastro oficial de los 116 establecimientos hoteleros de Manta (id_hotel 1..116) vinculados a empresa_propietaria (1:N), con dirección real, referencia, teléfono, correo, coordenadas GPS, reglas tributarias y convenio comercial.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_hotel` | `SERIAL` | PK, NOT NULL | Identificador numérico ascendente (1..116+) |
| `id_empresa` | `INT` | FK, NOT NULL | Ref. `empresa_propietaria.id_empresa` |
| `nombre_comercial` | `VARCHAR(200)` | NOT NULL | Atributo del esquema |
| `registro_mintur` | `VARCHAR(60)` | UNIQUE, NOT NULL | Clave única oficial del establecimiento (ej: 0200508570001.002.2011539) |
| `licencia_luaf` | `VARCHAR(60)` | NULL | Licencia Única Anual de Funcionamiento (GAD Manta) |
| `clave_catastral_predial` | `VARCHAR(60)` | NULL | Sin UNIQUE por si dos locales comparten predio |
| `id_tipo_alojamiento` | `VARCHAR(30)` | FK, NOT NULL | Ref. `tipo_alojamiento.id_tipo_alojamiento` |
| `id_categoria` | `VARCHAR(30)` | FK, NOT NULL | Ref. `categoria_hotel.id_categoria` |
| `id_parroquia` | `INT` | FK, NOT NULL | Ref. `parroquia_manta.id_parroquia` |
| `sector` | `VARCHAR(100)` | NULL | Ej: 'Barbasquillo', 'El Murciélago', 'Centro', 'Playa Tarqui' |
| `direccion_completa` | `VARCHAR(255)` | NULL | Atributo del esquema |
| `referencia_ubicacion` | `VARCHAR(255)` | NULL | Atributo del esquema |
| `latitud` | `NUMERIC(10, 8)` | NOT NULL | Atributo del esquema |
| `longitud` | `NUMERIC(11, 8)` | NOT NULL | Atributo del esquema |
| `distancia_aeropuerto_mec_km` | `NUMERIC(5, 2)` | NULL | Atributo del esquema |
| `distancia_terminal_terrestre_km` | `NUMERIC(5, 2)` | NULL | Atributo del esquema |
| `distancia_playa_murcielago_km` | `NUMERIC(5, 2)` | NULL | Atributo del esquema |
| `distancia_mall_pacifico_km` | `NUMERIC(5, 2)` | NULL | Atributo del esquema |
| `aplica_servicio_10` | `BOOLEAN` | NOT NULL | 10% Servicio Turístico (Art. 41 Ley de Turismo) |
| `tarifa_iva_defecto` | `NUMERIC(4, 2)` | NOT NULL | Atributo del esquema |
| `aplica_tasa_pernoctacion_gad` | `BOOLEAN` | NOT NULL | US$ 2.50 por noche (GAD Manta) |
| `hora_check_in` | `TIME` | NOT NULL | Atributo del esquema |
| `hora_check_out` | `TIME` | NOT NULL | Atributo del esquema |
| `hora_corte_llegada_mismo_dia` | `TIME` | NULL | Atributo del esquema |
| `dias_cancelacion_gratuita` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `modelo_cobro_plataforma` | `VARCHAR(35)` | NOT NULL | Atributo del esquema |
| `codigo_convenio` | `VARCHAR(60)` | NULL | Atributo del esquema |
| `fecha_inicio_convenio` | `DATE` | NULL | Atributo del esquema |
| `fecha_fin_convenio` | `DATE` | NULL | Fecha hasta la que aplica 0% de cobro por convenio |
| `porcentaje_comision_convenio` | `NUMERIC(5, 2)` | NOT NULL | Atributo del esquema |
| `porcentaje_comision_post_convenio` | `NUMERIC(5, 2)` | NOT NULL | Atributo del esquema |
| `cantidad_habitaciones_registradas` | `INT` | NOT NULL | Atributo del esquema |
| `tarifa_mensual_por_habitacion_usd` | `NUMERIC(8, 2)` | NOT NULL | Atributo del esquema |
| `modelo_cobro_huesped` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `banco_acreditacion` | `VARCHAR(100)` | NULL | Atributo del esquema |
| `tipo_cuenta_bancaria` | `VARCHAR(30)` | NULL | Atributo del esquema |
| `numero_cuenta_bancaria` | `VARCHAR(40)` | NULL | Atributo del esquema |
| `titular_cuenta_bancaria` | `VARCHAR(150)` | NULL | Atributo del esquema |
| `identificacion_titular_cuenta` | `VARCHAR(20)` | NULL | Atributo del esquema |
| `email_financiero` | `VARCHAR(150)` | NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NULL | Atributo del esquema |
| `amenidades` | `JSONB` | NULL | Atributo del esquema |
| `foto_portada_url` | `TEXT` | NULL | Atributo del esquema |
| `telefono_contacto` | `VARCHAR(30)` | NULL | Atributo del esquema |
| `email_contacto` | `VARCHAR(120)` | NULL | Atributo del esquema |
| `sitio_web` | `VARCHAR(200)` | NULL | Atributo del esquema |
| `estado_hotel` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `creado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `actualizado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `usuario_hotel_acceso` (6 columnas)
*Tabla puente N:M que habilita el acceso multi-hotel de un mismo usuario (aislamiento Multi-Tenant).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_usuario` | `UUID` | PK, FK, NOT NULL | Ref. `usuario.id_usuario` |
| `id_hotel` | `INT` | PK, FK, NOT NULL | Ref. `hotel.id_hotel` |
| `id_rol_en_hotel` | `VARCHAR(30)` | FK, NOT NULL | Ref. `rol.id_rol` |
| `es_predeterminado` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `asignado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |

#### Módulo 4. Inventario, Cupos Web, Temporadas y Tarifas

##### Tabla `tipo_habitacion` (18 columnas)
*Catálogo de 348 ofertas de habitaciones publicadas por hotel con capacidad, tipo de cama, tarifa base y cupos web asignados.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_tipo_habitacion` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `codigo_interno` | `VARCHAR(80)` | NOT NULL | Atributo del esquema |
| `nombre` | `VARCHAR(140)` | NOT NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NULL | Atributo del esquema |
| `tipo_cama` | `VARCHAR(100)` | NOT NULL | Atributo del esquema |
| `capacidad_adultos` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `capacidad_ninos` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `metraje_m2` | `NUMERIC(5, 2)` | NULL | Atributo del esquema |
| `precio_base_estandar` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `precio_referencial_tachado` | `NUMERIC(10, 2)` | NULL | Atributo del esquema |
| `cupos_totales_asignados_web` | `INT` | NOT NULL | Atributo del esquema |
| `incluye_desayuno` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `amenidades` | `JSONB` | NULL | Atributo del esquema |
| `fotos_urls` | `JSONB` | NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `cupo_diario_habitacion` (8 columnas)
*Control diario de inventario web por fecha y tipo de habitación (bloqueo pesimista FOR UPDATE anti-sobreventa y bandera parada_de_ventas / Stop-Sell).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_cupo` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_tipo_habitacion` | `UUID` | FK, NOT NULL | Ref. `tipo_habitacion.id_tipo_habitacion` |
| `fecha` | `DATE` | NOT NULL | Atributo del esquema |
| `cupos_disponibles` | `INT` | NOT NULL | Atributo del esquema |
| `cupos_bloqueados_reserva` | `INT` | NOT NULL | Atributo del esquema |
| `parada_de_ventas` | `BOOLEAN` | NOT NULL | Stop Sell |
| `precio_especifico_fecha` | `NUMERIC(10, 2)` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `temporada` (8 columnas)
*Reglas estacionales y feriados por hotel (348 registros) con multiplicador de tarifa y control de IVA reducido al 8 %.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_temporada` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `nombre` | `VARCHAR(80)` | NOT NULL | Atributo del esquema |
| `fecha_inicio` | `DATE` | NOT NULL | Atributo del esquema |
| `fecha_fin` | `DATE` | NOT NULL | Atributo del esquema |
| `multiplicador_precio` | `NUMERIC(4, 2)` | NOT NULL | Atributo del esquema |
| `aplica_iva_8_decreto` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |

##### Tabla `plan_tarifa` (8 columnas)
*Planes comerciales por hotel (348 registros: Flexible, No Reembolsable -10 %, Desayuno Incluido +12 %).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_plan_tarifa` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `codigo_plan` | `VARCHAR(40)` | NOT NULL | 'FLEXIBLE', 'NO_REEMBOLSABLE', 'DESAYUNO_PLUS' |
| `nombre` | `VARCHAR(100)` | NOT NULL | Atributo del esquema |
| `es_reembolsable` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `incluye_desayuno` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `ajuste_porcentaje` | `NUMERIC(5, 2)` | NOT NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |

#### Módulo 5. Huéspedes, Reservas y Calificaciones

##### Tabla `huesped` (16 columnas)
*Titulares de reservas con identificación (cédula/pasaporte/RUC), nacionalidad, procedencia y consentimiento expreso LOPDP.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_huesped` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `tipo_documento` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `numero_documento` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `nombres` | `VARCHAR(100)` | NOT NULL | Atributo del esquema |
| `apellidos` | `VARCHAR(100)` | NOT NULL | Atributo del esquema |
| `razon_social` | `VARCHAR(200)` | NULL | Atributo del esquema |
| `email` | `VARCHAR(150)` | NOT NULL | Atributo del esquema |
| `telefono_whatsapp` | `VARCHAR(30)` | NULL | Atributo del esquema |
| `direccion` | `VARCHAR(255)` | NULL | Atributo del esquema |
| `pais_residencia` | `CHAR(2)` | NOT NULL | Atributo del esquema |
| `provincia_residencia` | `VARCHAR(80)` | NULL | Atributo del esquema |
| `ciudad_residencia` | `VARCHAR(80)` | NULL | Atributo del esquema |
| `nacionalidad` | `VARCHAR(60)` | NOT NULL | Atributo del esquema |
| `consentimiento_lopdp` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `reserva` (37 columnas)
*Entidad transaccional central del motor de reservas (código RES-XXXXX, PIN de verificación, fechas, desglose fiscal completo, comisión plataforma, monto neto hotel y ciclo de vida de estados).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_reserva` | `VARCHAR(40)` | PK, NOT NULL | Ej: 'RES-2026-004821' |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `id_huesped` | `UUID` | FK, NOT NULL | Ref. `huesped.id_huesped` |
| `codigo_voucher` | `VARCHAR(30)` | UNIQUE, NOT NULL | Atributo del esquema |
| `fecha_creacion` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `fecha_check_in` | `DATE` | NOT NULL | Atributo del esquema |
| `fecha_check_out` | `DATE` | NOT NULL | Atributo del esquema |
| `noches` | `INT` | NOT NULL | Atributo del esquema |
| `cantidad_adultos` | `INT` | NOT NULL | Atributo del esquema |
| `cantidad_ninos` | `INT` | NOT NULL | Atributo del esquema |
| `hora_estimada_llegada` | `TIME` | NULL | Atributo del esquema |
| `observaciones_especiales` | `TEXT` | NULL | Atributo del esquema |
| `subtotal_hospedaje` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `subtotal_servicios_adicionales` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `subtotal_base_imponible` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `porcentaje_iva_aplicado` | `NUMERIC(5, 2)` | NOT NULL | Atributo del esquema |
| `monto_iva` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `aplico_servicio_10` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `monto_servicio_10` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `aplico_tasa_pernoctacion_gad` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `monto_tasa_pernoctacion_gad` | `NUMERIC(10, 2)` | NOT NULL | US$ 2.50 * noches |
| `total_reserva` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `aplico_convenio_sin_comision` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `porcentaje_comision_aplicado` | `NUMERIC(5, 2)` | NOT NULL | Atributo del esquema |
| `valor_comision_facturable_usd` | `NUMERIC(10, 2)` | NOT NULL | Referencia facturable mensual al hotel post-convenio |
| `monto_directo_hotel_usd` | `NUMERIC(10, 2)` | NOT NULL | 100% acreditado directamente a la cuenta/pasarela del hotel |
| `estado_reserva` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `voucher_validado` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `fecha_validacion_voucher` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `validado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `numero_comprobante_hotel` | `VARCHAR(50)` | NULL | Referencia opcional del recibo/factura emitido por el hotel externamente |
| `canal_adquisicion` | `VARCHAR(40)` | NOT NULL | Atributo del esquema |
| `motivo_viaje` | `VARCHAR(60)` | NULL | Atributo del esquema |
| `motivo_viaje_otro` | `VARCHAR(120)` | NULL | Atributo del esquema |
| `pais_origen_turista` | `CHAR(2)` | NOT NULL | Atributo del esquema |
| `provincia_origen_turista` | `VARCHAR(80)` | NULL | Atributo del esquema |
| `dias_anticipacion_lead_time` | `INT` | NULL | Atributo del esquema |

##### Tabla `reserva_detalle_item` (7 columnas)
*Desglose por tipo de habitación y plan tarifario contratado dentro de una reserva.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_detalle` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_reserva` | `VARCHAR(40)` | FK, NOT NULL | Ref. `reserva.id_reserva` |
| `id_tipo_habitacion` | `UUID` | FK, NOT NULL | Ref. `tipo_habitacion.id_tipo_habitacion` |
| `id_plan_tarifa` | `UUID` | FK, NOT NULL | Ref. `plan_tarifa.id_plan_tarifa` |
| `cantidad_habitaciones` | `INT` | NOT NULL | Atributo del esquema |
| `tarifa_noche_pactada` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `subtotal_linea` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |

##### Tabla `reserva_servicio_adicional` (6 columnas)
*Servicios extras añadidos a la estadía (desayunos, traslados al aeropuerto MEC, parqueadero, late check-out).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_servicio_reserva` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_reserva` | `VARCHAR(40)` | FK, NOT NULL | Ref. `reserva.id_reserva` |
| `tipo_servicio` | `VARCHAR(60)` | NOT NULL | Atributo del esquema |
| `descripcion` | `VARCHAR(200)` | NOT NULL | Atributo del esquema |
| `costo_usd` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `es_cortesia` | `BOOLEAN` | NOT NULL | Atributo del esquema |

##### Tabla `comentario_calificacion` (14 columnas)
*Reseñas verificadas emitidas únicamente por huéspedes con estadía completada, con subcalificaciones y respuesta del hotel.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_comentario` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `id_huesped` | `UUID` | FK, NOT NULL | Ref. `huesped.id_huesped` |
| `id_reserva` | `VARCHAR(40)` | FK, UNIQUE, NOT NULL | Ref. `reserva.id_reserva` |
| `calificacion_general` | `NUMERIC(2, 1)` | NOT NULL | Atributo del esquema |
| `puntuacion_limpieza` | `NUMERIC(2, 1)` | NULL | Atributo del esquema |
| `puntuacion_ubicacion` | `NUMERIC(2, 1)` | NULL | Atributo del esquema |
| `puntuacion_servicio` | `NUMERIC(2, 1)` | NULL | Atributo del esquema |
| `titulo` | `VARCHAR(140)` | NULL | Atributo del esquema |
| `comentario` | `TEXT` | NULL | Atributo del esquema |
| `respuesta_hotel` | `TEXT` | NULL | Atributo del esquema |
| `respondido_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `fecha_respuesta` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

#### Módulo 6. Pagos Directos al Hotel y Liquidación B2B

##### Tabla `hotel_metodo_pago` (17 columnas)
*Configuración propia de métodos de pago habilitados por cada hotel (pasarela Datafast/Kushki/PlacetoPay, PayPhone, DeUna, transferencia bancaria directa y pago en recepción), con credenciales cifradas AES-256/Vault y acreditación 100 % directa al hotel.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_hotel_metodo_pago` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `tipo_metodo` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `proveedor` | `VARCHAR(40)` | NOT NULL | Atributo del esquema |
| `nombre_visible` | `VARCHAR(100)` | NOT NULL | Nombre mostrado al huésped en el Paso 2 del checkout |
| `ambiente` | `VARCHAR(15)` | NOT NULL | Atributo del esquema |
| `activo` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `orden_visual` | `SMALLINT` | NOT NULL | Atributo del esquema |
| `comercio_id` | `VARCHAR(120)` | NULL | Merchant ID / Store ID propio del hotel (dato no sensible) |
| `llave_publica` | `VARCHAR(255)` | NULL | Public Key / Client ID del comercio (si aplica) |
| `credenciales_cifradas` | `TEXT` | NULL | API Key / Secret / Token cifrado en backend (AES-256 / Supabase Vault) |
| `webhook_secret_cifrado` | `TEXT` | NULL | Secreto HMAC-SHA256 del comercio para verificar webhooks |
| `datos_bancarios_publicos` | `JSONB` | NULL | Banco, tipo cuenta, número, titular y RUC visibles al huésped en transferencias |
| `instrucciones_huesped` | `TEXT` | NULL | Instrucciones de pago personalizadas del establecimiento |
| `configurado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `creado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `actualizado_en` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `pago_pasarela` (19 columnas)
*Registro inmutable de intentos y confirmaciones de cobro directo hacia el método configurado por el hotel (tarjeta, PayPhone, DeUna, transferencia o recepción) con idempotency_key y trazabilidad de validación.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_pago` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_reserva` | `VARCHAR(40)` | FK, NOT NULL | Ref. `reserva.id_reserva` |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `id_hotel_metodo_pago` | `UUID` | FK, NULL | Ref. `hotel_metodo_pago.id_hotel_metodo_pago` |
| `pasarela` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `metodo_pago` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `marca_tarjeta` | `VARCHAR(20)` | NULL | Atributo del esquema |
| `ultimos_4_digitos` | `CHAR(4)` | NULL | Atributo del esquema |
| `titular_tarjeta` | `VARCHAR(120)` | NULL | Atributo del esquema |
| `referencia_transaccion_externa` | `VARCHAR(120)` | NULL | Atributo del esquema |
| `token_pasarela` | `VARCHAR(200)` | NULL | Atributo del esquema |
| `idempotency_key` | `VARCHAR(100)` | UNIQUE, NULL | Atributo del esquema |
| `monto_cobrado_usd` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `acreditado_directo_hotel` | `BOOLEAN` | NOT NULL | El 100% del pago cae directo a la cuenta/pasarela del hotel |
| `comprobante_transferencia_url` | `TEXT` | NULL | Ruta en bucket privado de Supabase Storage si fue transferencia |
| `validado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `estado_pago` | `VARCHAR(25)` | NOT NULL | Atributo del esquema |
| `payload_respuesta` | `JSONB` | NULL | Atributo del esquema |
| `fecha_pago` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `liquidacion_mensual_hotel` (15 columnas)
*Estados de cuenta mensuales facturados directamente de AlojaManta al hotel post-convenio (cuota mensual por habitación, comisión facturable o modelo híbrido, sin retención de fondos del huésped).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_liquidacion` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_hotel` | `INT` | FK, NOT NULL | Ref. `hotel.id_hotel` |
| `periodo_mes` | `DATE` | NOT NULL | Primer día del mes liquidado (ej: '2026-12-01') |
| `modelo_cobro_aplicado` | `VARCHAR(35)` | NOT NULL | Atributo del esquema |
| `habitaciones_facturables` | `INT` | NOT NULL | Atributo del esquema |
| `tarifa_mensual_por_habitacion_usd` | `NUMERIC(8, 2)` | NOT NULL | Atributo del esquema |
| `subtotal_mensualidad_habitaciones_usd` | `NUMERIC(10, 2)` | NOT NULL | Atributo del esquema |
| `total_recaudado_directo_hotel_usd` | `NUMERIC(10, 2)` | NOT NULL | Total cobrado directamente por el hotel en el periodo |
| `total_comision_facturable_usd` | `NUMERIC(10, 2)` | NOT NULL | Comisión facturable post-convenio (no retenida) |
| `total_a_cobrar_hotel_usd` | `NUMERIC(10, 2)` | NOT NULL | $0.00 durante vigencia de convenio gratuito |
| `estado_liquidacion` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `referencia_pago_o_transferencia` | `VARCHAR(100)` | NULL | Atributo del esquema |
| `fecha_corte` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `fecha_pago` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `creado_por_usuario_id` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |

#### Módulo 7. Auditoría Forense y Control de Errores

##### Tabla `bitacora_auditoria` (15 columnas)
*Registro forense inmutable de inicios de sesión, altas de hoteles, cambios de tarifas, revelaciones de VCC y acciones críticas.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_auditoria` | `BIGSERIAL` | PK, NOT NULL | Atributo del esquema |
| `id_usuario` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `email_intento` | `VARCHAR(150)` | NULL | Útil cuando falla un inicio de sesión con usuario inexistente |
| `id_hotel` | `INT` | FK, NULL | Ref. `hotel.id_hotel` |
| `evento` | `VARCHAR(80)` | NOT NULL | 'LOGIN_EXITOSO', 'LOGIN_FALLIDO', 'LOGOUT', 'ALTA_HOTEL', 'EDICION_HOTEL', 'CAMBIO_TARIFA', 'CONFIG_METODO_PAGO', 'VALIDAR_PAGO' |
| `modulo` | `VARCHAR(50)` | NOT NULL | 'AUTH', 'HOTELES', 'USUARIOS', 'TARIFAS', 'RESERVAS', 'PAGOS', 'METODOS_PAGO' |
| `resultado` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `tabla_afectada` | `VARCHAR(60)` | NULL | Atributo del esquema |
| `id_registro_afectado` | `VARCHAR(100)` | NULL | Atributo del esquema |
| `descripcion` | `TEXT` | NULL | Atributo del esquema |
| `datos_previos` | `JSONB` | NULL | Atributo del esquema |
| `datos_nuevos` | `JSONB` | NULL | Atributo del esquema |
| `ip_cliente` | `INET` | NOT NULL | Atributo del esquema |
| `user_agent` | `TEXT` | NULL | Atributo del esquema |
| `fecha_evento` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `log_errores_sistema` (13 columnas)
*Registro técnico estructurado de errores de aplicación, pasarela de pagos y base de datos para monitoreo y soporte.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_error` | `BIGSERIAL` | PK, NOT NULL | Atributo del esquema |
| `id_usuario` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `id_hotel` | `INT` | FK, NULL | Ref. `hotel.id_hotel` |
| `modulo` | `VARCHAR(50)` | NOT NULL | 'AUTH', 'HOTELES', 'RESERVAS', 'PASARELA', 'METODOS_PAGO', 'SISTEMA' |
| `severidad` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `codigo_error` | `VARCHAR(60)` | NOT NULL | Ej: 'AUTH_INVALID_CREDENTIALS', 'CUPO_AGOTADO', 'WEBHOOK_SIGNATURE_INVALID', 'DB_CONSTRAINT' |
| `mensaje_usuario` | `TEXT` | NOT NULL | Atributo del esquema |
| `detalle_tecnico` | `TEXT` | NULL | Stack trace o detalle técnico sin secretos ni datos de tarjeta |
| `endpoint_o_vista` | `VARCHAR(150)` | NULL | Atributo del esquema |
| `ip_cliente` | `INET` | NULL | Atributo del esquema |
| `user_agent` | `TEXT` | NULL | Atributo del esquema |
| `resuelto` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `fecha_error` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

#### Módulo 8. Mensajería en Plataforma y Soporte

##### Tabla `conversacion_mensajeria` (13 columnas)
*Hilos de comunicación bidireccional: Canal A (RESERVA_HOTEL, estrictamente ligado a una reserva existente, con alerta de inconveniente al Admin Hotel y escalamiento a Superadmin) y Canal B (SOPORTE_PLATAFORMA).*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_conversacion` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `canal` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `id_reserva` | `VARCHAR(40)` | FK, UNIQUE, NULL | Ref. `reserva.id_reserva` |
| `id_hotel` | `INT` | FK, NULL | Ref. `hotel.id_hotel` |
| `id_huesped` | `UUID` | FK, NULL | Ref. `huesped.id_huesped` |
| `tipo_solicitante` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `asunto` | `VARCHAR(160)` | NULL | Atributo del esquema |
| `tiene_inconveniente_hospedaje` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `escalado_superadmin` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `inconveniente_resuelto` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `estado_conversacion` | `VARCHAR(25)` | NOT NULL | Atributo del esquema |
| `fecha_creacion` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |
| `fecha_actualizacion` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

##### Tabla `mensaje_chat` (12 columnas)
*Mensajes individuales pertenecientes a cada conversación, registrando rol del remitente, nombre del operador y bandera de lectura.*

| Columna | Tipo PostgreSQL | Restricciones | Referencia / Comentario Técnico |
| :--- | :--- | :--- | :--- |
| `id_mensaje` | `UUID` | PK, NOT NULL | Atributo del esquema |
| `id_conversacion` | `UUID` | FK, NOT NULL | Ref. `conversacion_mensajeria.id_conversacion` |
| `id_usuario_remitente` | `UUID` | FK, NULL | Ref. `usuario.id_usuario` |
| `remitente_lado` | `VARCHAR(20)` | NOT NULL | Atributo del esquema |
| `remitente_nombre` | `VARCHAR(140)` | NOT NULL | Atributo del esquema |
| `remitente_rol_etiqueta` | `VARCHAR(80)` | NOT NULL | Ej: 'Huésped', 'Recepción del Hotel', 'Administrador del Hotel', 'Soporte AlojaManta' |
| `categoria_mensaje` | `VARCHAR(30)` | NOT NULL | Atributo del esquema |
| `contenido` | `TEXT` | NOT NULL | Atributo del esquema |
| `leido_por_huesped` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `leido_por_hotel` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `leido_por_soporte` | `BOOLEAN` | NOT NULL | Atributo del esquema |
| `fecha_envio` | `TIMESTAMP WITH TIME ZONE` | NULL | Atributo del esquema |

---

### 6. CATÁLOGO DE LAS 6 VISTAS ANALÍTICAS DE INTELIGENCIA DE NEGOCIOS (BI)

| Nº | Vista SQL en PostgreSQL | Propósito Analítico y Métricas Calculadas |
| :-: | :--- | :--- |
| 1 | `vista_analitica_kpis_hotel` | Consolidado operativo por establecimiento: total de reservas, noches vendidas, ADR (Tarifa Promedio Diaria), ALOS (Estancia Promedio), Lead Time, ingresos brutos y neto hotel. |
| 2 | `vista_analitica_demografia_turistas` | Perfilado turístico por país de origen, ciudad de procedencia y motivo de viaje (vacaciones, negocios, eventos, kitesurf/deporte, otro). |
| 3 | `vista_analitica_demanda_parroquias_manta` | Indicadores territoriales agrupados por las 7 parroquias de Manta (hoteles activos, reservas, noches vendidas y facturación generada). |
| 4 | `vista_analitica_liquidacion_pagos_hotel` | Control financiero de convenios, comisiones retenidas, liquidaciones por Tarjeta Virtual VCC y cuotas mensuales por habitación. |
| 5 | `vista_analitica_auditoria_y_errores` | Panel de salud operativa y seguridad que consolida eventos críticos de bitacora_auditoria e incidencias de log_errores_sistema. |
| 6 | `vista_analitica_desempeno_usuarios` | Productividad operativa de recepción y administración por usuario (validaciones de llegada, cobros registrados y volumen gestionado). |

---

### 7. RESUMEN DE CARGA INICIAL VERIFICADA EN EL SCRIPT SQL

| Tabla Poblada | Registros Cargados | Origen Oficial |
| :--- | :-: | :--- |
| `parroquia_manta` | **7** | División político-territorial oficial del cantón Manta (4 urbanas, 3 rurales) |
| `tipo_alojamiento` / `categoria_hotel` | **6 / 5** | Reglamento de Alojamiento Turístico (1 a 5 estrellas) |
| `rol` / `permiso` / `rol_permiso` | **6 / 12 / 32** | Matriz RBAC jerárquica y permisos granulares del sistema |
| `empresa_propietaria` | **111** | RUC y Razón Social 100 % reales (`id_empresa` `1..111`, 0 % datos ficticios) |
| `hotel` | **116** | Catastro Turístico oficial de Manta 2025–2026 (`id_hotel` `1..116`, 0 % datos ficticios) |
| `tipo_habitacion` | **348** | Catálogo inicial de 3 tipos de habitación por establecimiento |
| `plan_tarifa` / `temporada` | **348 / 348** | 3 planes tarifarios y 3 reglas estacionales por establecimiento |
