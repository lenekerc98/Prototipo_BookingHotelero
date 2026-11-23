-- ==============================================================================
-- SISTEMA DE GESTIÓN Y COMERCIALIZACIÓN HOTELERA: ALOJAMANTA
-- BASE DE DATOS RELACIONAL POSTGRESQL 16+
-- ==============================================================================
-- Ámbito: Cantón Manta, Provincia de Manabí, República del Ecuador
-- Alcance: Motor de Reservas Web e Intermediación Hotelera (No-PMS)
-- Reglas de Negocio:
--   1. Multi-establecimiento por RUC: 1 empresa/propietario (1 RUC + Razón Social)
--      puede administrar 1 o N hoteles/hostales con distinto Nombre Comercial.
--   2. Facturación directa al huésped gestionada por cada hotel fuera de AlojaManta.
--   3. Pagos PCI-Safe: solo se almacenan últimos 4 dígitos, marca y token de pasarela.
--   4. Liquidación flexible: Convenio inicial (0% comisión / $0 mensualidad),
--      retención del valor a pagar al hotel por comisión post-convenio, o suscripción
--      mensual por cantidad de habitaciones registradas.
--   5. Auditoría integral: control de inicios de sesión, creación/edición de hoteles,
--      trazabilidad LOPDP y registro de errores del sistema por usuario/módulo.
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- 1. MÓDULO DE GOBERNANZA TERRITORIAL, CATASTRO Y PARÁMETROS GENERALES
-- ==============================================================================

-- Catálogo oficial de las 7 parroquias del Cantón Manta
CREATE TABLE parroquia_manta (
    id_parroquia SERIAL PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL UNIQUE,
    tipo_zona VARCHAR(20) NOT NULL CHECK (tipo_zona IN ('URBANA', 'RURAL')),
    descripcion TEXT,
    codigo_postal VARCHAR(10) DEFAULT '130801',
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE parroquia_manta IS 'División parroquial oficial del Cantón Manta (Manta, Tarqui, Los Esteros, Eloy Alfaro, San Mateo, Santa Marianita, San Lorenzo).';

-- Modalidades de Alojamiento (Catastro Turístico)
CREATE TABLE tipo_alojamiento (
    id_tipo_alojamiento VARCHAR(30) PRIMARY KEY, -- 'HOTEL', 'HOSTAL', 'HOSTERIA', 'APART_HOTEL', 'CABANAS', 'RESORT'
    denominacion VARCHAR(80) NOT NULL,
    descripcion TEXT,
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

-- Categorías Oficiales por Estrellas
CREATE TABLE categoria_hotel (
    id_categoria VARCHAR(30) PRIMARY KEY, -- '1_ESTRELLA' .. '5_ESTRELLAS'
    estrellas SMALLINT NOT NULL CHECK (estrellas BETWEEN 1 AND 5),
    denominacion VARCHAR(50) NOT NULL
);

-- Parámetros Globales de la Plataforma (IVA 15%/8%, Tasa Pernoctación, Tarifas Base)
CREATE TABLE parametro_sistema (
    id_parametro VARCHAR(60) PRIMARY KEY,
    valor VARCHAR(200) NOT NULL,
    tipo_dato VARCHAR(20) NOT NULL DEFAULT 'STRING' CHECK (tipo_dato IN ('STRING', 'NUMBER', 'BOOLEAN', 'JSON')),
    descripcion TEXT NOT NULL,
    es_editable BOOLEAN NOT NULL DEFAULT TRUE,
    actualizado_por_usuario_id UUID NULL,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ==============================================================================
-- 2. MÓDULO DE USUARIOS, ROLES GRANULARES (RBAC) Y CONTROL DE ACCESO
-- ==============================================================================

CREATE TABLE rol (
    id_rol VARCHAR(30) PRIMARY KEY, -- 'SUPERADMIN', 'ADMIN_HOTEL', 'REVENUE_MANAGER', 'RECEPCIONISTA', 'AUDITOR_CONTABLE', 'HUESPED'
    nombre VARCHAR(60) NOT NULL,
    descripcion TEXT,
    nivel_jerarquia SMALLINT NOT NULL DEFAULT 5,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE permiso (
    id_permiso VARCHAR(60) PRIMARY KEY,
    modulo VARCHAR(40) NOT NULL,
    descripcion TEXT NOT NULL
);

CREATE TABLE rol_permiso (
    id_rol VARCHAR(30) NOT NULL REFERENCES rol(id_rol) ON DELETE CASCADE,
    id_permiso VARCHAR(60) NOT NULL REFERENCES permiso(id_permiso) ON DELETE CASCADE,
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id_rol, id_permiso)
);

CREATE TABLE usuario (
    id_usuario UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_rol_predeterminado VARCHAR(30) NOT NULL REFERENCES rol(id_rol),
    email VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL, -- Argon2id / bcrypt
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    identificacion VARCHAR(20) NOT NULL,
    telefono_whatsapp VARCHAR(30),
    es_superadmin BOOLEAN NOT NULL DEFAULT FALSE,
    mfa_habilitado BOOLEAN NOT NULL DEFAULT FALSE,
    mfa_secreto VARCHAR(120),
    ultimo_login_at TIMESTAMP WITH TIME ZONE,
    ultimo_login_ip INET,
    intentos_fallidos SMALLINT NOT NULL DEFAULT 0,
    bloqueado_hasta TIMESTAMP WITH TIME ZONE,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_usuario_email ON usuario(email);
CREATE INDEX idx_usuario_rol ON usuario(id_rol_predeterminado);

ALTER TABLE parametro_sistema
    ADD CONSTRAINT fk_parametro_usuario FOREIGN KEY (actualizado_por_usuario_id) REFERENCES usuario(id_usuario) ON DELETE SET NULL;

-- ==============================================================================
-- 3. MÓDULO DE EMPRESA PROPIETARIA (RUC) Y REGISTRO INTEGRAL DE HOTELES
-- ==============================================================================
-- Resuelve que un mismo RUC + Razón Social pueda tener 1 o múltiples hoteles
-- con distinto Nombre Comercial (ej. sucursales 001, 002, 007, 008).

CREATE TABLE empresa_propietaria (
    id_empresa SERIAL PRIMARY KEY, -- Identificador numérico ascendente (1..111+)
    ruc CHAR(13) NOT NULL UNIQUE CHECK (ruc ~ '^[0-9]{10}001$'),
    razon_social VARCHAR(200) NOT NULL,
    representante_legal_nombres VARCHAR(150),
    representante_legal_identificacion VARCHAR(20),
    representante_legal_email VARCHAR(120),
    representante_legal_telefono VARCHAR(30),
    direccion_matriz VARCHAR(255),
    creado_por_usuario_id UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_empresa_ruc ON empresa_propietaria(ruc);

CREATE TABLE hotel (
    id_hotel SERIAL PRIMARY KEY, -- Identificador numérico ascendente (1..116+)
    id_empresa INT NOT NULL REFERENCES empresa_propietaria(id_empresa) ON DELETE RESTRICT,
    
    -- Identidad Comercial y Catastro Turístico del Establecimiento
    nombre_comercial VARCHAR(200) NOT NULL,
    registro_mintur VARCHAR(60) NOT NULL UNIQUE,    -- Clave única oficial del establecimiento (ej: 0200508570001.002.2011539)
    licencia_luaf VARCHAR(60),                      -- Licencia Única Anual de Funcionamiento (GAD Manta)
    clave_catastral_predial VARCHAR(60),            -- Sin UNIQUE por si dos locales comparten predio
    id_tipo_alojamiento VARCHAR(30) NOT NULL REFERENCES tipo_alojamiento(id_tipo_alojamiento),
    id_categoria VARCHAR(30) NOT NULL REFERENCES categoria_hotel(id_categoria),
    
    -- Localización Territorial y Georreferenciación en Manta
    id_parroquia INT NOT NULL REFERENCES parroquia_manta(id_parroquia),
    sector VARCHAR(100),                            -- Ej: 'Barbasquillo', 'El Murciélago', 'Centro', 'Playa Tarqui'
    direccion_completa VARCHAR(255),
    referencia_ubicacion VARCHAR(255),
    latitud NUMERIC(10, 8) NOT NULL,
    longitud NUMERIC(11, 8) NOT NULL,
    distancia_aeropuerto_mec_km NUMERIC(5, 2),
    distancia_terminal_terrestre_km NUMERIC(5, 2),
    distancia_playa_murcielago_km NUMERIC(5, 2),
    distancia_mall_pacifico_km NUMERIC(5, 2),
    
    -- Parámetros de Operación y Tributos de Estadía
    aplica_servicio_10 BOOLEAN NOT NULL DEFAULT TRUE, -- 10% Servicio Turístico (Art. 41 Ley de Turismo)
    tarifa_iva_defecto NUMERIC(4, 2) NOT NULL DEFAULT 15.00 CHECK (tarifa_iva_defecto IN (15.00, 8.00, 0.00)),
    aplica_tasa_pernoctacion_gad BOOLEAN NOT NULL DEFAULT TRUE, -- US$ 2.50 por noche (GAD Manta)
    hora_check_in TIME NOT NULL DEFAULT '14:00:00',
    hora_check_out TIME NOT NULL DEFAULT '11:00:00',
    hora_corte_llegada_mismo_dia TIME DEFAULT '18:00:00',
    dias_cancelacion_gratuita SMALLINT NOT NULL DEFAULT 2,
    
    -- Modelo Comercial B2B (Facturación Mensual al Hotel; AlojaManta NO retiene el dinero del huésped)
    modelo_cobro_plataforma VARCHAR(35) NOT NULL DEFAULT 'CONVENIO_SIN_COBRO'
        CHECK (modelo_cobro_plataforma IN ('CONVENIO_SIN_COBRO', 'COMISION_POR_RESERVA', 'MENSUAL_POR_HABITACION', 'HIBRIDO')),
    codigo_convenio VARCHAR(60) DEFAULT 'CONV-MANTA-2026',
    fecha_inicio_convenio DATE DEFAULT CURRENT_DATE,
    fecha_fin_convenio DATE, -- Fecha hasta la que aplica 0% de cobro por convenio
    porcentaje_comision_convenio NUMERIC(5, 2) NOT NULL DEFAULT 0.00 CHECK (porcentaje_comision_convenio >= 0),
    porcentaje_comision_post_convenio NUMERIC(5, 2) NOT NULL DEFAULT 10.00 CHECK (porcentaje_comision_post_convenio >= 0),
    cantidad_habitaciones_registradas INT NOT NULL DEFAULT 1 CHECK (cantidad_habitaciones_registradas >= 0),
    tarifa_mensual_por_habitacion_usd NUMERIC(8, 2) NOT NULL DEFAULT 0.00 CHECK (tarifa_mensual_por_habitacion_usd >= 0),
    
    -- Modalidad de Cobro Directo al Hotel (el 100% del pago entra directo a la cuenta/pasarela de cada hotel)
    modelo_cobro_huesped VARCHAR(30) NOT NULL DEFAULT 'PAGO_DIRECTO_HOTEL'
        CHECK (modelo_cobro_huesped IN ('PAGO_DIRECTO_HOTEL', 'PAGO_EN_RECEPCION', 'MIXTO')),
    banco_acreditacion VARCHAR(100),
    tipo_cuenta_bancaria VARCHAR(30) CHECK (tipo_cuenta_bancaria IN ('CORRIENTE', 'AHORROS')),
    numero_cuenta_bancaria VARCHAR(40),
    titular_cuenta_bancaria VARCHAR(150),
    identificacion_titular_cuenta VARCHAR(20),
    email_financiero VARCHAR(150),
    
    -- Metadatos, Estado y Trazabilidad de Creador
    descripcion TEXT,
    amenidades JSONB DEFAULT '[]'::jsonb,
    foto_portada_url TEXT,
    telefono_contacto VARCHAR(30),
    email_contacto VARCHAR(120),
    sitio_web VARCHAR(200),
    estado_hotel VARCHAR(30) NOT NULL DEFAULT 'ACTIVO'
        CHECK (estado_hotel IN ('PENDIENTE_INSPECCION', 'PENDIENTE_APROBACION', 'ACTIVO', 'PAUSADO', 'INACTIVO')),
    creado_por_usuario_id UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    actualizado_por_usuario_id UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_hotel_empresa ON hotel(id_empresa);
CREATE INDEX idx_hotel_parroquia ON hotel(id_parroquia);
CREATE INDEX idx_hotel_estado ON hotel(estado_hotel);
CREATE INDEX idx_hotel_coords ON hotel(latitud, longitud);
CREATE INDEX idx_hotel_nombre ON hotel(nombre_comercial);

-- Asignación N:M de Usuarios a Hoteles (cadenas o propietarios con múltiples hoteles)
CREATE TABLE usuario_hotel_acceso (
    id_usuario UUID NOT NULL REFERENCES usuario(id_usuario) ON DELETE CASCADE,
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    id_rol_en_hotel VARCHAR(30) NOT NULL REFERENCES rol(id_rol),
    es_predeterminado BOOLEAN NOT NULL DEFAULT FALSE,
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (id_usuario, id_hotel)
);

-- ==============================================================================
-- 4. MÓDULO DE TIPOS DE HABITACIÓN, CUPOS WEB Y REVENUE MANAGEMENT
-- ==============================================================================

CREATE TABLE tipo_habitacion (
    id_tipo_habitacion UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    codigo_interno VARCHAR(80) NOT NULL,
    nombre VARCHAR(140) NOT NULL,
    descripcion TEXT,
    tipo_cama VARCHAR(100) NOT NULL,
    capacidad_adultos SMALLINT NOT NULL CHECK (capacidad_adultos > 0),
    capacidad_ninos SMALLINT NOT NULL DEFAULT 0,
    metraje_m2 NUMERIC(5, 2),
    precio_base_estandar NUMERIC(10, 2) NOT NULL CHECK (precio_base_estandar > 0),
    precio_referencial_tachado NUMERIC(10, 2),
    cupos_totales_asignados_web INT NOT NULL DEFAULT 4 CHECK (cupos_totales_asignados_web >= 0),
    incluye_desayuno BOOLEAN NOT NULL DEFAULT FALSE,
    amenidades JSONB DEFAULT '[]'::jsonb,
    fotos_urls JSONB DEFAULT '[]'::jsonb,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (id_hotel, codigo_interno)
);

CREATE INDEX idx_tipo_habitacion_hotel ON tipo_habitacion(id_hotel);

CREATE TABLE cupo_diario_habitacion (
    id_cupo UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_tipo_habitacion UUID NOT NULL REFERENCES tipo_habitacion(id_tipo_habitacion) ON DELETE CASCADE,
    fecha DATE NOT NULL,
    cupos_disponibles INT NOT NULL CHECK (cupos_disponibles >= 0),
    cupos_bloqueados_reserva INT NOT NULL DEFAULT 0 CHECK (cupos_bloqueados_reserva >= 0),
    parada_de_ventas BOOLEAN NOT NULL DEFAULT FALSE, -- Stop Sell
    precio_especifico_fecha NUMERIC(10, 2),
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (id_tipo_habitacion, fecha)
);

CREATE INDEX idx_cupo_diario_fecha ON cupo_diario_habitacion(id_tipo_habitacion, fecha);

CREATE TABLE temporada (
    id_temporada UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    nombre VARCHAR(80) NOT NULL,
    fecha_inicio DATE NOT NULL,
    fecha_fin DATE NOT NULL,
    multiplicador_precio NUMERIC(4, 2) NOT NULL DEFAULT 1.00 CHECK (multiplicador_precio > 0),
    aplica_iva_8_decreto BOOLEAN NOT NULL DEFAULT FALSE,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    CHECK (fecha_fin >= fecha_inicio)
);

CREATE TABLE plan_tarifa (
    id_plan_tarifa UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    codigo_plan VARCHAR(40) NOT NULL, -- 'FLEXIBLE', 'NO_REEMBOLSABLE', 'DESAYUNO_PLUS'
    nombre VARCHAR(100) NOT NULL,
    es_reembolsable BOOLEAN NOT NULL DEFAULT TRUE,
    incluye_desayuno BOOLEAN NOT NULL DEFAULT FALSE,
    ajuste_porcentaje NUMERIC(5, 2) NOT NULL DEFAULT 0.00,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (id_hotel, codigo_plan)
);

-- ==============================================================================
-- 5. MÓDULO DE HUÉSPEDES, RESERVAS, VOUCHERS Y RESEÑAS
-- ==============================================================================

CREATE TABLE huesped (
    id_huesped UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tipo_documento VARCHAR(20) NOT NULL CHECK (tipo_documento IN ('CEDULA', 'RUC', 'PASAPORTE', 'CONSUMIDOR_FINAL')),
    numero_documento VARCHAR(20) NOT NULL,
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    razon_social VARCHAR(200),
    email VARCHAR(150) NOT NULL,
    telefono_whatsapp VARCHAR(30),
    direccion VARCHAR(255) DEFAULT 'Manta, Ecuador',
    pais_residencia CHAR(2) NOT NULL DEFAULT 'EC',
    provincia_residencia VARCHAR(80),
    ciudad_residencia VARCHAR(80),
    nacionalidad VARCHAR(60) NOT NULL DEFAULT 'Ecuatoriana',
    consentimiento_lopdp BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (tipo_documento, numero_documento)
);

CREATE INDEX idx_huesped_doc ON huesped(tipo_documento, numero_documento);
CREATE INDEX idx_huesped_email ON huesped(email);
CREATE INDEX idx_huesped_provincia ON huesped(provincia_residencia);

CREATE TABLE reserva (
    id_reserva VARCHAR(40) PRIMARY KEY, -- Ej: 'RES-2026-004821'
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel),
    id_huesped UUID NOT NULL REFERENCES huesped(id_huesped),
    codigo_voucher VARCHAR(30) NOT NULL UNIQUE,
    
    -- Fechas y Estancia
    fecha_creacion TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    fecha_check_in DATE NOT NULL,
    fecha_check_out DATE NOT NULL,
    noches INT NOT NULL CHECK (noches > 0),
    cantidad_adultos INT NOT NULL CHECK (cantidad_adultos > 0),
    cantidad_ninos INT NOT NULL DEFAULT 0,
    hora_estimada_llegada TIME,
    observaciones_especiales TEXT,
    
    -- Desglose de Cobro al Huésped
    subtotal_hospedaje NUMERIC(10, 2) NOT NULL CHECK (subtotal_hospedaje >= 0),
    subtotal_servicios_adicionales NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    subtotal_base_imponible NUMERIC(10, 2) NOT NULL CHECK (subtotal_base_imponible >= 0),
    porcentaje_iva_aplicado NUMERIC(5, 2) NOT NULL CHECK (porcentaje_iva_aplicado IN (15.00, 8.00, 0.00)),
    monto_iva NUMERIC(10, 2) NOT NULL CHECK (monto_iva >= 0),
    aplico_servicio_10 BOOLEAN NOT NULL DEFAULT TRUE,
    monto_servicio_10 NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    aplico_tasa_pernoctacion_gad BOOLEAN NOT NULL DEFAULT TRUE,
    monto_tasa_pernoctacion_gad NUMERIC(10, 2) NOT NULL DEFAULT 0.00, -- US$ 2.50 * noches
    total_reserva NUMERIC(10, 2) NOT NULL CHECK (total_reserva > 0),
    
    -- Cobro Directo al Hotel y Referencia Comercial B2B (AlojaManta NO retiene el dinero del huésped)
    aplico_convenio_sin_comision BOOLEAN NOT NULL DEFAULT TRUE,
    porcentaje_comision_aplicado NUMERIC(5, 2) NOT NULL DEFAULT 0.00 CHECK (porcentaje_comision_aplicado >= 0),
    valor_comision_facturable_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00 CHECK (valor_comision_facturable_usd >= 0), -- Referencia facturable mensual al hotel post-convenio
    monto_directo_hotel_usd NUMERIC(10, 2) NOT NULL CHECK (monto_directo_hotel_usd >= 0), -- 100% acreditado directamente a la cuenta/pasarela del hotel
    
    -- Estados Operativos y Conciliación
    estado_reserva VARCHAR(30) NOT NULL DEFAULT 'CONFIRMADA'
        CHECK (estado_reserva IN ('PENDIENTE_PAGO', 'CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA', 'CANCELADA', 'NO_SHOW')),
    voucher_validado BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_validacion_voucher TIMESTAMP WITH TIME ZONE,
    validado_por_usuario_id UUID REFERENCES usuario(id_usuario),
    numero_comprobante_hotel VARCHAR(50), -- Referencia opcional del recibo/factura emitido por el hotel externamente
    
    -- Variables de Analítica Turística y Revenue
    canal_adquisicion VARCHAR(40) NOT NULL DEFAULT 'MOTOR_WEB_ALOJAMANTA',
    motivo_viaje VARCHAR(60) DEFAULT 'VACACIONAL_PLAYA'
        CHECK (motivo_viaje IN ('VACACIONAL_PLAYA', 'CORPORATIVO_NEGOCIOS', 'EVENTO_DEPORTIVO', 'GASTRONOMIA', 'TRANSITO_AEROPUERTO', 'OTRO')),
    motivo_viaje_otro VARCHAR(120),
    pais_origen_turista CHAR(2) NOT NULL DEFAULT 'EC',
    provincia_origen_turista VARCHAR(80),
    dias_anticipacion_lead_time INT GENERATED ALWAYS AS (DATE_PART('day', fecha_check_in::timestamp - fecha_creacion::timestamp)::int) STORED,
    
    CHECK (fecha_check_out > fecha_check_in)
);

CREATE INDEX idx_reserva_hotel ON reserva(id_hotel);
CREATE INDEX idx_reserva_huesped ON reserva(id_huesped);
CREATE INDEX idx_reserva_fechas ON reserva(fecha_check_in, fecha_check_out);
CREATE INDEX idx_reserva_voucher ON reserva(codigo_voucher);
CREATE INDEX idx_reserva_estado ON reserva(estado_reserva);

CREATE TABLE reserva_detalle_item (
    id_detalle UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_reserva VARCHAR(40) NOT NULL REFERENCES reserva(id_reserva) ON DELETE CASCADE,
    id_tipo_habitacion UUID NOT NULL REFERENCES tipo_habitacion(id_tipo_habitacion),
    id_plan_tarifa UUID NOT NULL REFERENCES plan_tarifa(id_plan_tarifa),
    cantidad_habitaciones INT NOT NULL DEFAULT 1 CHECK (cantidad_habitaciones > 0),
    tarifa_noche_pactada NUMERIC(10, 2) NOT NULL,
    subtotal_linea NUMERIC(10, 2) NOT NULL
);

CREATE TABLE reserva_servicio_adicional (
    id_servicio_reserva UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_reserva VARCHAR(40) NOT NULL REFERENCES reserva(id_reserva) ON DELETE CASCADE,
    tipo_servicio VARCHAR(60) NOT NULL,
    descripcion VARCHAR(200) NOT NULL,
    costo_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    es_cortesia BOOLEAN NOT NULL DEFAULT FALSE
);

-- Reseñas Verificadas de Huéspedes (1 por reserva confirmada/completada)
CREATE TABLE comentario_calificacion (
    id_comentario UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    id_huesped UUID NOT NULL REFERENCES huesped(id_huesped),
    id_reserva VARCHAR(40) NOT NULL UNIQUE REFERENCES reserva(id_reserva),
    calificacion_general NUMERIC(2, 1) NOT NULL CHECK (calificacion_general BETWEEN 1.0 AND 5.0),
    puntuacion_limpieza NUMERIC(2, 1) CHECK (puntuacion_limpieza BETWEEN 1.0 AND 5.0),
    puntuacion_ubicacion NUMERIC(2, 1) CHECK (puntuacion_ubicacion BETWEEN 1.0 AND 5.0),
    puntuacion_servicio NUMERIC(2, 1) CHECK (puntuacion_servicio BETWEEN 1.0 AND 5.0),
    titulo VARCHAR(140),
    comentario TEXT,
    respuesta_hotel TEXT,
    respondido_por_usuario_id UUID REFERENCES usuario(id_usuario),
    fecha_respuesta TIMESTAMP WITH TIME ZONE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ==============================================================================
-- 6. MÓDULO DE MÉTODOS DE PAGO POR HOTEL (DIRECT-TO-MERCHANT) Y LIQUIDACIÓN B2B
-- ==============================================================================

-- Configuración de Métodos de Pago Propios de Cada Hotel (el dinero va directo a la cuenta/pasarela del hotel)
CREATE TABLE hotel_metodo_pago (
    id_hotel_metodo_pago UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    tipo_metodo VARCHAR(30) NOT NULL
        CHECK (tipo_metodo IN ('TARJETA_PASARELA', 'PAYPHONE', 'DEUNA', 'TRANSFERENCIA_BANCARIA', 'PAGO_RECEPCION')),
    proveedor VARCHAR(40) NOT NULL
        CHECK (proveedor IN ('DATAFAST', 'KUSHKI', 'PLACETOPAY', 'PAYPHONE', 'DEUNA', 'BANCO_LOCAL', 'RECEPCION_HOTEL')),
    nombre_visible VARCHAR(100) NOT NULL,               -- Nombre mostrado al huésped en el Paso 2 del checkout
    ambiente VARCHAR(15) NOT NULL DEFAULT 'PRODUCCION'
        CHECK (ambiente IN ('SANDBOX', 'PRODUCCION')),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    orden_visual SMALLINT NOT NULL DEFAULT 1,
    comercio_id VARCHAR(120),                           -- Merchant ID / Store ID propio del hotel (dato no sensible)
    llave_publica VARCHAR(255),                         -- Public Key / Client ID del comercio (si aplica)
    credenciales_cifradas TEXT,                         -- API Key / Secret / Token cifrado en backend (AES-256 / Supabase Vault)
    webhook_secret_cifrado TEXT,                        -- Secreto HMAC-SHA256 del comercio para verificar webhooks
    datos_bancarios_publicos JSONB DEFAULT '{}'::jsonb, -- Banco, tipo cuenta, número, titular y RUC visibles al huésped en transferencias
    instrucciones_huesped TEXT,                         -- Instrucciones de pago personalizadas del establecimiento
    configurado_por_usuario_id UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (id_hotel, tipo_metodo, proveedor)
);

CREATE INDEX idx_hotel_metodo_pago_hotel ON hotel_metodo_pago(id_hotel, activo);

-- Registro de pagos directos del huésped hacia el método configurado por el hotel (PCI-Safe; nunca CVV/PAN)
CREATE TABLE pago_pasarela (
    id_pago UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_reserva VARCHAR(40) NOT NULL REFERENCES reserva(id_reserva) ON DELETE RESTRICT,
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel),
    id_hotel_metodo_pago UUID REFERENCES hotel_metodo_pago(id_hotel_metodo_pago) ON DELETE SET NULL,
    pasarela VARCHAR(30) NOT NULL CHECK (pasarela IN ('DATAFAST', 'PLACETOPAY', 'KUSHKI', 'PAYPHONE', 'DEUNA', 'TRANSFERENCIA', 'RECEPCION')),
    metodo_pago VARCHAR(30) NOT NULL CHECK (metodo_pago IN ('TARJETA_CREDITO', 'TARJETA_DEBITO', 'BILLETERA_DIGITAL', 'TRANSFERENCIA', 'EFECTIVO_RECEPCION')),
    marca_tarjeta VARCHAR(20) CHECK (marca_tarjeta IN ('VISA', 'MASTERCARD', 'DINERS', 'AMEX', 'DISCOVER')),
    ultimos_4_digitos CHAR(4) CHECK (ultimos_4_digitos IS NULL OR ultimos_4_digitos ~ '^[0-9]{4}$'),
    titular_tarjeta VARCHAR(120),
    referencia_transaccion_externa VARCHAR(120),
    token_pasarela VARCHAR(200),
    idempotency_key VARCHAR(100) UNIQUE,
    monto_cobrado_usd NUMERIC(10, 2) NOT NULL CHECK (monto_cobrado_usd > 0),
    acreditado_directo_hotel BOOLEAN NOT NULL DEFAULT TRUE, -- El 100% del pago cae directo a la cuenta/pasarela del hotel
    comprobante_transferencia_url TEXT,                     -- Ruta en bucket privado de Supabase Storage si fue transferencia
    validado_por_usuario_id UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    estado_pago VARCHAR(25) NOT NULL DEFAULT 'PENDIENTE'
        CHECK (estado_pago IN ('PENDIENTE', 'APROBADO', 'RECHAZADO', 'REEMBOLSADO')),
    payload_respuesta JSONB,
    fecha_pago TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_pago_reserva ON pago_pasarela(id_reserva);
CREATE INDEX idx_pago_hotel ON pago_pasarela(id_hotel);
CREATE INDEX idx_pago_metodo ON pago_pasarela(id_hotel_metodo_pago);
CREATE INDEX idx_pago_estado ON pago_pasarela(estado_pago);

-- Liquidación Mensual por Hotel (Facturación directa de AlojaManta al Hotel post-convenio; sin retención de fondos)
CREATE TABLE liquidacion_mensual_hotel (
    id_liquidacion UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel INT NOT NULL REFERENCES hotel(id_hotel),
    periodo_mes DATE NOT NULL, -- Primer día del mes liquidado (ej: '2026-12-01')
    modelo_cobro_aplicado VARCHAR(35) NOT NULL,
    habitaciones_facturables INT NOT NULL DEFAULT 0 CHECK (habitaciones_facturables >= 0),
    tarifa_mensual_por_habitacion_usd NUMERIC(8, 2) NOT NULL DEFAULT 0.00,
    subtotal_mensualidad_habitaciones_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    total_recaudado_directo_hotel_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00, -- Total cobrado directamente por el hotel en el periodo
    total_comision_facturable_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00,     -- Comisión facturable post-convenio (no retenida)
    total_a_cobrar_hotel_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00,          -- $0.00 durante vigencia de convenio gratuito
    estado_liquidacion VARCHAR(30) NOT NULL DEFAULT 'EXONERADO_CONVENIO'
        CHECK (estado_liquidacion IN ('EXONERADO_CONVENIO', 'PENDIENTE', 'PAGADO', 'CONCILIADO', 'VENCIDO')),
    referencia_pago_o_transferencia VARCHAR(100),
    fecha_corte TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    fecha_pago TIMESTAMP WITH TIME ZONE,
    creado_por_usuario_id UUID REFERENCES usuario(id_usuario),
    UNIQUE (id_hotel, periodo_mes)
);

-- ==============================================================================
-- 7. MÓDULO DE AUDITORÍA DE ACCESOS, CAMBIOS Y LOG DE ERRORES DEL SISTEMA
-- ==============================================================================

-- Bitácora Inmutable de Auditoría (Quién inició sesión, quién creó hoteles, cambios y consultas)
CREATE TABLE bitacora_auditoria (
    id_auditoria BIGSERIAL PRIMARY KEY,
    id_usuario UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    email_intento VARCHAR(150),         -- Útil cuando falla un inicio de sesión con usuario inexistente
    id_hotel INT REFERENCES hotel(id_hotel) ON DELETE SET NULL,
    evento VARCHAR(80) NOT NULL,        -- 'LOGIN_EXITOSO', 'LOGIN_FALLIDO', 'LOGOUT', 'ALTA_HOTEL', 'EDICION_HOTEL', 'CAMBIO_TARIFA', 'CONFIG_METODO_PAGO', 'VALIDAR_PAGO'
    modulo VARCHAR(50) NOT NULL,        -- 'AUTH', 'HOTELES', 'USUARIOS', 'TARIFAS', 'RESERVAS', 'PAGOS', 'METODOS_PAGO'
    resultado VARCHAR(20) NOT NULL DEFAULT 'EXITO' CHECK (resultado IN ('EXITO', 'DENEGADO', 'ERROR')),
    tabla_afectada VARCHAR(60),
    id_registro_afectado VARCHAR(100),
    descripcion TEXT,
    datos_previos JSONB,
    datos_nuevos JSONB,
    ip_cliente INET NOT NULL,
    user_agent TEXT,
    fecha_evento TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_auditoria_usuario ON bitacora_auditoria(id_usuario);
CREATE INDEX idx_auditoria_hotel ON bitacora_auditoria(id_hotel);
CREATE INDEX idx_auditoria_evento ON bitacora_auditoria(evento);
CREATE INDEX idx_auditoria_fecha ON bitacora_auditoria(fecha_evento);

-- Log Técnico y Operativo de Errores del Sistema (Qué error tuvo cada usuario/módulo)
CREATE TABLE log_errores_sistema (
    id_error BIGSERIAL PRIMARY KEY,
    id_usuario UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    id_hotel INT REFERENCES hotel(id_hotel) ON DELETE SET NULL,
    modulo VARCHAR(50) NOT NULL,        -- 'AUTH', 'HOTELES', 'RESERVAS', 'PASARELA', 'METODOS_PAGO', 'SISTEMA'
    severidad VARCHAR(20) NOT NULL DEFAULT 'ERROR' CHECK (severidad IN ('WARN', 'ERROR', 'CRITICAL')),
    codigo_error VARCHAR(60) NOT NULL,  -- Ej: 'AUTH_INVALID_CREDENTIALS', 'CUPO_AGOTADO', 'WEBHOOK_SIGNATURE_INVALID', 'DB_CONSTRAINT'
    mensaje_usuario TEXT NOT NULL,
    detalle_tecnico TEXT,               -- Stack trace o detalle técnico sin secretos ni datos de tarjeta
    endpoint_o_vista VARCHAR(150),
    ip_cliente INET,
    user_agent TEXT,
    resuelto BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_error TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_errores_usuario ON log_errores_sistema(id_usuario);
CREATE INDEX idx_errores_hotel ON log_errores_sistema(id_hotel);
CREATE INDEX idx_errores_modulo ON log_errores_sistema(modulo, severidad);
CREATE INDEX idx_errores_fecha ON log_errores_sistema(fecha_error);

-- ==============================================================================
-- 7.5 MÓDULO DE MENSAJERÍA INTERNA (HUÉSPED <-> HOTEL CON RESERVA Y SOPORTE APP)
-- ==============================================================================

-- Hilo de conversación:
--   1) CANAL 'RESERVA_HOTEL': se habilita únicamente cuando existe una reserva (id_reserva obligatorio y único).
--      Permite consultas a Recepción, reportes de inconvenientes al Administrador del Hotel y escalamiento a Superadmin.
--   2) CANAL 'SOPORTE_PLATAFORMA': canal directo con Soporte Técnico / Superadministración de AlojaManta para novedades de la aplicación.
CREATE TABLE conversacion_mensajeria (
    id_conversacion UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    canal VARCHAR(30) NOT NULL CHECK (canal IN ('RESERVA_HOTEL', 'SOPORTE_PLATAFORMA')),
    id_reserva VARCHAR(40) UNIQUE REFERENCES reserva(id_reserva) ON DELETE CASCADE,
    id_hotel INT REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    id_huesped UUID REFERENCES huesped(id_huesped) ON DELETE SET NULL,
    tipo_solicitante VARCHAR(20) NOT NULL DEFAULT 'HUESPED'
        CHECK (tipo_solicitante IN ('HUESPED', 'HOTEL')),
    asunto VARCHAR(160),
    tiene_inconveniente_hospedaje BOOLEAN NOT NULL DEFAULT FALSE,
    escalado_superadmin BOOLEAN NOT NULL DEFAULT FALSE,
    inconveniente_resuelto BOOLEAN NOT NULL DEFAULT FALSE,
    estado_conversacion VARCHAR(25) NOT NULL DEFAULT 'ABIERTA'
        CHECK (estado_conversacion IN ('ABIERTA', 'SOLO_LECTURA', 'CERRADA')),
    fecha_creacion TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    fecha_actualizacion TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_reserva_obligatoria_en_canal_hotel
        CHECK (canal <> 'RESERVA_HOTEL' OR (id_reserva IS NOT NULL AND id_hotel IS NOT NULL))
);

CREATE INDEX idx_conv_hotel ON conversacion_mensajeria(id_hotel, fecha_actualizacion DESC);
CREATE INDEX idx_conv_huesped ON conversacion_mensajeria(id_huesped, fecha_actualizacion DESC);
CREATE INDEX idx_conv_escalado ON conversacion_mensajeria(canal, escalado_superadmin, tiene_inconveniente_hospedaje);

-- Mensajes dentro de cada conversación con trazabilidad de operador/turno y estado de lectura por rol
CREATE TABLE mensaje_chat (
    id_mensaje UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_conversacion UUID NOT NULL REFERENCES conversacion_mensajeria(id_conversacion) ON DELETE CASCADE,
    id_usuario_remitente UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    remitente_lado VARCHAR(20) NOT NULL
        CHECK (remitente_lado IN ('HUESPED', 'HOTEL', 'SOPORTE', 'SISTEMA')),
    remitente_nombre VARCHAR(140) NOT NULL,
    remitente_rol_etiqueta VARCHAR(80) NOT NULL, -- Ej: 'Huésped', 'Recepción del Hotel', 'Administrador del Hotel', 'Soporte AlojaManta'
    categoria_mensaje VARCHAR(30) NOT NULL DEFAULT 'NORMAL'
        CHECK (categoria_mensaje IN ('NORMAL', 'INCONVENIENTE_HOSPEDAJE', 'NOVEDAD_APP', 'ESCALAMIENTO')),
    contenido TEXT NOT NULL,
    leido_por_huesped BOOLEAN NOT NULL DEFAULT FALSE,
    leido_por_hotel BOOLEAN NOT NULL DEFAULT FALSE,
    leido_por_soporte BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_envio TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_mensaje_conv_fecha ON mensaje_chat(id_conversacion, fecha_envio ASC);

-- ==============================================================================
-- 8. VISTAS DE ANÁLISIS DE DATOS Y BUSINESS INTELLIGENCE (BI)
-- ==============================================================================

-- 8.1 KPIs Hoteleros: Reservas, Ocupación, ADR, ALOS, Lead Time e Ingreso Directo al Hotel
CREATE OR REPLACE VIEW vista_analitica_kpis_hotel AS
SELECT 
    h.id_hotel,
    e.ruc,
    e.razon_social,
    h.nombre_comercial,
    p.nombre AS parroquia,
    COALESCE(h.sector, p.nombre) AS sector,
    DATE_TRUNC('month', r.fecha_check_in)::DATE AS mes,
    COUNT(r.id_reserva) AS total_reservas,
    SUM(r.noches) AS noches_cuarto_vendidas,
    SUM(r.total_reserva) AS ingresos_brutos_usd,
    SUM(r.subtotal_hospedaje) AS ingresos_hospedaje_usd,
    SUM(r.valor_comision_facturable_usd) AS total_comision_facturable_usd,
    SUM(r.monto_directo_hotel_usd) AS total_directo_hotel_usd,
    ROUND((SUM(r.subtotal_hospedaje) / NULLIF(SUM(r.noches), 0))::numeric, 2) AS adr_promedio_diario_usd,
    ROUND(AVG(r.noches)::numeric, 2) AS alos_estancia_promedio_noches,
    ROUND(AVG(r.dias_anticipacion_lead_time)::numeric, 1) AS lead_time_promedio_dias,
    ROUND(AVG(r.total_reserva)::numeric, 2) AS ticket_promedio_reserva_usd
FROM hotel h
JOIN empresa_propietaria e ON h.id_empresa = e.id_empresa
JOIN parroquia_manta p ON h.id_parroquia = p.id_parroquia
JOIN reserva r ON h.id_hotel = r.id_hotel
WHERE r.estado_reserva IN ('CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA')
GROUP BY h.id_hotel, e.ruc, e.razon_social, h.nombre_comercial, p.nombre, h.sector, DATE_TRUNC('month', r.fecha_check_in);

-- 8.2 Demografía de Turistas y Motivos de Viaje
CREATE OR REPLACE VIEW vista_analitica_demografia_turistas AS
SELECT 
    r.id_hotel,
    h.nombre_comercial AS hotel_nombre,
    r.pais_origen_turista,
    COALESCE(r.provincia_origen_turista, 'No Especificada') AS provincia_origen,
    r.motivo_viaje,
    COUNT(r.id_reserva) AS cantidad_viajes,
    SUM(r.cantidad_adultos + r.cantidad_ninos) AS total_pasajeros,
    SUM(r.noches) AS total_pernoctaciones,
    SUM(r.total_reserva) AS gasto_total_generado_usd,
    ROUND(AVG(r.total_reserva)::numeric, 2) AS gasto_promedio_por_viaje_usd
FROM reserva r
JOIN hotel h ON r.id_hotel = h.id_hotel
WHERE r.estado_reserva IN ('CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA')
GROUP BY r.id_hotel, h.nombre_comercial, r.pais_origen_turista, r.provincia_origen_turista, r.motivo_viaje;

-- 8.3 Rendimiento Territorial por las 7 Parroquias Oficiales de Manta
CREATE OR REPLACE VIEW vista_analitica_demanda_parroquias_manta AS
SELECT 
    p.nombre AS parroquia,
    p.tipo_zona,
    COUNT(DISTINCT h.id_hotel) AS cantidad_hoteles_activos,
    COALESCE(SUM(DISTINCT h.cantidad_habitaciones_registradas), 0) AS capacidad_habitaciones_parroquia,
    COUNT(r.id_reserva) AS total_reservas_captadas,
    COALESCE(SUM(r.noches), 0) AS total_noches_ocupadas,
    COALESCE(SUM(r.total_reserva), 0) AS volumen_total_ventas_usd,
    ROUND(AVG(r.total_reserva)::numeric, 2) AS ticket_promedio_zona_usd
FROM parroquia_manta p
LEFT JOIN hotel h ON p.id_parroquia = h.id_parroquia AND h.estado_hotel = 'ACTIVO'
LEFT JOIN reserva r ON h.id_hotel = r.id_hotel AND r.estado_reserva IN ('CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA')
GROUP BY p.nombre, p.tipo_zona;

-- 8.4 Conciliación Financiera Directa al Hotel, Métodos Activos y Mensualidad por Habitaciones
CREATE OR REPLACE VIEW vista_analitica_liquidacion_pagos_hotel AS
SELECT 
    h.id_hotel,
    e.ruc,
    h.nombre_comercial,
    h.modelo_cobro_plataforma,
    h.codigo_convenio,
    h.fecha_fin_convenio,
    h.cantidad_habitaciones_registradas,
    h.tarifa_mensual_por_habitacion_usd,
    (h.cantidad_habitaciones_registradas * h.tarifa_mensual_por_habitacion_usd) AS mensualidad_estimada_habitaciones_usd,
    COUNT(DISTINCT hmp.id_hotel_metodo_pago) AS metodos_pago_activos,
    COUNT(DISTINCT p.id_pago) AS transacciones_directas_aprobadas,
    COALESCE(SUM(p.monto_cobrado_usd), 0) AS total_cobrado_directo_hotel_usd,
    COALESCE(SUM(r.valor_comision_facturable_usd), 0) AS total_comision_facturable_usd,
    COALESCE(SUM(r.monto_directo_hotel_usd), 0) AS total_reservas_directo_hotel_usd
FROM hotel h
JOIN empresa_propietaria e ON h.id_empresa = e.id_empresa
LEFT JOIN hotel_metodo_pago hmp ON h.id_hotel = hmp.id_hotel AND hmp.activo = TRUE
LEFT JOIN reserva r ON h.id_hotel = r.id_hotel AND r.estado_reserva IN ('CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA')
LEFT JOIN pago_pasarela p ON r.id_reserva = p.id_reserva AND p.estado_pago = 'APROBADO'
GROUP BY h.id_hotel, e.ruc, h.nombre_comercial, h.modelo_cobro_plataforma, h.codigo_convenio, h.fecha_fin_convenio,
         h.cantidad_habitaciones_registradas, h.tarifa_mensual_por_habitacion_usd;

-- 8.5 Auditoría de Accesos, Creador de Hoteles y Log de Errores
CREATE OR REPLACE VIEW vista_analitica_auditoria_y_errores AS
SELECT 
    u.id_usuario,
    CONCAT(u.nombres, ' ', u.apellidos) AS usuario_nombre,
    u.email,
    r.nombre AS rol_principal,
    u.ultimo_login_at,
    u.ultimo_login_ip,
    COUNT(DISTINCT CASE WHEN b.evento = 'LOGIN_EXITOSO' THEN b.id_auditoria END) AS logins_exitosos,
    COUNT(DISTINCT CASE WHEN b.evento = 'LOGIN_FALLIDO' THEN b.id_auditoria END) AS logins_fallidos,
    COUNT(DISTINCT h_creado.id_hotel) AS hoteles_creados,
    COUNT(DISTINCT err.id_error) AS errores_registrados,
    MAX(err.fecha_error) AS ultimo_error_fecha
FROM usuario u
JOIN rol r ON u.id_rol_predeterminado = r.id_rol
LEFT JOIN bitacora_auditoria b ON u.id_usuario = b.id_usuario
LEFT JOIN hotel h_creado ON u.id_usuario = h_creado.creado_por_usuario_id
LEFT JOIN log_errores_sistema err ON u.id_usuario = err.id_usuario
GROUP BY u.id_usuario, u.nombres, u.apellidos, u.email, r.nombre, u.ultimo_login_at, u.ultimo_login_ip;

-- 8.6 Desempeño Operativo por Usuario y Rol
CREATE OR REPLACE VIEW vista_analitica_desempeno_usuarios AS
SELECT 
    u.id_usuario,
    CONCAT(u.nombres, ' ', u.apellidos) AS usuario_nombre,
    u.email,
    r.nombre AS rol_nombre,
    h.nombre_comercial AS hotel_asignado,
    COUNT(DISTINCT res.id_reserva) AS vouchers_validados_en_recepcion,
    COUNT(DISTINCT pag.id_pago) AS pagos_validados_por_operador,
    COUNT(DISTINCT b.id_auditoria) AS total_acciones_auditadas
FROM usuario u
JOIN rol r ON u.id_rol_predeterminado = r.id_rol
LEFT JOIN usuario_hotel_acceso uha ON u.id_usuario = uha.id_usuario AND uha.activo = TRUE
LEFT JOIN hotel h ON uha.id_hotel = h.id_hotel
LEFT JOIN reserva res ON u.id_usuario = res.validado_por_usuario_id
LEFT JOIN pago_pasarela pag ON u.id_usuario = pag.validado_por_usuario_id
LEFT JOIN bitacora_auditoria b ON u.id_usuario = b.id_usuario
GROUP BY u.id_usuario, u.nombres, u.apellidos, u.email, r.nombre, h.nombre_comercial;

-- ==============================================================================
-- 9. DATOS SEMILLA BASE (PARROQUIAS, CATÁLOGOS, ROLES, PERMISOS, PARÁMETROS)
-- ==============================================================================

-- 9.1 Las 7 Parroquias Oficiales del Cantón Manta (según Catastro Oficial)
INSERT INTO parroquia_manta (id_parroquia, nombre, tipo_zona, descripcion) VALUES
(1, 'Manta', 'URBANA', 'Cabecera cantonal, Centro Cívico, Puerto, Playa El Murciélago y zona Barbasquillo'),
(2, 'Tarqui', 'URBANA', 'Zona comercial y pesquera tradicional, Playa de Tarqui y Parque del Marisco'),
(3, 'Los Esteros', 'URBANA', 'Sector industrial pesquero, Playa Los Esteros y Aeropuerto Eloy Alfaro (MEC)'),
(4, 'Eloy Alfaro', 'URBANA', 'Parroquia urbana residencial y de acceso suroriental de Manta'),
(5, 'San Mateo', 'RURAL', 'Puerto pesquero artesanal, miradores costeros y playas de surf'),
(6, 'Santa Marianita', 'RURAL', 'Playa de olas abiertas y capital ecuatoriana del Kitesurf'),
(7, 'San Lorenzo', 'RURAL', 'Reserva marina y costera Pacoche, faro y ecoturismo de tortugas');

-- 9.2 Modalidades de Alojamiento
INSERT INTO tipo_alojamiento (id_tipo_alojamiento, denominacion, descripcion) VALUES
('HOTEL', 'Hotel', 'Establecimiento con habitaciones privadas y servicios hoteleros completos'),
('HOSTAL', 'Hostal', 'Alojamiento económico con habitaciones privadas o compartidas'),
('HOSTERIA', 'Hostería', 'Alojamiento turístico en entorno campestre o de playa con áreas recreativas'),
('APART_HOTEL', 'Apart-Hotel', 'Suites o departamentos amoblados con servicio hotelero'),
('CABANAS', 'Cabañas', 'Alojamientos independientes ecológicos o frente al mar'),
('RESORT', 'Resort', 'Complejo vacacional integral con piscinas, gastronomía y entretenimiento');

-- 9.3 Categorías por Estrellas
INSERT INTO categoria_hotel (id_categoria, estrellas, denominacion) VALUES
('5_ESTRELLAS', 5, '5 Estrellas'),
('4_ESTRELLAS', 4, '4 Estrellas'),
('3_ESTRELLAS', 3, '3 Estrellas'),
('2_ESTRELLAS', 2, '2 Estrellas'),
('1_ESTRELLA', 1, '1 Estrella');

-- 9.4 Parámetros Generales del Sistema
INSERT INTO parametro_sistema (id_parametro, valor, tipo_dato, descripcion) VALUES
('IVA_PORCENTAJE_VIGENTE', '15.00', 'NUMBER', 'Porcentaje de IVA vigente aplicado a reservas (15.00 ordinario u 8.00 feriado turístico)'),
('IVA_FERIADO_ACTIVO', 'false', 'BOOLEAN', 'Interruptor global para aplicar tarifa reducida de IVA al 8% en feriados turísticos'),
('TASA_PERNOCTACION_USD', '2.50', 'NUMBER', 'Tasa municipal de pernoctación turística por noche en Manta (USD)'),
('CONVENIO_COMISION_PCT', '0.00', 'NUMBER', 'Porcentaje facturable por AlojaManta al hotel durante el convenio vigente (0%)'),
('POST_CONVENIO_COMISION_PCT', '10.00', 'NUMBER', 'Porcentaje estándar facturable al hotel al cierre mensual tras finalizar convenio'),
('TARIFA_MENSUAL_HABITACION_USD', '2.50', 'NUMBER', 'Tarifa mensual referencial por habitación registrada para esquema de suscripción');

-- 9.5 Roles del Sistema (RBAC)
INSERT INTO rol (id_rol, nombre, descripcion, nivel_jerarquia) VALUES
('SUPERADMIN', 'Superadministrador AlojaManta', 'Control global del catastro, usuarios, convenios, liquidaciones y auditoría cantonal', 1),
('ADMIN_HOTEL', 'Gerente / Administrador de Hotel', 'Administración del establecimiento, galería, métodos de pago propios y personal del hotel', 2),
('REVENUE_MANAGER', 'Revenue & Pricing Manager', 'Gestión de tarifas, cupos diarios, temporadas, Stop Sell y analítica ADR', 3),
('RECEPCIONISTA', 'Recepcionista Front Desk', 'Validación de vouchers RES-XXXXX + PIN, verificación de transferencias, cobros en recepción y registro de comprobante del hotel', 4),
('AUDITOR_CONTABLE', 'Auditor / Contador del Hotel', 'Conciliación de pagos directos del hotel, estados de cuenta mensuales e indicadores BI', 4),
('HUESPED', 'Huésped / Cliente Web', 'Búsqueda de alojamientos, reserva en línea con pago directo al hotel, voucher PDF y reseñas', 5);

-- 9.6 Catálogo de Permisos Granulares (12 permisos)
INSERT INTO permiso (id_permiso, modulo, descripcion) VALUES
('hoteles:crear', 'HOTELES', 'Dar de alta un nuevo establecimiento y empresa propietaria en el catastro'),
('hoteles:editar', 'HOTELES', 'Editar datos comerciales, ubicación, galería, políticas y convenio del hotel'),
('hoteles:eliminar', 'HOTELES', 'Pausar o dar de baja un establecimiento del portal público'),
('tarifas:ajustar_cupos', 'TARIFAS', 'Modificar cupos diarios y activar parada de ventas (Stop Sell)'),
('tarifas:gestionar_precios', 'TARIFAS', 'Configurar temporadas y modificar tarifas por tipo de habitación'),
('reservas:validar_voucher', 'RESERVAS', 'Validar código de confirmación RES-XXXXX y PIN a la llegada del huésped'),
('pagos:conciliar', 'PAGOS', 'Consultar pagos directos al hotel, historial de transacciones y liquidaciones mensuales'),
('pagos:configurar_metodos', 'METODOS_PAGO', 'Configurar y activar los métodos de pago propios del hotel (pasarela, PayPhone, DeUna, banco y recepción)'),
('pagos:validar_transferencias', 'PAGOS', 'Verificar comprobantes de transferencia bancaria y registrar cobros presenciales en recepción'),
('analitica:ver_kpis', 'ANALITICA', 'Consultar tableros de KPIs (ADR, ALOS, Lead Time, demografía y liquidaciones)'),
('auditoria:ver_logs', 'AUDITORIA', 'Consultar bitácora de inicios de sesión, acciones y log de errores del sistema'),
('usuarios:gestionar', 'USUARIOS', 'Crear cuentas, asignar roles y vincular múltiples hoteles a un usuario');

-- 9.7 Permisos por Rol
INSERT INTO rol_permiso (id_rol, id_permiso)
SELECT 'SUPERADMIN', id_permiso FROM permiso;

INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('ADMIN_HOTEL', 'hoteles:editar'),
('ADMIN_HOTEL', 'tarifas:ajustar_cupos'),
('ADMIN_HOTEL', 'tarifas:gestionar_precios'),
('ADMIN_HOTEL', 'reservas:validar_voucher'),
('ADMIN_HOTEL', 'pagos:conciliar'),
('ADMIN_HOTEL', 'pagos:configurar_metodos'),
('ADMIN_HOTEL', 'pagos:validar_transferencias'),
('ADMIN_HOTEL', 'analitica:ver_kpis'),
('ADMIN_HOTEL', 'auditoria:ver_logs'),
('ADMIN_HOTEL', 'usuarios:gestionar');

INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('REVENUE_MANAGER', 'tarifas:ajustar_cupos'),
('REVENUE_MANAGER', 'tarifas:gestionar_precios'),
('REVENUE_MANAGER', 'analitica:ver_kpis');

INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('RECEPCIONISTA', 'reservas:validar_voucher'),
('RECEPCIONISTA', 'pagos:validar_transferencias'),
('RECEPCIONISTA', 'pagos:conciliar');

INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('AUDITOR_CONTABLE', 'pagos:conciliar'),
('AUDITOR_CONTABLE', 'analitica:ver_kpis'),
('AUDITOR_CONTABLE', 'auditoria:ver_logs');

-- ==============================================================================
-- 10. CARGA COMPLETA DEL CATASTRO OFICIAL: 116 ESTABLECIMIENTOS DE MANTA
-- ==============================================================================

-- 1. USUARIOS DEMO INICIALES (CONTRASENAS FICTICIAS SOLO PARA DESARROLLO)
INSERT INTO usuario (id_usuario, id_rol_predeterminado, email, password_hash, nombres, apellidos, identificacion, telefono_whatsapp, es_superadmin, activo) VALUES
('00000000-0000-4000-a000-000000000001', 'SUPERADMIN', 'admin@alojamanta.ec', '$argon2id$v=19$m=65536,t=3,p=1$DEMO_ONLY_HASH_SUPERADMIN', 'Carlos', 'Admin', '1310000001', '+593991001001', TRUE, TRUE),
('00000000-0000-4000-a000-000000000002', 'ADMIN_HOTEL', 'direccion@voyagermanta.ec', '$argon2id$v=19$m=65536,t=3,p=1$DEMO_ONLY_HASH_ADMIN_HOTEL', 'Ana', 'Administradora', '1310000002', '+593982031212', FALSE, TRUE),
('00000000-0000-4000-a000-000000000003', 'REVENUE_MANAGER', 'revenue@voyagermanta.ec', '$argon2id$v=19$m=65536,t=3,p=1$DEMO_ONLY_HASH_REVENUE', 'María', 'Revenue', '1310000003', '+593993224403', FALSE, TRUE),
('00000000-0000-4000-a000-000000000004', 'RECEPCIONISTA', 'recepcion@voyagermanta.ec', '$argon2id$v=19$m=65536,t=3,p=1$DEMO_ONLY_HASH_RECEPCION', 'Juan', 'Recepción', '1310000004', '+593981002004', FALSE, TRUE),
('00000000-0000-4000-a000-000000000005', 'AUDITOR_CONTABLE', 'auditoria@voyagermanta.ec', '$argon2id$v=19$m=65536,t=3,p=1$DEMO_ONLY_HASH_AUDITOR', 'Laura', 'Auditora', '1310000005', '+593994112233', FALSE, TRUE)
ON CONFLICT (email) DO NOTHING;

-- 2. EMPRESAS PROPIETARIAS (111 RUCs ÚNICOS PARA 116 ESTABLECIMIENTOS)
INSERT INTO empresa_propietaria (id_empresa, ruc, razon_social, representante_legal_nombres, representante_legal_identificacion, representante_legal_email, representante_legal_telefono, direccion_matriz, creado_por_usuario_id) VALUES
(1, '0103405833001', 'De Cian Opitz Robert', 'De Cian Opitz Robert', '0103405833', 'robdecian@gmail.com', '0968817854', 'Calle 24-A, M2, S/N', '00000000-0000-4000-a000-000000000001'),
(2, '0200508570001', 'Gavilanes Gutierrez Luis Alberto', 'Gavilanes Gutierrez Luis Alberto', '0200508570', 'lgavilanes1960@gmail.com', '0995000437', 'AV. 113, CALLE 117, S/N', '00000000-0000-4000-a000-000000000001'),
(3, '0603073776001', 'Santamaria Philco Alex Andres', 'Santamaria Philco Alex Andres', '0603073776', 'alansaphi@gmail.com', '0962596059', 'Los Gavilanes, Calle Principal, Vía a Colegio Talentos, S/N', '00000000-0000-4000-a000-000000000001'),
(4, '0700777592001', 'Coronel Valarezo Fanny Rosa Aurora', 'Coronel Valarezo Fanny Rosa Aurora', '0700777592', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(5, '0802757294001', 'Zambrano Quiroz Freddy Jhonny', 'Zambrano Quiroz Freddy Jhonny', '0802757294', 'jhonny.zambrano@hotmail.com', '052381056', 'calle principal, calle secundarias, 6', '00000000-0000-4000-a000-000000000001'),
(6, '0803059245001', 'Cabeza Bazan Yolanda Emerita', 'Cabeza Bazan Yolanda Emerita', '0803059245', 'losesteroshostal@gmail.com', '0987751701', 'AV. 104, CALLE 121 Y 122, S/N', '00000000-0000-4000-a000-000000000001'),
(7, '0904994795001', 'Mantuano Anchundia Carmen Bernaldina', 'Mantuano Anchundia Carmen Bernaldina', '0904994795', 'carmenyyuber@gmail.com', '0959112984', '107, AV. 105, 108', '00000000-0000-4000-a000-000000000001'),
(8, '0913279089001', 'Mendoza Cedeño Edison Antonio', 'Mendoza Cedeño Edison Antonio', '0913279089', 'keniazambranom@hotmail.com', '052381932', 'AV. OLIVA MIRANDA, TERCERA TRANSVERSAL, SOLAR 13, 14 Y 15', '00000000-0000-4000-a000-000000000001'),
(9, '0921306098001', 'Montalvan Acosta Pedro Isidoro', 'Montalvan Acosta Pedro Isidoro', '0921306098', 'pedro_montalvan18@hotmail.com', '0991995331', 'AV. MALECON, Malecón, S/N', '00000000-0000-4000-a000-000000000001'),
(10, '0927852277001', 'Cerda Castillo Rolando Guillermo', 'Cerda Castillo Rolando Guillermo', '0927852277', NULL, NULL, 'VIA SAN LORENZO SECTOR BOSQUE DE PACOCHE', '00000000-0000-4000-a000-000000000001'),
(11, '0950683375001', 'Hidalgo Velasquez Edy Eduardo', 'Hidalgo Velasquez Edy Eduardo', '0950683375', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(12, '0959920927001', 'Armstrong George', 'Armstrong George', '0959920927', 'vpicoe@hotmail.com', '0981929871', 'calle bella vista, calle malecon, 0000', '00000000-0000-4000-a000-000000000001'),
(13, '0961914934001', 'Oliveira Macias Jhonny Albino', NULL, NULL, 'luzjazmin21@gmail.com', '0999704674', '12, 23, s/n', '00000000-0000-4000-a000-000000000001'),
(14, '0963198379001', 'Marquez Marquez Massiel Katherine', NULL, NULL, 'massielmarquez19@gmail.com', '0983181664', 'VIA MANTA MONTECRISTI, DIAGONAL AL HOSPITAL IESS MANT, S/N', '00000000-0000-4000-a000-000000000001'),
(15, '0963925045001', 'Muentes Mera Victor Yandry', NULL, NULL, 'hostalcanarias@hotmail.com', '0984256348', 'CALLE 30, AV FLAVIO REYES, AV FLAVIO REYES', '00000000-0000-4000-a000-000000000001'),
(16, '0964994115001', 'Mamane Naomi', NULL, NULL, 'intiquillahotelreservas@gmail.com', '0989617726', 'LOTIZACIÓN LOS ESTEROS, LA TRAVESIA, LOTES 54', '00000000-0000-4000-a000-000000000001'),
(17, '0991429360001', 'Manhost S.A.', 'Lecaros Arca Richard', NULL, 'contraloria@mantahosthotel.com', '0967600540', 'VIA BARBASQUILLO, SN, S/N', '00000000-0000-4000-a000-000000000001'),
(18, '0992669780001', 'Servicios E Inmobiliaria Ata&far S.A.', 'Alcivar Robles Pedro Rafael', NULL, 'hotelportovelhoecuador@gmail.com', '0999366644', 'U11, Vía barbasquillo, Lote 10 11 y 12', '00000000-0000-4000-a000-000000000001'),
(19, '0992855592001', 'Fideicomiso Mercantil Hotel Sail Plaza Manta Ecuador', 'Fidunegocios S.A. Administradora De Fondos Y Fideicomisos', NULL, 'dguijarro@wyndhamsailplazamanta.com', '0999542857', 'VIA A BARBASQUILLO KM 1,7, VIA A BARBASQUILLO, 000', '00000000-0000-4000-a000-000000000001'),
(20, '1002180394001', 'Miño Jativa Mario Javier', 'Miño Jativa Mario Javier', '1002180394', 'goldenmario1234@gmail.com', '052620113', 'AV. M - 1, CALLE 24, S/N', '00000000-0000-4000-a000-000000000001'),
(21, '1300071402001', 'Vallejo Escobar Pedro Vicente', 'Vallejo Escobar Pedro Vicente', '1300071402', 'hopainn@gmail.com', NULL, 'AV. 106 101 Y CALLE 101 Y 102', '00000000-0000-4000-a000-000000000001'),
(22, '1300165410001', 'Espinoza Barcia Marcos Eduardo', 'Espinoza Barcia Marcos Eduardo', '1300165410', NULL, NULL, 'FLAVIO REYES Y CALLE 29 #110 *B/ UMIÑA', '00000000-0000-4000-a000-000000000001'),
(23, '1300414156001', 'Palma Franco Edith Yolanda', 'Palma Franco Edith Yolanda', '1300414156', 'almacenolayitadocelectro2016@yahoo.com', '0988850850', 'CALLE 8, AV 7, S/N', '00000000-0000-4000-a000-000000000001'),
(24, '1300630330001', 'Guanoluisa Guanoluisa Leonidas', 'Guanoluisa Guanoluisa Leonidas', '1300630330', NULL, NULL, 'AVDA 24 DE MAYO Y AVDA 9 ESQ', '00000000-0000-4000-a000-000000000001'),
(25, '1301845341001', 'Mendoza Pinargote Ramon Vicente', 'Mendoza Pinargote Ramon Vicente', '1301845341', 'torresdelnortehotel@gmail.com', '0983970718', 'calle 306, av 113, av113', '00000000-0000-4000-a000-000000000001'),
(26, '1302014756001', 'Triviño Montalvan Digna Landi', 'Triviño Montalvan Digna Landi', '1302014756', 'jessicarobles1427@gmail.com', '0988841580', 'LA CASCADA, AV. SAN LORENZO, S/N', '00000000-0000-4000-a000-000000000001'),
(27, '1302486046001', 'Paredes Saltos Jenny Monserrate', 'Paredes Saltos Jenny Monserrate', '1302486046', 'guillo_086@hotmail.com', '0985323753', 'AV. 23, CALLE 20, S/N', '00000000-0000-4000-a000-000000000001'),
(28, '1302606627001', 'Bravo Moreira Nexar Antonio', 'Bravo Moreira Nexar Antonio', '1302606627', 'hostalloscactus56@gmail.com', '0980938147', 'Vía Manta Jaramijo, Divino Niño, LOTE 56', '00000000-0000-4000-a000-000000000001'),
(29, '1303415739001', 'Mendoza Moreira Marcelina', 'Mendoza Moreira Marcelina', '1303415739', NULL, NULL, 'VILLAMARINA MZ V4 LOTE 05', '00000000-0000-4000-a000-000000000001'),
(30, '1303479826001', 'Lopez Alonzo Hamilton Nery', 'Lopez Alonzo Hamilton Nery', '1303479826', NULL, NULL, 'CDLA. UNIVERSITARIA', '00000000-0000-4000-a000-000000000001'),
(31, '1303501033001', 'Peña Hidalgo Narcisa Clara', 'Peña Hidalgo Narcisa Clara', '1303501033', 'hostalmarytierra@gmail.com', NULL, 'AV. FLAVIO REYES Y CALLE 29', '00000000-0000-4000-a000-000000000001'),
(32, '1303591422001', 'Alvia Reyes Antonio Eduardo', 'Alvia Reyes Antonio Eduardo', '1303591422', NULL, NULL, 'CALLE 23 Y AV. CIRCUNVALACION Y FLAVIO REYES', '00000000-0000-4000-a000-000000000001'),
(33, '1303652547001', 'Alava Avila Mercy Morayma Jazmine', 'Alava Avila Mercy Morayma Jazmine', '1303652547', NULL, NULL, 'CALLE 27 AV. FLAVIO REYES', '00000000-0000-4000-a000-000000000001'),
(34, '1303756934001', 'Soledispa Mero Pastora Soledad', 'Soledispa Mero Pastora Soledad', '1303756934', 'solepasmero@hotmail.com', '0991176789', 'AV 103, CALLE 113 Y 114, 589', '00000000-0000-4000-a000-000000000001'),
(35, '1304035684001', 'Loor Cevallos Patricia Asuncion', 'Loor Cevallos Patricia Asuncion', '1304035684', NULL, NULL, 'C.12 VIA SAN MATEO', '00000000-0000-4000-a000-000000000001'),
(36, '1304309915001', 'Gonzembach Pinoargote Grace Gina', 'Gonzembach Pinoargote Grace Gina', '1304309915', NULL, NULL, 'CALLE 104 AVE. 105 ESQ.', '00000000-0000-4000-a000-000000000001'),
(37, '1304572165001', 'Arteaga Zambrano Rosa Teresa', 'Arteaga Zambrano Rosa Teresa', '1304572165', NULL, NULL, 'Av. 4 de noviembre, Calle 320, Calle 319', '00000000-0000-4000-a000-000000000001'),
(38, '1304923038001', 'Avellan Zambrano Jorge Luis', 'Avellan Zambrano Jorge Luis', '1304923038', NULL, NULL, 'CALLE 3 Y AV. 3 VÍA SAN MATEO CIUDADELA MEDITERRANEO', '00000000-0000-4000-a000-000000000001'),
(39, '1304989526001', 'Cedeño Vega Laura Jessenia', 'Cedeño Vega Laura Jessenia', '1304989526', 'epibaque@yahoo.com', '0982264746', '102, AVENIDA 105, S/N', '00000000-0000-4000-a000-000000000001'),
(40, '1305272187001', 'Cevallos Cedeño Amantilia Monserrate', 'Cevallos Cedeño Amantilia Monserrate', '1305272187', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(41, '1305966838001', 'Vera Marchan Eddie Fernando', 'Vera Marchan Eddie Fernando', '1305966838', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(42, '1306112101001', 'Flores Franco Carmen Maritza', 'Flores Franco Carmen Maritza', '1306112101', 'carmen.flores68@hotmail.com', '0997681388', '108, AV. 101, S/N', '00000000-0000-4000-a000-000000000001'),
(43, '1306112911001', 'Vera Marchan Eduardo Antonio', 'Vera Marchan Eduardo Antonio', '1306112911', 'hostalmanakin@hotmail.com', '042620413', '20, AVE 12, S/N', '00000000-0000-4000-a000-000000000001'),
(44, '1306375682001', 'Velez Velez Lady Elizabeth', 'Velez Velez Lady Elizabeth', '1306375682', 'mantaairporthotel@gmail.com', '052384045', 'AV MANTA ROCAFUERTE, PUERTO AEROPUERTO, LOTE 56', '00000000-0000-4000-a000-000000000001'),
(45, '1306882463001', 'Garcia Monge Doris Edith', 'Garcia Monge Doris Edith', '1306882463', NULL, NULL, 'CALLE 2 10 AVENIDA 5', '00000000-0000-4000-a000-000000000001'),
(46, '1306887868001', 'Cuaces Oviedo Rosa Elvira', 'Cuaces Oviedo Rosa Elvira', '1306887868', 'rosacuaces72@hotmail.com', '0985336661', 'PRINCIPAL, AV. UNIVERSITARIA, S/N', '00000000-0000-4000-a000-000000000001'),
(47, '1307112332001', 'Zambrano Macias Kenia Marisol', 'Zambrano Macias Kenia Marisol', '1307112332', 'keniazambranom@gmail.com', '052382698', 'AV. OLIVA MIRANDA, ONOFRE DE GENNA, S/N', '00000000-0000-4000-a000-000000000001'),
(48, '1307382224001', 'Lopez Feiz Magaly Guadalupe', 'Lopez Feiz Magaly Guadalupe', '1307382224', 'vanessabarberancedeno@gmail.com', '0995069031', '108, AV. 103, S/N', '00000000-0000-4000-a000-000000000001'),
(49, '1307426682001', 'Holguin Muentes Carmen Piedad', 'Holguin Muentes Carmen Piedad', '1307426682', 'hostalcaidadelsol81@gmail.com', '0988085028', 'CALLE PRINCIPAL, SD, SD', '00000000-0000-4000-a000-000000000001'),
(50, '1307763712001', 'Garcia Mero Walter Ecuador', 'Garcia Mero Walter Ecuador', '1307763712', 'walter_garciamero@hotmail.com', '0993854100', 'Vía Manta Rocafuerte km 41/2 calle principal2, Loma d Agencia de transito, SN', '00000000-0000-4000-a000-000000000001'),
(51, '1307983179001', 'Zambrano Arteaga Maria Magdalena', 'Zambrano Arteaga Maria Magdalena', '1307983179', 'zambrano.magdalena@gmail.com', '052620000', 'Avenida Flavio Reyes, Calle 32, S/N', '00000000-0000-4000-a000-000000000001'),
(52, '1308127222001', 'Orama Quijije Jenny Mayra', 'Orama Quijije Jenny Mayra', '1308127222', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(53, '1308360138001', 'Lopez Tumbaco Silvia Alexandra', 'Lopez Tumbaco Silvia Alexandra', '1308360138', 'reservasbrisasdelpacifico@hotmail.com', '0994679801', 'AV. 102, CALLE 108, S/N', '00000000-0000-4000-a000-000000000001'),
(54, '1308444916001', 'De la Cruz Mendoza Jorge Luis', 'De la Cruz Mendoza Jorge Luis', '1308444916', NULL, '0939573281', 'CALLE 114, AV. 108 BARRIO LOS TRES REYES, SN', '00000000-0000-4000-a000-000000000001'),
(55, '1308660941001', 'Vallejo Zambrano Maria Angelica', 'Vallejo Zambrano Maria Angelica', '1308660941', 'angievallejo@hotmail.com', '0992740863', '31, AV. FLAVIO REYES, S/N', '00000000-0000-4000-a000-000000000001'),
(56, '1308853553001', 'Loor Achong Silvia Vanessa', 'Loor Achong Silvia Vanessa', '1308853553', 'costaverdehostal@gmail.com', '0984929590', 'AV. 8, CALLE 13, S/N', '00000000-0000-4000-a000-000000000001'),
(57, '1309064481001', 'Davalos Andrade Nanci Cecilia', 'Davalos Andrade Nanci Cecilia', '1309064481', NULL, NULL, 'AV. FLAVIO REYES Y CALLE 20', '00000000-0000-4000-a000-000000000001'),
(58, '1309661054001', 'Macias Arauz Gustavo Junior', 'Macias Arauz Gustavo Junior', '1309661054', 'jrmarauz@hotmail.com', '0987202573', 'av 107, calle 103, S/N', '00000000-0000-4000-a000-000000000001'),
(59, '1309661112001', 'Hermida Intriago Cristhian Enrique', 'Hermida Intriago Cristhian Enrique', '1309661112', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(60, '1309702288001', 'Quiroz Ponce Celso Nazario', 'Quiroz Ponce Celso Nazario', '1309702288', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(61, '1309902771001', 'Pico Arteaga Fabricio Daniel', 'Pico Arteaga Fabricio Daniel', '1309902771', NULL, NULL, 'VIA CIRCUNVALACION TRAMO 1', '00000000-0000-4000-a000-000000000001'),
(62, '1310227275001', 'De la Cruz Carreño Viviana Alexandra', 'De la Cruz Carreño Viviana Alexandra', '1310227275', 'viviana.1982@hotmail.com', '0990927132', 'CALLE 119 Y AV. 104 BARRIO EL PARAISO', '00000000-0000-4000-a000-000000000001'),
(63, '1310314057001', 'Mendoza Guanoluisa Evelyn Carolina', 'Mendoza Guanoluisa Evelyn Carolina', '1310314057', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(64, '1310355944001', 'Cedeño Bermudez Roque Ivan', 'Cedeño Bermudez Roque Ivan', '1310355944', 'sanroquehostal@gmail.com', '0982588184', 'VIA MANTA ROCAFUERTE, calle 407, LOTE 8 MZ A', '00000000-0000-4000-a000-000000000001'),
(65, '1310412935001', 'Merchan Ponce Roberto Carlos', 'Merchan Ponce Roberto Carlos', '1310412935', 'asi.contabilidad@yormarihotel.com', '052624375', '19, AV. 14, S/N', '00000000-0000-4000-a000-000000000001'),
(66, '1311435018001', 'Vallejo Calderon Pedro Vicente', 'Vallejo Calderon Pedro Vicente', '1311435018', 'hopainn623@gmail.com', '0999520844', 'AVENIDA 106, CALLE 101, 1', '00000000-0000-4000-a000-000000000001'),
(67, '1311772139001', 'Cañarte Mero Maria Jasmin', 'Cañarte Mero Maria Jasmin', '1311772139', 'hostal_porto_alegre@hotmail.com', '0988685949', 'Avenida 35, Calle 27, S/N', '00000000-0000-4000-a000-000000000001'),
(68, '1311847907001', 'Lara Ponce Karla Ximena', 'Lara Ponce Karla Ximena', '1311847907', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(69, '1313413013001', 'Loor Cedeño Marlon Ariolfo', 'Loor Cedeño Marlon Ariolfo', '1313413013', 'luzdeaurorahotel@gmail.com', '0962794352', 'AV. 113, CALLE U 3, VILLA 23', '00000000-0000-4000-a000-000000000001'),
(70, '1313591370001', 'Vera Delgado Juan Andres', 'Vera Delgado Juan Andres', '1313591370', 'andyvera492@gmail.com', '0959839180', 'SANTA MARIANITA, VÍA A LIGUIQUI, S/N', '00000000-0000-4000-a000-000000000001'),
(71, '1314685171001', 'Macias Peñarrieta Michelle Jamilet', 'Macias Peñarrieta Michelle Jamilet', '1314685171', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(72, '1315075885001', 'Macias Arauz Gustavo Adolfo', 'Macias Arauz Gustavo Adolfo', '1315075885', 'maciasadolfo2023@gmail.com', '0980872928', 'CALLE 39, 136, LOTES 1 2', '00000000-0000-4000-a000-000000000001'),
(73, '1315728533001', 'Cahuasqui Arauz Mario Fabian', 'Cahuasqui Arauz Mario Fabian', '1315728533', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(74, '1315728905001', 'De la Cruz Alarcon Nataly Yuleisy', 'De la Cruz Alarcon Nataly Yuleisy', '1315728905', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(75, '1350113237001', 'Muentes Cañarte Luz Jazmin', 'Muentes Cañarte Luz Jazmin', '1350113237', 'luzjazmin21@hotmail.com', '0998146634', '28, AV. 35, S/N', '00000000-0000-4000-a000-000000000001'),
(76, '1351080062001', 'Muñoz Machacury Bianca Jhulley', 'Muñoz Machacury Bianca Jhulley', '1351080062', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(77, '1390142389001', 'Mantaoro Hotelera Manta S.A.', 'Delgado Garcia Ana Maria', NULL, 'plopez@hotelesoroverde.com', '0967098031', 'Av. Malecon, Calle 23, S/N', '00000000-0000-4000-a000-000000000001'),
(78, '1391739680001', 'Joima S. A.', 'Gomez Moreira Juan Jose', NULL, 'gerencia@hotelperlaspondylus.com', '052613074', 'avenida 3, calle 15, sn', '00000000-0000-4000-a000-000000000001'),
(79, '1391764944001', 'Hotel Cabañas Balandra S.A.', 'Andrade Herrera Paul Sebastian', NULL, 'contabilidad@balandrahotel.com', '052625550', 'AV. 7, CALLE 20, S/N', '00000000-0000-4000-a000-000000000001'),
(80, '1391765983001', 'Ecuadorkitesurf S.A.', NULL, NULL, NULL, NULL, 'Malecón Santa Marianita, Malecón, S/N', '00000000-0000-4000-a000-000000000001'),
(81, '1391837879001', 'Fishturismo S.A.', 'Estrada Medranda Deccy Isabel', NULL, 'info@aquamarinamanta.com', '05-500-260', 'Via al Aeropuerto - Sector El Palmar, Via Manta Rocafuerte, sn', '00000000-0000-4000-a000-000000000001'),
(82, '1391844697001', 'Fiallo & Fiallo Servicios Hoteleros Fhs S.A.', 'Fiallo Grunauer Ermel Guillermo', NULL, 'costos@hotelposeidon-manta.com', '055002800', 'PRINCIPAL, A LADO DE HOTEL MANTAHOST, S/N', '00000000-0000-4000-a000-000000000001'),
(83, '1391883714001', 'Nefamavi S.A.', 'Macias Viteri Diego Armando', NULL, 'contabilidad@naviohotel.com', '056053146', 'U10, B, S/N', '00000000-0000-4000-a000-000000000001'),
(84, '1391922914001', 'Hoteleria y Turismo del Ecuador, Turiscuador S.A.', 'Saenz Baque Carlos Dionisio', NULL, 'playamar.hotel@yahoo.com', '0999394798', 'CALLE 19, AVENIDA 12, SN', '00000000-0000-4000-a000-000000000001'),
(85, '1391931923001', 'Interdelacruz S.A.', 'De La Cruz Carreño Jaime Antonio', NULL, 'interdelacruzsa21@gmail.com', '0986233099', 'CALLE UMIÑA, AVENIDA MARIA AUXILIADORA, s/n', '00000000-0000-4000-a000-000000000001'),
(86, '1391932704001', 'Stellablu S.A.S.', 'Maya Rosero Blanca Gloria Esther', NULL, 'ddisercon@gmail.com', '0992373460', 'AVENIDA UNIVERSITARIA 7, AVENIDA UNIVERSITARIA 4, SN', '00000000-0000-4000-a000-000000000001'),
(87, '1391935426001', 'Mantaportcruz S.A.S.', 'De La Cruz Carreño Carmen Dolores', NULL, 'mantaportcruz@gmail.com', '0939518473', 'AVENIDA 7, CALLE 18, S/N', '00000000-0000-4000-a000-000000000001'),
(88, '1391935852001', 'Santa Fe Hotel Servicios y Alojamiento S.A.S.', 'Fernandez Mendoza Maria Rosanni', NULL, 'reservashotelsantafemanta@gmail.com', '0984865545', '16 Y 17, AVENIDA 23, 17', '00000000-0000-4000-a000-000000000001'),
(89, '1391935987001', 'Surf Hotel S.A.S.', 'Ferrin Figueroa Roberto Xavier', NULL, 'ing.diana.briones@gmail.com', '0978687322', 'AV 11, CALLE 19, AV 10', '00000000-0000-4000-a000-000000000001'),
(90, '1391936408001', 'Soga Corp S.A.S.', NULL, NULL, NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(91, '1391936934001', 'Oasismanaba S.A.S.', NULL, NULL, NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(92, '1391937207001', 'Marazulmanta S.A.S.', 'Rodriguez Herrera Maria De Los Angeles', NULL, 'ma.angelesaray@gmail.com', '0986994342', 'AV. 22, FLAVIO REYES, TRAS DEL MALL DEL PACIFICO', '00000000-0000-4000-a000-000000000001'),
(93, '1391938892001', 'Servicios Hoteleros Select', NULL, NULL, NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(94, '1704444544001', 'Ulloa Garcia Jaime Cristobal', 'Ulloa Garcia Jaime Cristobal', '1704444544', 'admin@hotelrishuo.com', '0981187445', 'MALECON, AV COLON, sn', '00000000-0000-4000-a000-000000000001'),
(95, '1704768330001', 'Cahuasqui Tapia Mario Giovanny', 'Cahuasqui Tapia Mario Giovanny', '1704768330', 'mgeovanny1960@hotmail.com', '0979447833', 'Av.3, calle primera y segunda, villa 9', '00000000-0000-4000-a000-000000000001'),
(96, '1706464748001', 'Mosquera Mackenzie Fernando Eduardo', 'Mosquera Mackenzie Fernando Eduardo', '1706464748', 'mosqueraf@hotmail.com', '052450332', 'Avenida 24, calle 17, esquina', '00000000-0000-4000-a000-000000000001'),
(97, '1706520267001', 'Montenegro Ayora Claudia Gissel', 'Montenegro Ayora Claudia Gissel', '1706520267', 'antares.spa.lodge@gmail.com', '0991429275', 'CALLE 29, AV. FLAVIO REYES, 109', '00000000-0000-4000-a000-000000000001'),
(98, '1708156672001', 'Cadena Morán Pamela René', 'Cadena Morán Pamela René', '1708156672', NULL, NULL, 'AV.24 Y CALLE 17', '00000000-0000-4000-a000-000000000001'),
(99, '1708283302001', 'Tinitana Ludeña Meri Janet', 'Tinitana Ludeña Meri Janet', '1708283302', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(100, '1711443182001', 'Paredes Mieles Jose Miguel', 'Paredes Mieles Jose Miguel', '1711443182', 'jose_livertysol@hotmail.com', '0995185426', 'CIUDADELA EL PALMAR, ENTRADA PRINCIPAL, 15-16', '00000000-0000-4000-a000-000000000001'),
(101, '1711555399001', 'Zambrano Alcivar Cielo Dineis', 'Zambrano Alcivar Cielo Dineis', '1711555399', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(102, '1715202634001', 'Sandoval Tinitana Stefany Scarleth', 'Sandoval Tinitana Stefany Scarleth', '1715202634', 'arauzh3@gmail.com', '052699633', 'calle 8, av 9, sn', '00000000-0000-4000-a000-000000000001'),
(103, '1723341366001', 'Jimenez Gomez Esther Elizabeth', 'Jimenez Gomez Esther Elizabeth', '1723341366', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(104, '1724866957001', 'Gavilanes Tamayo Joel Israel', 'Gavilanes Tamayo Joel Israel', '1724866957', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(105, '1727132308001', 'Lopez Lopez Miriam Juanita', 'Lopez Lopez Miriam Juanita', '1727132308', NULL, NULL, 'Calle principal, Calle San Gregorio, ninguna', '00000000-0000-4000-a000-000000000001'),
(106, '1727926618001', 'Diaz Barrios Marco Antonio', 'Diaz Barrios Marco Antonio', '1727926618', 'marcoadb84@gmail.com', '0994129286', 'malecon, diagonal a las letras, LOTE 52-59', '00000000-0000-4000-a000-000000000001'),
(107, '1792177022001', 'Orangefuture S.A.', 'Jaramillo Villacres Jose Javier', NULL, 'infracesarmoreno@hotmail.com', '0987966674', 'M1, AV. 24, S/N', '00000000-0000-4000-a000-000000000001'),
(108, '1792433622001', 'Fabrica Ecuatoriana Ecuavau S.a', 'Fiallo Reyes Dario Esteban', NULL, NULL, NULL, 'Via Barbasquillo km 1.1/2, Barbasquillo, S/N', '00000000-0000-4000-a000-000000000001'),
(109, '1805747449001', 'Andagana Andagana Joel Alexander', 'Andagana Andagana Joel Alexander', '1805747449', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(110, '1900715473001', 'Morocho Remachi Melania Esperanza', 'Morocho Remachi Melania Esperanza', '1900715473', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001'),
(111, '2300692122001', 'Lozano Quijije Emily Liz', 'Lozano Quijije Emily Liz', '2300692122', NULL, NULL, NULL, '00000000-0000-4000-a000-000000000001')
ON CONFLICT (ruc) DO NOTHING;
SELECT setval(pg_get_serial_sequence('empresa_propietaria', 'id_empresa'), (SELECT COALESCE(MAX(id_empresa), 1) FROM empresa_propietaria), true);

-- 3. CATASTRO OFICIAL DE 116 ESTABLECIMIENTOS DE MANTA
INSERT INTO hotel (id_hotel, id_empresa, nombre_comercial, registro_mintur, licencia_luaf, id_tipo_alojamiento, id_categoria, id_parroquia, sector, direccion_completa, referencia_ubicacion, latitud, longitud, distancia_aeropuerto_mec_km, distancia_terminal_terrestre_km, distancia_playa_murcielago_km, distancia_mall_pacifico_km, aplica_servicio_10, tarifa_iva_defecto, aplica_tasa_pernoctacion_gad, modelo_cobro_plataforma, codigo_convenio, fecha_inicio_convenio, fecha_fin_convenio, porcentaje_comision_convenio, porcentaje_comision_post_convenio, cantidad_habitaciones_registradas, tarifa_mensual_por_habitacion_usd, modelo_cobro_huesped, descripcion, amenidades, foto_portada_url, telefono_contacto, email_contacto, sitio_web, estado_hotel, creado_por_usuario_id, actualizado_por_usuario_id) VALUES
(1, 1, 'Hotel Voyager Manta', '0103405833001.001.2002132', NULL, 'HOTEL', '3_ESTRELLAS', 1, 'Barbasquillo', 'Calle 24-A, M2, S/N', 'A una cuadra del Mall del Pacifico, diagonal al karaoke Candela', -0.9495, -80.7265, 5.2, 5.1, 0.9, 0.3, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800&h=500&fit=crop&auto=format', '0968817854', 'robdecian@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(2, 2, 'Hostal el Naufrago', '0200508570001.001.2011200', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'El Murciélago', 'AV CARACOL Y AV. 42, AV.43, S/N', 'DIAGONAL A LA CLINICA MANADIALISIS', -0.95082, -80.734554, 6.1, 5.9, 0.8, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1582719508461-905c673771fd?w=800&h=500&fit=crop&auto=format', '0995000437', 'lgavilanes1960@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(3, 2, 'Hostal el Naufrago 2', '0200508570001.002.2011539', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Centro Comercial', 'AV. 113, CALLE 117, S/N', 'DIAGONAL A INDUSTRIAS ALES', -0.956978, -80.751305, 8, 7.6, 2.5, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1571896349842-33c89424de2d?w=800&h=500&fit=crop&auto=format', '0995000437', 'lgavilanes1960@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(4, 3, 'Mare S&M Hostal', '0603073776001.001.2000581', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Malecón Escénico', 'Los Gavilanes, Calle Principal, Vía a Colegio Talentos, S/N', 'Calle principal de los Gavilanes (Jesús de Nazareth), A 300 metros de la iglesia Sagrado Corazón', -0.953269, -80.732878, 5.9, 5.7, 1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1542314831-068cd1dbfeeb?w=800&h=500&fit=crop&auto=format', '0962596059', 'alansaphi@gmail.com', 'https://maresmhotel.000webhostapp.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(5, 4, 'Hostal la Gran Familia', '0700777592001.008.2015132', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', NULL, NULL, -0.9548, -80.690624, 1.3, 1.4, 4.9, 4.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(6, 5, 'Black & White', '0802757294001.007.5000119', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', 'calle principal, calle secundarias, 6', 'FRENTE AL TERMINAL TERRESTRE', -0.957943, -80.688498, 1.3, 1, 5.2, 4.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?w=800&h=500&fit=crop&auto=format', '052381056', 'jhonny.zambrano@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(7, 5, 'Hostal Zambayas', '0802757294001.008.2014586', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', NULL, NULL, -0.955062, -80.686417, 0.9, 1.1, 5.3, 4.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1578683010236-d716f9a3f461?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(8, 6, 'Hostal los Esteros', '0803059245001.002.2011540', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', 'AV. 104, CALLE 121 Y 122, S/N', 'DIAGONAL A LA FARMACIA SANTA MARTHA', -0.956767, -80.684182, 0.9, 0.9, 5.6, 5.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1563911302283-d2bc129e7570?w=800&h=500&fit=crop&auto=format', '0987751701', 'losesteroshostal@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(9, 7, 'Hostal Premier Inn', '0904994795001.001.2011196', NULL, 'HOSTAL', '1_ESTRELLA', 2, 'Tarqui', '107, AV. 105, 108', 'ATRAS DE LA IGLESIA NUESTRA SEÑORA DEL ROSARIO', -0.954212, -80.713158, 3.7, 3.5, 2.5, 1.9, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1540541338287-41700207dee6?w=800&h=500&fit=crop&auto=format', '0959112984', 'carmenyyuber@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(10, 8, 'Pikeiro Blue', '0913279089001.001.2003235', NULL, 'HOTEL', '2_ESTRELLAS', 3, 'Los Esteros', 'AV. OLIVA MIRANDA, TERCERA TRANSVERSAL, SOLAR 13, 14 Y 15', 'ATRAS DE LA GASOLINERA MOVIL.', -0.955244, -80.682109, 0.6, 1, 5.8, 5.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1561501900-3701fa6a0864?w=800&h=500&fit=crop&auto=format', '052381932', 'keniazambranom@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(11, 9, 'Hostal San Lorenzo', '0921306098001.002.2011092', NULL, 'HOSTAL', '1_ESTRELLA', 7, 'San Lorenzo (Pacoche)', 'AV. MALECON, Malecón, S/N', 'ATRAS DEL CEMENTERIO', -1.0628, -80.9035, 27.8, 26.8, 23.1, 23.2, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - San Lorenzo (Faro y Reserva), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1571003123894-1f0594d2b5d9?w=800&h=500&fit=crop&auto=format', '0991995331', 'pedro_montalvan18@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(12, 10, 'Hostería el Bosque', '0927852277001.001.7002579', NULL, 'HOSTERIA', '3_ESTRELLAS', 1, 'Malecón Escénico', 'VIA SAN LORENZO SECTOR BOSQUE DE PACOCHE', NULL, -0.952093, -80.733595, 6, 5.8, 0.9, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostería - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1584132967334-10e028bd69f7?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(13, 11, 'Hotel Marina Breeze', '0950683375001.002.2015111', NULL, 'HOTEL', '3_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.955284, -80.710934, 3.5, 3.3, 2.8, 2.1, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1596436889106-be35e843f974?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(14, 12, 'The Lookout Hostel', '0959920927001.001.2003064', NULL, 'HOSTAL', '3_ESTRELLAS', 7, 'San Lorenzo (Pacoche)', 'calle bella vista, calle malecon, 0000', 'ingresar al malecon de san lorenzo por la primera entrada a la izquierda, despues girar hacia la derecha y se encontra el hotel a mano derecha', -1.0636, -80.9042, 27.9, 26.9, 23.2, 23.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - San Lorenzo (Faro y Reserva), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1512918728675-ed5a9ecdebfd?w=800&h=500&fit=crop&auto=format', '0981929871', 'vpicoe@hotmail.com', 'www.lookoutbeachhotel.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(15, 13, 'Hostal la Gaviota Dorada de Manta', '0961914934001.002.2001842', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Centro Comercial', '12, 23, s/n', 'Calle 12 avenida 23 sector la dolorosa Manta.', -0.959425, -80.751046, 8, 7.6, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1576013551627-0cc20b96c2a7?w=800&h=500&fit=crop&auto=format', '0999704674', 'luzjazmin21@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(16, 14, 'Hostal Malania', '0963198379001.001.2001820', NULL, 'HOSTAL', '3_ESTRELLAS', 3, 'Los Esteros', 'VIA MANTA MONTECRISTI, DIAGONAL AL HOSPITAL IESS MANT, S/N', 'ATRAS DEL CENTRO DE CAPACITACION CECAP', -0.957845, -80.679703, 0.9, 0.8, 6.1, 5.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1568495248636-6432b97bd949?w=800&h=500&fit=crop&auto=format', '0983181664', 'massielmarquez19@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(17, 15, 'Hostal Canarias', '0963925045001.001.2001911', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Barbasquillo', 'CALLE 30, AV FLAVIO REYES, AV FLAVIO REYES', 'PASANDO EL EDIFICIO PLATINIUM ENFRENTE DEL EDIFICIO PUNTA ARENA', -0.959239, -80.751273, 8, 7.6, 2.6, 2.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1573843981267-be1999ff37cd?w=800&h=500&fit=crop&auto=format', '0984256348', 'hostalcanarias@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(18, 16, 'Hostal Intiquilla', '0964994115001.001.2002928', NULL, 'HOSTAL', '3_ESTRELLAS', 6, 'Santa Marianita (Playa Kite)', 'LOTIZACIÓN LOS ESTEROS, LA TRAVESIA, LOTES 54', 'LA TRAVESIA SANTA MARIANITA', -0.9955, -80.8375, 18.2, 17.5, 13, 13.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1549294413-26f195200c16?w=800&h=500&fit=crop&auto=format', '0989617726', 'intiquillahotelreservas@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(19, 17, 'Mantahost Hotel', '0991429360001.002.2000384', NULL, 'HOTEL', '5_ESTRELLAS', 1, 'Centro Comercial', 'VIA BARBASQUILLO, SN, S/N', 'A LADO DEL EDIFICIO PEÑON DEL MAR', -0.9444, -80.749, 7.7, 7.7, 1.8, 2.3, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 5 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h","Gimnasio & Spa","Acceso directo a playa","Salones de eventos","Concierge"]'::jsonb, 'https://images.unsplash.com/photo-1590490360182-c33d57733427?w=800&h=500&fit=crop&auto=format', '0967600540', 'contraloria@mantahosthotel.com', 'www.mantahosthotel.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(20, 18, 'Hotel Porto Velho', '0992669780001.002.7002570', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Malecón Escénico', 'U11, Vía barbasquillo, Lote 10 11 y 12', 'Atrás hotel hamilton', -0.95338, -80.732664, 5.9, 5.7, 1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1522708323590-d24dbb6b0267?w=800&h=500&fit=crop&auto=format', '0999366644', 'hotelportovelhoecuador@gmail.com', 'www.hotelmantaecuador.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(21, 19, 'Hotel Sail Plaza Manta', '0992855592001.002.2001345', NULL, 'HOTEL', '5_ESTRELLAS', 1, 'Barbasquillo', 'VIA A BARBASQUILLO KM 1,7, VIA A BARBASQUILLO, 000', 'KM 1,7 DE LA VIA A BARBASQUILLO, A UNA CUADRA DEL CENTRO COMERCIAL LA QUADRA', -0.957685, -80.751624, 8, 7.7, 2.6, 2.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 5 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h","Gimnasio & Spa","Acceso directo a playa","Salones de eventos","Concierge"]'::jsonb, 'https://images.unsplash.com/photo-1445019980597-93fa8acb246c?w=800&h=500&fit=crop&auto=format', '0999542857', 'dguijarro@wyndhamsailplazamanta.com', 'www.wyndhamsailplazamanta.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(22, 20, 'Goldenmar', '1002180394001.001.2011087', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'El Murciélago', 'AV. M - 1, CALLE 24, S/N', 'FRENTE AL EDIFICIO SANTORINI', -0.952099, -80.731667, 5.7, 5.6, 0.9, 0.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1596394516093-501ba68a0ba6?w=800&h=500&fit=crop&auto=format', '052620113', 'goldenmario1234@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(23, 21, 'Pacifico', '1300071402001.001.7002568', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Centro Comercial', 'AV. 106 101 Y CALLE 101 Y 102', NULL, -0.951032, -80.72418, 4.9, 4.8, 1.3, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=800&h=500&fit=crop&auto=format', NULL, 'hopainn@gmail.com', 'www.hotelpacifico.es', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(24, 22, 'Maria Jose', '1300165410001.001.7008805', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Malecón Escénico', 'FLAVIO REYES Y CALLE 29 #110 *B/ UMIÑA', NULL, -0.952723, -80.73411, 6, 5.8, 1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1591088398332-8a7791972843?w=800&h=500&fit=crop&auto=format', NULL, NULL, 'www.hostalmariajose.com.ec', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(25, 23, 'Jacintita', '1300414156001.002.2000964', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Barbasquillo', 'CALLE 8, AV 7, S/N', 'alado del portal de Fanny alado del edificio de las oficinas del IESS', -0.956939, -80.749478, 7.8, 7.4, 2.3, 2.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=800&h=500&fit=crop&auto=format', '0988850850', 'almacenolayitadocelectro2016@yahoo.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(26, 24, 'Leo Hotel', '1300630330001.004.7008806', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'El Murciélago', 'AVDA 24 DE MAYO Y AVDA 9 ESQ', NULL, -0.953902, -80.732276, 5.8, 5.6, 1.1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1507652313519-d4e9174996dd?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(27, 25, 'Hotel Torres del Norte', '1301845341001.001.2001834', NULL, 'HOTEL', '2_ESTRELLAS', 2, 'Tarqui', 'calle 306, av 113, av113', 'Tarqui- Manta calle 306 y Ave.113 torres del Norte Apart Hotel', -0.954, -80.709077, 3.3, 3.1, 2.9, 2.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1517840901100-8179e982acb7?w=800&h=500&fit=crop&auto=format', '0983970718', 'torresdelnortehotel@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(28, 26, 'Hostal la Tortuga', '1302014756001.002.2011118', NULL, 'HOSTAL', '1_ESTRELLA', 7, 'San Lorenzo (Pacoche)', 'LA CASCADA, AV. SAN LORENZO, S/N', 'DIAGONAL AL ESTADIO SAN LORENZO', -1.0642, -80.9038, 27.9, 26.9, 23.2, 23.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - San Lorenzo (Faro y Reserva), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1499793983690-e29da59ef1c2?w=800&h=500&fit=crop&auto=format', '0988841580', 'jessicarobles1427@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(29, 27, 'Hostal Perlamar', '1302486046001.002.5000199', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Barbasquillo', 'AV. 23, CALLE 20, S/N', 'A LADO DEL DEPOSITO DE MADERA SANTA MARIANITA', -0.959417, -80.75154, 8, 7.6, 2.7, 2.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=800&h=500&fit=crop&auto=format', '0985323753', 'guillo_086@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(30, 28, 'Hostal los Cactus', '1302606627001.001.2001391', NULL, 'HOSTAL', '2_ESTRELLAS', 3, 'Los Esteros', 'Vía Manta Jaramijo, Divino Niño, LOTE 56', 'A LADO DE LA PARRILLADA EL GUSO FRENTE URB. LOS ALMENDROS', -0.954971, -80.693396, 1.6, 1.6, 4.6, 4, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1510414842594-a61752afb894?w=800&h=500&fit=crop&auto=format', '0980938147', 'hostalloscactus56@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(31, 29, 'Maryormar', '1303415739001.001.7001535', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', 'VILLAMARINA MZ V4 LOTE 05', NULL, -0.950759, -80.72259, 4.7, 4.7, 1.4, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1470770841072-f978cf4d019e?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(32, 30, 'Hotel Hamilton', '1303479826001.001.7007718', NULL, 'HOTEL', '4_ESTRELLAS', 1, 'Malecón Escénico', 'CDLA. UNIVERSITARIA', NULL, -0.950748, -80.7346, 6.1, 5.9, 0.8, 0.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 4 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h"]'::jsonb, 'https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(33, 31, 'Mar y Tierra', '1303501033001.001.7007229', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Barbasquillo', 'AV. FLAVIO REYES Y CALLE 29', NULL, -0.958049, -80.750878, 7.9, 7.6, 2.5, 2.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1586611292717-f828b167408c?w=800&h=500&fit=crop&auto=format', NULL, 'hostalmarytierra@gmail.com', 'www.hostalmarytierra.amawell.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(34, 32, 'Maria Fernanda', '1303591422001.001.7008801', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'El Murciélago', 'CALLE 23 Y AV. CIRCUNVALACION Y FLAVIO REYES', NULL, -0.952507, -80.732934, 5.9, 5.7, 0.9, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1598928506311-c55ded91a20c?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(35, 33, 'Playa Murcielago', '1303652547001.001.7001530', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Centro Comercial', 'CALLE 27 AV. FLAVIO REYES', NULL, -0.951317, -80.723142, 4.8, 4.7, 1.4, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1563298723-dcfebaa392e3?w=800&h=500&fit=crop&auto=format', NULL, NULL, 'www.hotelplayam.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(36, 34, 'Hostal Plata de Mar', '1303756934001.002.2011056', NULL, 'HOSTAL', '3_ESTRELLAS', 3, 'Los Esteros', 'AV 103, CALLE 113 Y 114, 589', 'FRENTE AL MERCADO DE LOS ESTEROS', -0.9548, -80.690677, 1.3, 1.4, 4.9, 4.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1574643156929-51fa098b0394?w=800&h=500&fit=crop&auto=format', '0991176789', 'solepasmero@hotmail.com', 'www.hostalplatademar.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(37, 35, 'Hostal Mi Kasa', '1304035684001.001.7008803', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Barbasquillo', 'C.12 VIA SAN MATEO', NULL, -0.959624, -80.750139, 7.9, 7.5, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1560448204-e02f11c3d0e2?w=800&h=500&fit=crop&auto=format', NULL, NULL, 'WWW.HOSTALMIKASA.COM', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(38, 36, 'Del Mar', '1304309915001.002.7008808', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'El Murciélago', 'CALLE 104 AVE. 105 ESQ.', NULL, -0.95082, -80.733598, 6, 5.8, 0.8, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1502672260266-1c1ef2d93688?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(39, 37, 'Rosa Mar', '1304572165001.001.7001522', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', 'Av. 4 de noviembre, Calle 320, Calle 319', '<p>Diagonal a la consecionaria JAC frente a ala farmacia Cruz Azul</p>', -0.958122, -80.749505, 7.8, 7.4, 2.4, 2.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1513694203232-719a280e022f?w=800&h=500&fit=crop&auto=format', NULL, NULL, 'www.ecuadorhostalrosamar.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(40, 38, 'Avellan', '1304923038001.002.7007245', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Malecón Escénico', 'CALLE 3 Y AV. 3 VÍA SAN MATEO CIUDADELA MEDITERRANEO', NULL, -0.953857, -80.731912, 5.8, 5.6, 1.1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1493809842364-78817add7ffb?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(41, 39, 'Cabañas las Velas', '1304989526001.001.2010917', NULL, 'HOSTAL', '2_ESTRELLAS', 2, 'Tarqui', '102, AVENIDA 105, S/N', 'FRENTE AL PARQUE BOYS SCOUTS', -0.955749, -80.70738, 3.1, 2.9, 3.1, 2.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=800&h=500&fit=crop&auto=format', '0982264746', 'epibaque@yahoo.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(42, 40, 'Hotel Oceanik', '1305272187001.004.2015221', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'El Murciélago', NULL, NULL, -0.952267, -80.732143, 5.8, 5.6, 0.9, 0.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1486406146926-c627a92ad1ab?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(43, 41, 'Hostal Manakin', '1305966838001.002.2014932', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', NULL, NULL, -0.952877, -80.723181, 4.8, 4.7, 1.5, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1545324418-cc1a3fa10c00?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(44, 42, 'Hostal Malecon Blue', '1306112101001.001.2011108', NULL, 'HOSTAL', '1_ESTRELLA', 2, 'Tarqui', '108, AV. 101, S/N', 'A UNA CUADRA DE PICANTERIA EL MARINO Y PLAZA DEL MAR', -0.957686, -80.705166, 2.9, 2.6, 3.4, 2.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1515263487990-61b07816b324?w=800&h=500&fit=crop&auto=format', '0997681388', 'carmen.flores68@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(45, 43, 'Hostal Manakin', '1306112911001.001.2011465', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Barbasquillo', '20, AV. 12, S/N', 'ATRAS DEL CC MALL DEL PACIFCO Y CERCA A LAS OFICINAS DE TVCABLE', -0.957678, -80.749373, 7.8, 7.4, 2.4, 2.5, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1494526585095-c41746248156?w=800&h=500&fit=crop&auto=format', '042620413', 'hostalmanakin@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(46, 44, 'Manta Airport Hotel', '1306375682001.001.2001272', NULL, 'HOTEL', '3_ESTRELLAS', 3, 'Los Esteros', 'AV MANTA ROCAFUERTE, PUERTO AEROPUERTO, LOTE 56', 'FRENTE AL REDONDEL DEL AEROPUERTO DIAGONAL A GASOLINERA PRIMAX', -0.956833, -80.688437, 1.2, 1, 5.2, 4.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1501183638710-841dd1904471?w=800&h=500&fit=crop&auto=format', '052384045', 'mantaairporthotel@gmail.com', 'https://mantaairporthotel.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(47, 45, 'Dorita', '1306882463001.001.7009733', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', 'CALLE 2 10 AVENIDA 5', 'CONSULTORIO MEDICO DR. LEONARDO ZAMBRANO', -0.955993, -80.686733, 1, 1, 5.3, 4.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1522708323590-d24dbb6b0267?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(48, 46, 'Hostal Sisu', '1306887868001.001.5000053', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Malecón Escénico', 'PRINCIPAL, AV. UNIVERSITARIA, S/N', 'A los lados Plaza Kai', -0.950268, -80.733126, 5.9, 5.8, 0.7, 0.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1505691938895-1758d7feb511?w=800&h=500&fit=crop&auto=format', '0985336661', 'rosacuaces72@hotmail.com', 'www.sisu-hostal.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(49, 47, 'Hostal Paris', '1307112332001.002.2011047', NULL, 'HOSTAL', '2_ESTRELLAS', 3, 'Los Esteros', 'AV. OLIVA MIRANDA, ONOFRE DE GENNA, S/N', 'FRENTE AL HOTEL PIKEIRO BLUE', -0.957404, -80.68391, 0.9, 0.8, 5.7, 5.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1533750516457-a7f992034fec?w=800&h=500&fit=crop&auto=format', '052382698', 'keniazambranom@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(50, 48, 'Playa Imperial Hostal', '1307382224001.001.2014028', NULL, 'HOSTAL', '1_ESTRELLA', 2, 'Tarqui', '108, AV. 103, S/N', 'A UNA CUADRA DE LA LUBRICADORA POPULAR', -0.957524, -80.7145, 3.9, 3.6, 2.5, 1.9, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?w=800&h=500&fit=crop&auto=format', '0995069031', 'vanessabarberancedeno@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(51, 49, 'Hostal la Caida del Sol', '1307426682001.002.2002913', NULL, 'HOSTAL', '1_ESTRELLA', 6, 'Santa Marianita (Playa Kite)', 'CALLE PRINCIPAL, SD, SD', 'SITIO LA TRAVESIA', -0.9975, -80.8378, 18.3, 17.6, 13.1, 13.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1520277739336-7bf67edfa768?w=800&h=500&fit=crop&auto=format', '0988085028', 'hostalcaidadelsol81@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(52, 50, 'Hostal Baumer', '1307763712001.006.2001957', NULL, 'HOSTAL', '2_ESTRELLAS', 3, 'Los Esteros', 'Vía Manta Rocafuerte km 41/2 calle principal2, Loma d Agencia de transito, SN', 'A UNA CUADRA DEL UPC', -0.956399, -80.681764, 0.7, 0.9, 5.9, 5.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=800&h=500&fit=crop&auto=format', '0993854100', 'walter_garciamero@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(53, 51, 'Casa Umiña', '1307983179001.001.7009762', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Barbasquillo', 'Avenida Flavio Reyes, Calle 32, S/N', 'A UNA CUADRA DE LA ESCUELA DE PESCA', -0.959494, -80.752, 8.1, 7.7, 2.7, 2.8, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1564013799919-ab600027ffc6?w=800&h=500&fit=crop&auto=format', '052620000', 'zambrano.magdalena@gmail.com', 'https://xn--hostalcasaumia-2nb.com/', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(54, 52, 'Hotel Mayita', '1308127222001.001.5000174', NULL, 'HOTEL', '2_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.954, -80.713125, 3.7, 3.5, 2.5, 1.9, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(55, 53, 'Hostal Brisas del Pacifico m.s.', '1308360138001.004.2014192', NULL, 'HOSTAL', '2_ESTRELLAS', 2, 'Tarqui', '103 Y 104, AV. 105, S/N', 'A LADO DEL HOTEL BOULEVARD', -0.95457, -80.711097, 3.5, 3.3, 2.7, 2.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=800&h=500&fit=crop&auto=format', '0994679801', 'reservasbrisasdelpacifico@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(56, 54, 'Jordan', '1308444916001.002.7008907', NULL, 'HOSTAL', '2_ESTRELLAS', 2, 'Tarqui', '307 Y AV. 112, CIUDADELA ROCAFUERTE, SN', 'ATRAS DE LA MOLINERA', -0.954828, -80.712614, 3.7, 3.5, 2.6, 2, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(57, 54, 'Hostal Jordan II', '1308444916001.004.2000298', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Barbasquillo', 'CAlle 115 av 108, AV.108, SN', 'A UNA CUADRA DE LA UNIDAD EDUCATIVA LEONIE AVIAT', -0.957646, -80.751697, 8, 7.7, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?w=800&h=500&fit=crop&auto=format', '0939573281', NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(58, 55, 'Veranera Hostal', '1308660941001.002.2001733', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'El Murciélago', '31, AV. FLAVIO REYES, S/N', 'A LADO DEL RESTAURANTE HORSE', -0.950175, -80.731716, 5.7, 5.6, 0.7, 0.4, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600566753376-12c8ab7fb75b?w=800&h=500&fit=crop&auto=format', '0992740863', 'angievallejo@hotmail.com', 'www.veranerahostalmanta.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(59, 56, 'Hostal los Mantas I', '1308853553001.001.2011139', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', 'AV. 8, CALLE 13, S/N', 'DIAGONAL A LA IGLESIADE LA MERCED', -0.952922, -80.723742, 4.9, 4.7, 1.4, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600585154526-990dced4db0d?w=800&h=500&fit=crop&auto=format', '0984929590', 'costaverdehostal@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(60, 56, 'Hostal Costa Verde', '1308853553001.004.2001336', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Malecón Escénico', 'AV. 30, CALLE 24, 406', 'ATRAS DE ALMACENES BOYACA', -0.953467, -80.731313, 5.7, 5.5, 1.1, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600573472550-8090b5e0745e?w=800&h=500&fit=crop&auto=format', '052450535', 'costaverdehostal@gmail.com', 'www.costaverdehostal.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(61, 57, 'Hostal Blue Pacific', '1309064481001.001.7007242', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Barbasquillo', 'AV. FLAVIO REYES Y CALLE 20', NULL, -0.959592, -80.750521, 7.9, 7.5, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1499793983690-e29da59ef1c2?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(62, 58, 'Hotel Araguaney', '1309661054001.002.2001028', NULL, 'HOTEL', '2_ESTRELLAS', 2, 'Tarqui', 'av 107, calle 103, S/N', '* Cerca del antiguo Banco de Pacifico del centro comercial Tarqui&nbsp', -0.954714, -80.708704, 3.2, 3.1, 3, 2.4, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1470770841072-f978cf4d019e?w=800&h=500&fit=crop&auto=format', '0987202573', 'jrmarauz@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(63, 59, 'Hotel Boulevard 1', '1309661112001.004.2015173', NULL, 'HOTEL', '2_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.955602, -80.706651, 3, 2.8, 3.2, 2.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(64, 60, 'Tepools', '1309702288001.005.2015209', NULL, 'HOTEL', '3_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.955896, -80.704611, 2.8, 2.6, 3.4, 2.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1510414842594-a61752afb894?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(65, 61, 'Minotauro', '1309902771001.999.7008811', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Barbasquillo', 'VIA CIRCUNVALACION TRAMO 1', NULL, -0.958371, -80.751102, 8, 7.6, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1506744038136-46273834b3fb?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(66, 62, 'Hostal Piazolla', '1310227275001.004.2013350', NULL, 'HOSTAL', '2_ESTRELLAS', 3, 'Los Esteros', 'CIENTO DIEZ, AV. MARIA AUXILIADORA, S/N', 'DIAGONAL A LA CLINICA SAN GREGORIO', -0.956287, -80.67957, 0.7, 1, 6.1, 5.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1590490360182-c33d57733427?w=800&h=500&fit=crop&auto=format', '0990927132', 'viviana.1982@hotmail.com', 'wwwhostalpiazolla.netlify.app', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(67, 63, 'Hotel Old Navy', '1310314057001.003.2015481', NULL, 'HOTEL', '2_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.954, -80.7145, 3.9, 3.7, 2.3, 1.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1501785888041-af3ef285b470?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(68, 64, 'San Roque Hostal', '1310355944001.003.2002352', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', 'VIA MANTA ROCAFUERTE, calle 407, LOTE 8 MZ A', 'A 200 METROS DE LA SUBESTACION ELECTRICA DIAGONAL a SEGURILLANTA', -0.957047, -80.693303, 1.7, 1.4, 4.6, 4.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1?w=800&h=500&fit=crop&auto=format', '0982588184', 'sanroquehostal@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(69, 65, 'Hotel Yormari', '1310412935001.001.7001586', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Barbasquillo', '19, AV. 14, S/N', 'ATRAS DE HOTEL CABAÑAS BALANDRAS', -0.957041, -80.751399, 8, 7.6, 2.5, 2.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1469854523086-cc02fe5d8800?w=800&h=500&fit=crop&auto=format', '052624375', 'asi.contabilidad@yormarihotel.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(70, 66, 'Hostal Internacional del Pacifico', '1311435018001.001.2013339', NULL, 'HOSTAL', '1_ESTRELLA', 2, 'Tarqui', 'AVENIDA 106, CALLE 101, 1', 'Frente a Parque Pescador', -0.955365, -80.713035, 3.7, 3.5, 2.6, 1.9, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1488646953014-85cb44e25828?w=800&h=500&fit=crop&auto=format', '0999520844', 'hopainn623@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(71, 67, 'Hostal Porto Alegre', '1311772139001.001.7001567', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', 'Avenida 35, Calle 27, S/N', 'Frente Restaurante Finisterre', -0.952514, -80.722872, 4.8, 4.6, 1.5, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1534447677768-be436bb09401?w=800&h=500&fit=crop&auto=format', '0988685949', 'hostal_porto_alegre@hotmail.com', 'www.hostalportoalegre.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(72, 68, 'Habitaciones Sky', '1311847907001.001.2015426', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Malecón Escénico', NULL, NULL, -0.95284, -80.733315, 5.9, 5.7, 1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1437719417032-8595fd9e9dc6?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(73, 69, 'Luz de Aurora Hotel', '1313413013001.001.5000017', NULL, 'HOTEL', '2_ESTRELLAS', 4, 'Eloy Alfaro', 'AV. 113, CALLE U 3, VILLA 23', 'Cada LA AURORA, A LADO DEL ALMACEN ZURITA', -0.968, -80.686, 2.1, 0.5, 5.9, 5.2, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Eloy Alfaro, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1473496169904-658ba7c44d8a?w=800&h=500&fit=crop&auto=format', '0962794352', 'luzdeaurorahotel@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(74, 70, 'Hostalcabaña Punta la Barca', '1313591370001.001.2013080', NULL, 'HOSTAL', '1_ESTRELLA', 6, 'Santa Marianita (Playa Kite)', 'SANTA MARIANITA, VÍA A LIGUIQUI, S/N', 'A TRECIENTOS METROS DE LAS ANTENAS DE CLARO Y MOVISTAR.', -0.9995, -80.8372, 18.3, 17.6, 13.1, 13.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1508873696983-2df5293cb92b?w=800&h=500&fit=crop&auto=format', '0959839180', 'andyvera492@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(75, 71, 'Hostal la Pinta', '1314685171001.003.2014330', NULL, 'HOSTAL', '2_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.954, -80.710945, 3.5, 3.3, 2.7, 2.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1515238152791-8216bfdf89a7?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(76, 72, 'Hostal Amelia de la Rosa', '1315075885001.002.2011013', NULL, 'HOSTAL', '3_ESTRELLAS', 3, 'Los Esteros', 'CALLE 39, 136, LOTES 1 2', 'URB LAS ORQUIDEAS MZ-A LOTES 1,2 Y 3 LOS ESTEROS', -0.956721, -80.690942, 1.4, 1.2, 4.9, 4.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1471922694855-fa59acdb3605?w=800&h=500&fit=crop&auto=format', '0980872928', 'maciasadolfo2023@gmail.com', 'www.hostalameliadelarosa.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(77, 73, 'Hostal las Orquideas', '1315728533001.002.2015148', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', NULL, NULL, -0.955591, -80.688366, 1.1, 1.2, 5.1, 4.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1506929562872-bb421503ef21?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(78, 74, 'Hostal los Tres Reyes', '1315728905001.002.2015471', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', NULL, NULL, -0.956214, -80.68624, 1, 1, 5.4, 4.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1448375240586-882707db888b?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(79, 75, 'Hostal Porlamar', '1350113237001.001.2014084', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Centro Comercial', '28, AV. 35, S/N', 'DIAGONAL AL HOSTAL PORTO ALEGRE', -0.951476, -80.723283, 4.8, 4.7, 1.4, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?w=800&h=500&fit=crop&auto=format', '0998146634', 'luzjazmin21@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(80, 76, 'Hostal Oromar', '1351080062001.003.2015682', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Malecón Escénico', NULL, NULL, -0.952219, -80.731299, 5.7, 5.5, 0.9, 0.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(81, 77, 'Hotel Oro Verde', '1390142389001.001.2000206', NULL, 'HOTEL', '5_ESTRELLAS', 1, 'El Murciélago', 'Av. Malecon, Calle 23, S/N', 'Frente al Mall del Pacifico', -0.9452, -80.7328, 5.9, 5.9, 0.1, 0.6, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 5 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h","Gimnasio & Spa","Acceso directo a playa","Salones de eventos","Concierge"]'::jsonb, 'https://images.unsplash.com/photo-1544984243-ec57ea16fe25?w=800&h=500&fit=crop&auto=format', '0967098031', 'plopez@hotelesoroverde.com', 'www.oroverdehotels.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(82, 78, 'Hotel Perla Spondylus', '1391739680001.002.7008798', NULL, 'HOTEL', '4_ESTRELLAS', 1, 'El Murciélago', 'avenida 3, calle 15, sn', '<p>Frente al colegio Stella Maris</p>', -0.952297, -80.73229, 5.8, 5.6, 0.9, 0.6, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 4 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h"]'::jsonb, 'https://images.unsplash.com/photo-1580587771525-78b9dba3b914?w=800&h=500&fit=crop&auto=format', '052613074', 'gerencia@hotelperlaspondylus.com', 'www.hotelperlaspondylus.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(83, 79, 'Balandra Hotel', '1391764944001.001.2000220', NULL, 'HOTEL', '4_ESTRELLAS', 1, 'Centro Comercial', 'AV. 7, CALLE 20, S/N', 'A UNA CUADRA DEL MALECON ESCENICO DE MANTA', -0.952805, -80.72451, 5, 4.8, 1.4, 0.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 4 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h"]'::jsonb, 'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800&h=500&fit=crop&auto=format', '052625550', 'contabilidad@balandrahotel.com', 'www.balandrahotel.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(84, 80, 'Hotel Villakite', '1391765983001.001.7009701', NULL, 'HOTEL', '3_ESTRELLAS', 6, 'Santa Marianita (Playa Kite)', 'Malecón Santa Marianita, Malecón, S/N', 'FRENTE AL MAR', -1.0015, -80.8369, 18.4, 17.6, 13.2, 13.4, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1570129477492-45c003edd2be?w=800&h=500&fit=crop&auto=format', NULL, NULL, 'www.ecuadorkitesurf.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(85, 81, 'Hotel Aquamarina', '1391837879001.001.7010862', NULL, 'HOTEL', '4_ESTRELLAS', 3, 'Los Esteros', 'Via al Aeropuerto - Sector El Palmar, Via Manta Rocafuerte, sn', 'FRENTE A LA GASOLINERA MASGAS', -0.957379, -80.684265, 0.9, 0.8, 5.6, 5.1, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 4 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h"]'::jsonb, 'https://images.unsplash.com/photo-1572120360610-d971b9d7767c?w=800&h=500&fit=crop&auto=format', '05-500-260', 'info@aquamarinamanta.com', 'www.aquamarinamanta.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(86, 82, 'Hotel Poseidon', '1391844697001.001.2014233', NULL, 'HOTEL', '5_ESTRELLAS', 1, 'El Murciélago', 'PRINCIPAL, A LADO DE HOTEL MANTAHOST, S/N', 'DIAGONAL AL HOTEL MANTA HOST', -0.953152, -80.731383, 5.7, 5.5, 1, 0.6, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 5 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h","Gimnasio & Spa","Acceso directo a playa","Salones de eventos","Concierge"]'::jsonb, 'https://images.unsplash.com/photo-1575517111478-7f6afd0973db?w=800&h=500&fit=crop&auto=format', '055002800', 'costos@hotelposeidon-manta.com', 'www.hotelposeidon-manta.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(87, 83, 'Navio Hotel', '1391883714001.001.2001996', NULL, 'HOTEL', '4_ESTRELLAS', 1, 'Centro Comercial', 'U10, B, S/N', 'FRENTE A LA URBANIZACION PORTAL DEL SOL', -0.959715, -80.750041, 7.9, 7.5, 2.6, 2.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 4 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h"]'::jsonb, 'https://images.unsplash.com/photo-1576941089067-2de3c901e126?w=800&h=500&fit=crop&auto=format', '056053146', 'contabilidad@naviohotel.com', 'www.naviohotel.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(88, 84, 'Manta Mar Hotel', '1391922914001.001.2001558', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Malecón Escénico', 'Av 24, Flavio Reyes, s/n', 'frente a almacenes Colineal', -0.953839, -80.733311, 5.9, 5.7, 1.1, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?w=800&h=500&fit=crop&auto=format', '0987624519', 'playamar.hotel@yahoo.com', 'www.mantamarhotel.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(89, 84, 'Playa Mar Hotel', '1391922914001.002.2011640', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Barbasquillo', 'CALLE 19, AVENIDA 12, SN', 'A DOS CUADRAS DE PLAYA MURCIELAGO', -0.95898, -80.750822, 7.9, 7.6, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1583608205776-bfd35f0d9f83?w=800&h=500&fit=crop&auto=format', '0999394798', 'playamar.hotel@yahoo.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(90, 85, 'Hostal Internacional', '1391931923001.001.5000114', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', 'CALLE UMIÑA, AVENIDA MARIA AUXILIADORA, s/n', 'REDONDEL AEROPUERTO', -0.957747, -80.682093, 0.9, 0.8, 5.9, 5.3, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=800&h=500&fit=crop&auto=format', '0986233099', 'interdelacruzsa21@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(91, 86, 'Stella Blu', '1391932704001.001.2013369', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Centro Comercial', 'AVENIDA UNIVERSITARIA 7, AVENIDA UNIVERSITARIA 4, SN', 'CIUDADELA UNIVERSITARIA SECTOR BARBASQUILLO', -0.950921, -80.723004, 4.8, 4.7, 1.4, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1588880331179-bc9b93a8cb5e?w=800&h=500&fit=crop&auto=format', '0992373460', 'ddisercon@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(92, 87, 'Puerto Manta Hostal', '1391935426001.001.2013379', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Malecón Escénico', 'AVENIDA 7, CALLE 18, S/N', 'DIAGONAL AL HOTEL CABAÑAS BALANDRA', -0.953263, -80.734456, 6.1, 5.9, 1, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1592595896551-12b371d546d5?w=800&h=500&fit=crop&auto=format', '0939518473', 'mantaportcruz@gmail.com', 'www.puertomantahostal.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(93, 88, 'Hotel Santa Fe', '1391935852001.001.2014137', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Barbasquillo', '16 Y 17, AVENIDA 23, 17', 'A LADO DE LA COMPANIIA FABICON', -0.957048, -80.750444, 7.9, 7.5, 2.4, 2.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=800&h=500&fit=crop&auto=format', '0984865545', 'reservashotelsantafemanta@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(94, 89, 'Manta Surf Hotel', '1391935987001.001.2013356', NULL, 'HOTEL', '3_ESTRELLAS', 1, 'El Murciélago', 'AV 11, CALLE 19, AV 10', 'POR EL CLUB DE NUTRICION CORDOVA ANDRES QUIJIJE', -0.95209, -80.732937, 5.9, 5.7, 0.9, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600585152220-90363fe7e115?w=800&h=500&fit=crop&auto=format', '0978687322', 'ing.diana.briones@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(95, 90, 'Soga Corp', '1391936408001.001.2014921', NULL, 'HOSTAL', '3_ESTRELLAS', 6, 'Santa Marianita (Playa Kite)', NULL, NULL, -1.003, -80.8376, 18.5, 17.7, 13.4, 13.5, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(96, 91, 'D''marv', '1391936934001.002.2014348', NULL, 'HOSTAL', '3_ESTRELLAS', 5, 'San Mateo', NULL, NULL, -0.9632, -80.8068, 14.2, 13.8, 8.5, 8.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - San Mateo (Puerto y Playas), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600607687644-c7171b42498b?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(97, 92, 'Hotel Mar Azul', '1391937207001.001.2014310', NULL, 'HOTEL', '3_ESTRELLAS', 1, 'Barbasquillo', 'AV. 22, FLAVIO REYES, TRAS DEL MALL DEL PACIFICO', 'INSTALACIONES DEL HOTEL MAR AZUL', -0.956954, -80.750478, 7.9, 7.5, 2.4, 2.6, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?w=800&h=500&fit=crop&auto=format', '0986994342', 'ma.angelesaray@gmail.com', 'www.marazulhotel.com.ec', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(98, 93, 'Hotel DSH', '1391938892001.001.2015252', NULL, 'HOTEL', '4_ESTRELLAS', 1, 'El Murciélago', NULL, NULL, -0.952543, -80.73362, 6, 5.8, 1, 0.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 4 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h"]'::jsonb, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(99, 94, 'Hotel Rishuo', '1704444544001.004.2001799', NULL, 'HOTEL', '3_ESTRELLAS', 6, 'Santa Marianita (Playa Kite)', 'MALECON, AV COLON, sn', 'ENTRANDO POR EL MALECON DE SANTA MARIANITA FRENTE AL MAR A MANO IZQUIERDA, A LADO DEL BARRIO EL PESCADOR - HOTEL RISHUO', -1.0045, -80.8371, 18.5, 17.7, 13.4, 13.5, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?w=800&h=500&fit=crop&auto=format', '0981187445', 'admin@hotelrishuo.com', 'www.hotelrishuo.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(100, 95, 'Hostal D''marios', '1704768330001.001.2003243', NULL, 'HOSTAL', '2_ESTRELLAS', 3, 'Los Esteros', 'Av.3, calle primera y segunda, villa 9', 'Ciudadela el Palmar diagonal a la iglesia del Palmar por la entrada de la farmacia Santa Martha', -0.957533, -80.679842, 0.8, 0.9, 6.1, 5.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600573472591-ee6b68d14c68?w=800&h=500&fit=crop&auto=format', '0979447833', 'mgeovanny1960@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(101, 96, 'Hoteles Manta Real', '1706464748001.002.2000830', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'Barbasquillo', 'Avenida 24, calle 17, esquina', 'desde el Aeropuerto Internacional Eloy Alfaro avanza por la via puerto- aeropuerto pasa por el terminal terrestre, el mercado de mariscos (Playita Mia), pasa frente a Tarqui hasta el puente a desnivel gira a la derecha por la via Malecón hasta calle 15 donde gira a la izquierda sube la 15 hasta avenida 24 y gira a la derecha 2 cuadras hasta llegar a la calle 17 esquina, alli queda el edificio del Hotel Manta Real. color crema con tomate.', -0.959554, -80.751298, 8, 7.6, 2.7, 2.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600585154363-67eb9e2e2099?w=800&h=500&fit=crop&auto=format', '052450332', 'mosqueraf@hotmail.com', 'www.hotelmantareal.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(102, 97, 'Hostal Antares', '1706520267001.002.2003094', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'El Murciélago', 'CALLE 29, AV. FLAVIO REYES, 109', 'ATRAS DEL EDIFICIO PLATINIUM', -0.950736, -80.734008, 6, 5.9, 0.8, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600607688969-a5bfcd646154?w=800&h=500&fit=crop&auto=format', '0991429275', 'antares.spa.lodge@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(103, 98, 'Hostal Oro y Mar', '1708156672001.999.7008816', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', 'AV.24 Y CALLE 17', NULL, -0.952079, -80.724036, 4.9, 4.8, 1.3, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(104, 99, 'Hostal Timon del Shaddai', '1708283302001.006.2014413', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Malecón Escénico', NULL, NULL, -0.950991, -80.733056, 5.9, 5.8, 0.8, 0.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600585154526-990dced4db0d?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(105, 100, 'Blanjop', '1711443182001.001.2011100', NULL, 'HOSTAL', '1_ESTRELLA', 3, 'Los Esteros', 'CIUDADELA EL PALMAR, ENTRADA PRINCIPAL, 15-16', 'A TREINTA METROS DE LA IGLESIA MARIA INMACULADA', -0.9548, -80.693018, 1.5, 1.6, 4.6, 4.1, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Los Esteros, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?w=800&h=500&fit=crop&auto=format', '0995185426', 'jose_livertysol@hotmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(106, 101, 'Hostal Stockholm Suites.', '1711555399001.002.2014608', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'El Murciélago', NULL, NULL, -0.952276, -80.732937, 5.9, 5.7, 0.9, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(107, 102, 'Hostal Jireh', '1715202634001.001.2001717', NULL, 'HOSTAL', '1_ESTRELLA', 1, 'Centro Comercial', 'calle 8, av 9, sn', 'DIAGONAL A LAS OFICINAS DEL IESS', -0.951395, -80.72322, 4.8, 4.7, 1.4, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - Centro Comercial, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?w=800&h=500&fit=crop&auto=format', '052699633', 'arauzh3@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(108, 103, 'Hostal Milan', '1723341366001.001.2015359', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Malecón Escénico', NULL, NULL, -0.950871, -80.733921, 6, 5.9, 0.8, 0.6, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(109, 104, 'San Marino', '1724866957001.003.2014572', NULL, 'HOSTAL', '2_ESTRELLAS', 1, 'Barbasquillo', NULL, NULL, -0.959176, -80.751311, 8, 7.6, 2.6, 2.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 2 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600566753376-12c8ab7fb75b?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(110, 105, 'Hostal San Mateo', '1727132308001.002.2003112', NULL, 'HOSTAL', '1_ESTRELLA', 5, 'San Mateo', 'Calle principal, Calle San Gregorio, ninguna', 'Ingresar por el UPC DE SAN MATEO, EN TODA UNA CURVA', -0.962, -80.8058, 14, 13.7, 8.3, 8.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 1 Estrella). Ubicado en Manta - San Mateo (Puerto y Playas), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Parqueadero gratuito","Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600573472550-8090b5e0745e?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(111, 106, 'Villaluna', '1727926618001.004.2011421', NULL, 'HOSTAL', '3_ESTRELLAS', 6, 'Santa Marianita (Playa Kite)', 'malecon, diagonal a las letras, LOTE 52-59', 'A LADO DEL EDIFICIO KITE BEACH', -1.006, -80.8367, 18.5, 17.7, 13.4, 13.6, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Santa Marianita (Playa Kite), ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600585152220-90363fe7e115?w=800&h=500&fit=crop&auto=format', '0994129286', 'marcoadb84@gmail.com', NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(112, 107, 'Hotel Vista Al Mar', '1792177022001.002.2013364', NULL, 'HOTEL', '3_ESTRELLAS', 1, 'Malecón Escénico', 'M1, AV. 24, S/N', 'FRENTE AL EDIFICIO EL DORADO 1', -0.952921, -80.733935, 6, 5.8, 1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600607687644-c7171b42498b?w=800&h=500&fit=crop&auto=format', '0987966674', 'infracesarmoreno@hotmail.com', 'www.hotelvistalmar.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(113, 108, 'Poseidon', '1792433622001.002.7009760', NULL, 'HOTEL', '5_ESTRELLAS', 1, 'Barbasquillo', 'Via Barbasquillo km 1.1/2, Barbasquillo, S/N', 'JUNTO A MANTAHOST HOTEL', -0.956859, -80.751458, 8, 7.7, 2.5, 2.7, TRUE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 12, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 5 Estrellas). Ubicado en Manta - Barbasquillo, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero","Piscina exterior","Restaurante gourmet","Bar / Lounge","Room Service 24h","Gimnasio & Spa","Acceso directo a playa","Salones de eventos","Concierge"]'::jsonb, 'https://images.unsplash.com/photo-1600566753086-00f18fb6b3ea?w=800&h=500&fit=crop&auto=format', NULL, NULL, 'www.hotelposeidon-manta.com', 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(114, 109, 'Hotel Agata', '1805747449001.002.2015467', NULL, 'HOTEL', '2_ESTRELLAS', 1, 'El Murciélago', NULL, NULL, -0.953434, -80.734596, 6.1, 5.9, 1.1, 0.8, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - El Murciélago, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600566752355-35792bedcfea?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(115, 110, 'Hotel Brisas del Pacifico', '1900715473001.002.2015649', NULL, 'HOTEL', '2_ESTRELLAS', 2, 'Tarqui', NULL, NULL, -0.957806, -80.709002, 3.3, 3, 3.1, 2.5, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 9, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hotel - 2 Estrellas). Ubicado en Manta - Tarqui, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["WiFi gratis","Aire acondicionado","Recepción"]'::jsonb, 'https://images.unsplash.com/photo-1600573472591-ee6b68d14c68?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'),
(116, 111, 'Hostal Casa Latina', '2300692122001.002.2015350', NULL, 'HOSTAL', '3_ESTRELLAS', 1, 'Malecón Escénico', NULL, NULL, -0.952675, -80.733448, 5.9, 5.8, 1, 0.7, FALSE, 15.00, TRUE, 'CONVENIO_SIN_COBRO', 'CONV-MANTA-2026', '2026-11-01', '2027-05-01', 0.00, 10.00, 11, 2.50, 'PAGO_DIRECTO_HOTEL', 'Establecimiento oficial de hospedaje adscrito al Catastro Turístico de Manta (Hostal - 3 Estrellas). Ubicado en Manta - Malecón Escénico, ofrece atención cordial, excelente conectividad y tarifas directas garantizadas con confirmación de reserva inmediata.', '["Admite mascotas (Pet Friendly)","WiFi gratis","Aire acondicionado","Recepción","TV Smart con cable","Desayuno disponible","Parqueadero"]'::jsonb, 'https://images.unsplash.com/photo-1600585154363-67eb9e2e2099?w=800&h=500&fit=crop&auto=format', NULL, NULL, NULL, 'ACTIVO', '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001')
ON CONFLICT (id_hotel) DO NOTHING;
SELECT setval(pg_get_serial_sequence('hotel', 'id_hotel'), (SELECT COALESCE(MAX(id_hotel), 1) FROM hotel), true);

-- 4. TIPOS DE HABITACIÓN (348 OFERTAS WEB)
INSERT INTO tipo_habitacion (id_hotel, codigo_interno, nombre, tipo_cama, capacidad_adultos, metraje_m2, precio_base_estandar, precio_referencial_tachado, cupos_totales_asignados_web, incluye_desayuno, amenidades, fotos_urls, activo) VALUES
(1, 'hotel-voyager-manta-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(1, 'hotel-voyager-manta-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(1, 'hotel-voyager-manta-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(2, 'hostal-el-naufrago-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(2, 'hostal-el-naufrago-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(2, 'hostal-el-naufrago-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(3, 'hostal-el-naufrago-2-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(3, 'hostal-el-naufrago-2-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(3, 'hostal-el-naufrago-2-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(4, 'mare-s-m-hostal-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(4, 'mare-s-m-hostal-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(4, 'mare-s-m-hostal-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(5, 'hostal-la-gran-familia-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(5, 'hostal-la-gran-familia-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(5, 'hostal-la-gran-familia-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(6, 'black-white-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 18, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(6, 'black-white-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(6, 'black-white-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 18, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(7, 'hostal-zambayas-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 20, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(7, 'hostal-zambayas-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(7, 'hostal-zambayas-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 21, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(8, 'hostal-los-esteros-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(8, 'hostal-los-esteros-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(8, 'hostal-los-esteros-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(9, 'hostal-premier-inn-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(9, 'hostal-premier-inn-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(9, 'hostal-premier-inn-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(10, 'pikeiro-blue-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(10, 'pikeiro-blue-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(10, 'pikeiro-blue-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(11, 'hostal-san-lorenzo-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 18, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(11, 'hostal-san-lorenzo-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(11, 'hostal-san-lorenzo-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 18, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(12, 'hosteria-el-bosque-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 50, 59, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(12, 'hosteria-el-bosque-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 37, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(12, 'hosteria-el-bosque-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 67, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(13, 'hotel-marina-breeze-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 55, 64, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(13, 'hotel-marina-breeze-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 41, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(13, 'hotel-marina-breeze-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 74, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(14, 'the-lookout-hostel-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(14, 'the-lookout-hostel-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(14, 'the-lookout-hostel-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(15, 'hostal-la-gaviota-dorada-de-manta-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(15, 'hostal-la-gaviota-dorada-de-manta-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(15, 'hostal-la-gaviota-dorada-de-manta-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(16, 'hostal-malania-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(16, 'hostal-malania-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(16, 'hostal-malania-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(17, 'hostal-canarias-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 50, 59, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(17, 'hostal-canarias-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 37, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(17, 'hostal-canarias-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 67, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(18, 'hostal-intiquilla-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 55, 64, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(18, 'hostal-intiquilla-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 41, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(18, 'hostal-intiquilla-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 74, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(19, 'mantahost-hotel-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 58, 145, 166, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(19, 'mantahost-hotel-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 43, 123, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(19, 'mantahost-hotel-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 45, 127, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(20, 'hotel-porto-velho-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(20, 'hotel-porto-velho-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(20, 'hotel-porto-velho-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(21, 'hotel-sail-plaza-manta-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 58, 175, 201, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(21, 'hotel-sail-plaza-manta-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 43, 148, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(21, 'hotel-sail-plaza-manta-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 45, 154, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(22, 'goldenmar-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 50, 59, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(22, 'goldenmar-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 37, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(22, 'goldenmar-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 67, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(23, 'pacifico-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(23, 'pacifico-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(23, 'pacifico-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(24, 'maria-jose-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(24, 'maria-jose-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(24, 'maria-jose-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(25, 'jacintita-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(25, 'jacintita-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(25, 'jacintita-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(26, 'leo-hotel-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(26, 'leo-hotel-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(26, 'leo-hotel-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(27, 'hotel-torres-del-norte-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(27, 'hotel-torres-del-norte-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(27, 'hotel-torres-del-norte-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(28, 'hostal-la-tortuga-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(28, 'hostal-la-tortuga-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(28, 'hostal-la-tortuga-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(29, 'hostal-perlamar-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(29, 'hostal-perlamar-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(29, 'hostal-perlamar-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(30, 'hostal-los-cactus-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(30, 'hostal-los-cactus-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(30, 'hostal-los-cactus-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(31, 'maryormar-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 18, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(31, 'maryormar-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(31, 'maryormar-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 18, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(32, 'hotel-hamilton-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 54, 82, 94, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(32, 'hotel-hamilton-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 40, 69, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(32, 'hotel-hamilton-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 42, 72, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(33, 'mar-y-tierra-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 55, 64, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(33, 'mar-y-tierra-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 41, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(33, 'mar-y-tierra-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 74, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(34, 'maria-fernanda-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(34, 'maria-fernanda-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(34, 'maria-fernanda-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(35, 'playa-murcielago-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(35, 'playa-murcielago-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(35, 'playa-murcielago-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(36, 'hostal-plata-de-mar-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(36, 'hostal-plata-de-mar-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(36, 'hostal-plata-de-mar-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(37, 'hostal-mi-kasa-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(37, 'hostal-mi-kasa-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(37, 'hostal-mi-kasa-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(38, 'del-mar-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(38, 'del-mar-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(38, 'del-mar-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(39, 'rosa-mar-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(39, 'rosa-mar-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(39, 'rosa-mar-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(40, 'avellan-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(40, 'avellan-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(40, 'avellan-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(41, 'cabanas-las-velas-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(41, 'cabanas-las-velas-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(41, 'cabanas-las-velas-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(42, 'hotel-oceanik-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(42, 'hotel-oceanik-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(42, 'hotel-oceanik-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(43, 'hostal-manakin-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(43, 'hostal-manakin-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(43, 'hostal-manakin-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(44, 'hostal-malecon-blue-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(44, 'hostal-malecon-blue-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(44, 'hostal-malecon-blue-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(45, 'hostal-manakin-45-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 65, 76, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(45, 'hostal-manakin-45-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 48, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(45, 'hostal-manakin-45-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 87, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(46, 'manta-airport-hotel-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(46, 'manta-airport-hotel-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(46, 'manta-airport-hotel-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(47, 'dorita-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 20, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(47, 'dorita-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(47, 'dorita-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 21, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(48, 'hostal-sisu-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(48, 'hostal-sisu-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(48, 'hostal-sisu-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(49, 'hostal-paris-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(49, 'hostal-paris-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(49, 'hostal-paris-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(50, 'playa-imperial-hostal-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(50, 'playa-imperial-hostal-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(50, 'playa-imperial-hostal-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(51, 'hostal-la-caida-del-sol-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 18, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(51, 'hostal-la-caida-del-sol-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(51, 'hostal-la-caida-del-sol-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 18, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(52, 'hostal-baumer-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(52, 'hostal-baumer-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(52, 'hostal-baumer-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(53, 'casa-umina-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 55, 64, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(53, 'casa-umina-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 41, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(53, 'casa-umina-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 74, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(54, 'hotel-mayita-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(54, 'hotel-mayita-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(54, 'hotel-mayita-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(55, 'hostal-brisas-del-pacifico-m-s-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(55, 'hostal-brisas-del-pacifico-m-s-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(55, 'hostal-brisas-del-pacifico-m-s-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(56, 'jordan-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 18, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(56, 'jordan-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(56, 'jordan-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 18, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(57, 'hostal-jordan-ii-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(57, 'hostal-jordan-ii-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(57, 'hostal-jordan-ii-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(58, 'veranera-hostal-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(58, 'veranera-hostal-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(58, 'veranera-hostal-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(59, 'hostal-los-mantas-i-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(59, 'hostal-los-mantas-i-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(59, 'hostal-los-mantas-i-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(60, 'hostal-costa-verde-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(60, 'hostal-costa-verde-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(60, 'hostal-costa-verde-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(61, 'hostal-blue-pacific-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(61, 'hostal-blue-pacific-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(61, 'hostal-blue-pacific-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(62, 'hotel-araguaney-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(62, 'hotel-araguaney-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(62, 'hotel-araguaney-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(63, 'hotel-boulevard-1-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(63, 'hotel-boulevard-1-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(63, 'hotel-boulevard-1-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(64, 'tepools-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(64, 'tepools-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(64, 'tepools-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(65, 'minotauro-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(65, 'minotauro-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(65, 'minotauro-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(66, 'hostal-piazolla-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(66, 'hostal-piazolla-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(66, 'hostal-piazolla-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(67, 'hotel-old-navy-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(67, 'hotel-old-navy-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(67, 'hotel-old-navy-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(68, 'san-roque-hostal-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(68, 'san-roque-hostal-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(68, 'san-roque-hostal-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(69, 'hotel-yormari-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(69, 'hotel-yormari-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(69, 'hotel-yormari-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(70, 'hostal-internacional-del-pacifico-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(70, 'hostal-internacional-del-pacifico-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(70, 'hostal-internacional-del-pacifico-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(71, 'hostal-porto-alegre-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 18, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(71, 'hostal-porto-alegre-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(71, 'hostal-porto-alegre-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 18, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(72, 'habitaciones-sky-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 50, 59, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(72, 'habitaciones-sky-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 37, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(72, 'habitaciones-sky-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 67, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(73, 'luz-de-aurora-hotel-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(73, 'luz-de-aurora-hotel-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(73, 'luz-de-aurora-hotel-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(74, 'hostalcabana-punta-la-barca-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(74, 'hostalcabana-punta-la-barca-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(74, 'hostalcabana-punta-la-barca-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(75, 'hostal-la-pinta-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(75, 'hostal-la-pinta-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(75, 'hostal-la-pinta-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(76, 'hostal-amelia-de-la-rosa-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(76, 'hostal-amelia-de-la-rosa-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(76, 'hostal-amelia-de-la-rosa-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(77, 'hostal-las-orquideas-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 20, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(77, 'hostal-las-orquideas-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(77, 'hostal-las-orquideas-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 21, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(78, 'hostal-los-tres-reyes-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(78, 'hostal-los-tres-reyes-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(78, 'hostal-los-tres-reyes-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(79, 'hostal-porlamar-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(79, 'hostal-porlamar-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(79, 'hostal-porlamar-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(80, 'hostal-oromar-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 65, 76, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(80, 'hostal-oromar-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 48, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(80, 'hostal-oromar-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 87, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(81, 'hotel-oro-verde-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 58, 165, 189, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(81, 'hotel-oro-verde-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 43, 140, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(81, 'hotel-oro-verde-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 45, 145, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(82, 'hotel-perla-spondylus-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 54, 82, 94, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(82, 'hotel-perla-spondylus-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 40, 69, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(82, 'hotel-perla-spondylus-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 42, 72, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(83, 'balandra-hotel-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 54, 89, 102, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(83, 'balandra-hotel-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 40, 75, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(83, 'balandra-hotel-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 42, 78, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(84, 'hotel-villakite-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(84, 'hotel-villakite-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(84, 'hotel-villakite-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(85, 'hotel-aquamarina-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 54, 103, 118, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(85, 'hotel-aquamarina-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 40, 87, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(85, 'hotel-aquamarina-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 42, 90, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(86, 'hotel-poseidon-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 58, 175, 201, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(86, 'hotel-poseidon-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 43, 148, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(86, 'hotel-poseidon-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 45, 154, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(87, 'navio-hotel-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 54, 82, 94, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(87, 'navio-hotel-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 40, 69, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(87, 'navio-hotel-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 42, 72, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(88, 'manta-mar-hotel-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 55, 64, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(88, 'manta-mar-hotel-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 41, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(88, 'manta-mar-hotel-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 74, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(89, 'playa-mar-hotel-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(89, 'playa-mar-hotel-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(89, 'playa-mar-hotel-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(90, 'hostal-internacional-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(90, 'hostal-internacional-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(90, 'hostal-internacional-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(91, 'stella-blu-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(91, 'stella-blu-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(91, 'stella-blu-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(92, 'puerto-manta-hostal-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(92, 'puerto-manta-hostal-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(92, 'puerto-manta-hostal-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(93, 'hotel-santa-fe-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(93, 'hotel-santa-fe-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(93, 'hotel-santa-fe-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(94, 'manta-surf-hotel-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(94, 'manta-surf-hotel-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(94, 'manta-surf-hotel-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(95, 'soga-corp-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 65, 76, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(95, 'soga-corp-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 48, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(95, 'soga-corp-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 87, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(96, 'd-marv-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(96, 'd-marv-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(96, 'd-marv-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(97, 'hotel-mar-azul-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 50, 59, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(97, 'hotel-mar-azul-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 37, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(97, 'hotel-mar-azul-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 67, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(98, 'hotel-dsh-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 54, 89, 102, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(98, 'hotel-dsh-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 40, 75, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(98, 'hotel-dsh-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 42, 78, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(99, 'hotel-rishuo-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 60, 70, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(99, 'hotel-rishuo-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 45, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(99, 'hotel-rishuo-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 81, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(100, 'hostal-d-marios-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(100, 'hostal-d-marios-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(100, 'hostal-d-marios-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(101, 'hoteles-manta-real-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(101, 'hoteles-manta-real-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(101, 'hoteles-manta-real-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(102, 'hostal-antares-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 31, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(102, 'hostal-antares-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 22, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(102, 'hostal-antares-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 32, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(103, 'hostal-oro-y-mar-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 22, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(103, 'hostal-oro-y-mar-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(103, 'hostal-oro-y-mar-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 23, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(104, 'hostal-timon-del-shaddai-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 24, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(104, 'hostal-timon-del-shaddai-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 17, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(104, 'hostal-timon-del-shaddai-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 25, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(105, 'blanjop-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(105, 'blanjop-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(105, 'blanjop-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(106, 'hostal-stockholm-suites-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 28, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(106, 'hostal-stockholm-suites-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 20, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(106, 'hostal-stockholm-suites-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 29, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(107, 'hostal-jireh-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 20, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(107, 'hostal-jireh-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 15, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(107, 'hostal-jireh-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 21, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(108, 'hostal-milan-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 34, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(108, 'hostal-milan-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 24, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(108, 'hostal-milan-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 35, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(109, 'san-marino-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(109, 'san-marino-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(109, 'san-marino-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(110, 'hostal-san-mateo-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 26, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(110, 'hostal-san-mateo-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 18, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(110, 'hostal-san-mateo-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 27, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(111, 'villaluna-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, TRUE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(111, 'villaluna-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(111, 'villaluna-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(112, 'hotel-vista-al-mar-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 50, 59, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(112, 'hotel-vista-al-mar-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 37, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(112, 'hotel-vista-al-mar-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 67, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(113, 'poseidon-cama-king', 'Habitación King Premium con Vista al Mar', '1 Cama King Size (2x2m)', 2, 58, 190, 218, 4, TRUE, '["WiFi alta velocidad","A/C climatizado","Vista panorámica al mar","Caja fuerte"]'::jsonb, '["https://images.unsplash.com/photo-1590490360182-c33d57733427?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(113, 'poseidon-cama-queen', 'Habitación Matrimonial Deluxe', '1 Cama Queen (1.60x2m)', 2, 43, 161, NULL, 5, TRUE, '["WiFi alta velocidad","A/C climatizado","Balcón privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(113, 'poseidon-camas-twin', 'Habitación Doble Ejecutiva', '2 Camas Individuales Twin (1.05x1.90m)', 2, 45, 167, NULL, 3, TRUE, '["WiFi alta velocidad","Smart TV","A/C climatizado","Mesa de trabajo"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(114, 'hotel-agata-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 37, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(114, 'hotel-agata-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 26, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(114, 'hotel-agata-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 38, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(115, 'hotel-brisas-del-pacifico-cama-matrimonial', 'Habitación Matrimonial Confort', '1 Cama Matrimonial (2 plazas)', 2, 18, 40, NULL, 4, FALSE, '["WiFi gratis","Ventilador o A/C","Baño privado","Agua caliente"]'::jsonb, '["https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(115, 'hotel-brisas-del-pacifico-cama-individual', 'Habitación Individual Económica', '1 Cama Individual (1 plaza)', 1, 13, 28, NULL, 3, FALSE, '["WiFi gratis","Baño privado","Ventilador"]'::jsonb, '["https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(115, 'hotel-brisas-del-pacifico-camas-twin', 'Habitación Doble Twin', '2 Camas Individuales separadas', 2, 19, 42, NULL, 2, FALSE, '["WiFi gratis","Baño privado","Ventilador / A/C"]'::jsonb, '["https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(116, 'hostal-casa-latina-cama-matrimonial', 'Habitación Matrimonial Queen', '1 Cama Queen o Matrimonial', 2, 22, 45, 53, 4, FALSE, '["WiFi","TV con cable","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1566665797739-1674de7a421a?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(116, 'hostal-casa-latina-cama-individual', 'Habitación Individual Clásica', '1 Cama Individual (1 plaza)', 1, 16, 33, NULL, 5, FALSE, '["WiFi","TV","A/C","Baño privado"]'::jsonb, '["https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE),
(116, 'hostal-casa-latina-cama-triple', 'Habitación Triple (Queen + Twin)', '1 Cama Matrimonial + 1 Cama Individual', 3, 28, 60, NULL, 2, FALSE, '["WiFi","TV Smart","A/C","Baño privado amplio"]'::jsonb, '["https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=600&h=380&fit=crop&auto=format"]'::jsonb, TRUE)
ON CONFLICT (id_hotel, codigo_interno) DO NOTHING;

-- 5. PLANES TARIFARIOS Y TEMPORADAS POR HOTEL
INSERT INTO plan_tarifa (id_hotel, codigo_plan, nombre, es_reembolsable, incluye_desayuno, ajuste_porcentaje, activo) VALUES
(1, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(1, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(1, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(2, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(2, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(2, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(3, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(3, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(3, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(4, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(4, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(4, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(5, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(5, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(5, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(6, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(6, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(6, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(7, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(7, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(7, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(8, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(8, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(8, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(9, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(9, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(9, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(10, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(10, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(10, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(11, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(11, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(11, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(12, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(12, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(12, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(13, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(13, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(13, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(14, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(14, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(14, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(15, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(15, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(15, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(16, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(16, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(16, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(17, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(17, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(17, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(18, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(18, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(18, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(19, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(19, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(19, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(20, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(20, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(20, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(21, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(21, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(21, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(22, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(22, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(22, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(23, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(23, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(23, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(24, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(24, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(24, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(25, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(25, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(25, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(26, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(26, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(26, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(27, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(27, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(27, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(28, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(28, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(28, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(29, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(29, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(29, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(30, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(30, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(30, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(31, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(31, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(31, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(32, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(32, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(32, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(33, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(33, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(33, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(34, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(34, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(34, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(35, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(35, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(35, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(36, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(36, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(36, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(37, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(37, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(37, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(38, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(38, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(38, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(39, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(39, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(39, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(40, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(40, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(40, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(41, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(41, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(41, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(42, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(42, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(42, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(43, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(43, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(43, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(44, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(44, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(44, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(45, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(45, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(45, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(46, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(46, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(46, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(47, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(47, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(47, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(48, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(48, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(48, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(49, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(49, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(49, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(50, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(50, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(50, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(51, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(51, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(51, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(52, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(52, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(52, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(53, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(53, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(53, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(54, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(54, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(54, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(55, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(55, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(55, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(56, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(56, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(56, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(57, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(57, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(57, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(58, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(58, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(58, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(59, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(59, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(59, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(60, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(60, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(60, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(61, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(61, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(61, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(62, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(62, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(62, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(63, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(63, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(63, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(64, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(64, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(64, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(65, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(65, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(65, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(66, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(66, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(66, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(67, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(67, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(67, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(68, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(68, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(68, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(69, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(69, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(69, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(70, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(70, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(70, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(71, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(71, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(71, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(72, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(72, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(72, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(73, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(73, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(73, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(74, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(74, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(74, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(75, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(75, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(75, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(76, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(76, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(76, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(77, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(77, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(77, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(78, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(78, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(78, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(79, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(79, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(79, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(80, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(80, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(80, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(81, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(81, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(81, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(82, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(82, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(82, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(83, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(83, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(83, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(84, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(84, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(84, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(85, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(85, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(85, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(86, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(86, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(86, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(87, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(87, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(87, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(88, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(88, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(88, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(89, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(89, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(89, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(90, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(90, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(90, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(91, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(91, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(91, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(92, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(92, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(92, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(93, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(93, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(93, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(94, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(94, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(94, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(95, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(95, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(95, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(96, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(96, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(96, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(97, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(97, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(97, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(98, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(98, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(98, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(99, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(99, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(99, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(100, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(100, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(100, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(101, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(101, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(101, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(102, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(102, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(102, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(103, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(103, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(103, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(104, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(104, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(104, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(105, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(105, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(105, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(106, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(106, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(106, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(107, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(107, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(107, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(108, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(108, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(108, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(109, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(109, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(109, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(110, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(110, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(110, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(111, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(111, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(111, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(112, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(112, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(112, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(113, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(113, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(113, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(114, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(114, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(114, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(115, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(115, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(115, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE),
(116, 'FLEXIBLE', 'Tarifa Flexible (Cancelación Gratuita)', TRUE, FALSE, 0.00, TRUE),
(116, 'NO_REEMBOLSABLE', 'Tarifa Promocional No Reembolsable (-10%)', FALSE, FALSE, -10.00, TRUE),
(116, 'DESAYUNO_PLUS', 'Plan Desayuno Incluido', TRUE, TRUE, 12.00, TRUE)
ON CONFLICT (id_hotel, codigo_plan) DO NOTHING;

INSERT INTO temporada (id_hotel, nombre, fecha_inicio, fecha_fin, multiplicador_precio, aplica_iva_8_decreto, activo) VALUES
(1, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(1, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(1, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(2, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(2, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(2, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(3, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(3, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(3, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(4, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(4, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(4, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(5, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(5, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(5, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(6, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(6, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(6, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(7, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(7, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(7, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(8, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(8, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(8, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(9, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(9, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(9, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(10, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(10, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(10, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(11, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(11, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(11, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(12, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(12, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(12, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(13, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(13, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(13, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(14, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(14, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(14, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(15, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(15, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(15, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(16, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(16, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(16, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(17, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(17, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(17, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(18, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(18, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(18, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(19, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(19, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(19, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(20, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(20, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(20, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(21, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(21, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(21, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(22, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(22, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(22, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(23, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(23, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(23, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(24, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(24, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(24, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(25, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(25, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(25, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(26, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(26, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(26, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(27, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(27, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(27, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(28, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(28, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(28, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(29, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(29, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(29, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(30, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(30, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(30, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(31, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(31, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(31, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(32, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(32, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(32, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(33, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(33, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(33, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(34, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(34, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(34, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(35, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(35, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(35, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(36, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(36, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(36, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(37, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(37, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(37, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(38, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(38, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(38, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(39, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(39, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(39, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(40, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(40, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(40, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(41, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(41, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(41, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(42, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(42, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(42, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(43, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(43, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(43, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(44, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(44, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(44, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(45, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(45, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(45, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(46, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(46, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(46, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(47, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(47, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(47, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(48, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(48, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(48, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(49, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(49, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(49, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(50, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(50, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(50, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(51, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(51, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(51, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(52, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(52, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(52, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(53, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(53, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(53, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(54, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(54, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(54, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(55, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(55, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(55, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(56, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(56, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(56, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(57, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(57, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(57, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(58, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(58, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(58, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(59, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(59, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(59, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(60, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(60, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(60, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(61, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(61, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(61, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(62, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(62, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(62, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(63, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(63, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(63, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(64, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(64, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(64, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(65, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(65, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(65, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(66, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(66, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(66, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(67, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(67, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(67, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(68, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(68, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(68, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(69, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(69, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(69, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(70, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(70, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(70, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(71, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(71, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(71, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(72, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(72, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(72, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(73, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(73, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(73, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(74, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(74, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(74, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(75, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(75, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(75, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(76, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(76, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(76, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(77, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(77, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(77, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(78, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(78, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(78, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(79, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(79, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(79, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(80, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(80, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(80, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(81, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(81, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(81, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(82, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(82, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(82, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(83, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(83, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(83, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(84, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(84, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(84, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(85, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(85, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(85, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(86, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(86, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(86, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(87, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(87, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(87, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(88, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(88, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(88, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(89, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(89, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(89, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(90, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(90, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(90, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(91, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(91, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(91, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(92, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(92, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(92, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(93, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(93, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(93, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(94, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(94, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(94, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(95, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(95, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(95, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(96, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(96, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(96, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(97, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(97, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(97, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(98, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(98, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(98, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(99, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(99, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(99, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(100, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(100, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(100, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(101, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(101, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(101, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(102, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(102, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(102, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(103, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(103, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(103, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(104, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(104, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(104, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(105, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(105, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(105, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(106, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(106, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(106, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(107, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(107, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(107, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(108, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(108, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(108, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(109, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(109, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(109, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(110, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(110, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(110, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(111, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(111, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(111, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(112, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(112, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(112, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(113, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(113, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(113, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(114, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(114, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(114, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(115, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(115, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(115, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE),
(116, 'Temporada Baja', '2026-05-01', '2026-06-30', 0.80, FALSE, TRUE),
(116, 'Temporada Media', '2026-09-01', '2026-11-30', 1.00, FALSE, TRUE),
(116, 'Temporada Alta y Feriados', '2026-12-01', '2027-03-31', 1.35, FALSE, TRUE);

-- 6. ACCESOS MULTI-HOTEL DE PERSONAL DEMO (INCLUYE SUCURSAL CON MISMO RUC)
INSERT INTO usuario_hotel_acceso (id_usuario, id_hotel, id_rol_en_hotel, es_predeterminado, activo) VALUES
('00000000-0000-4000-a000-000000000002', 1, 'ADMIN_HOTEL', TRUE, TRUE),
('00000000-0000-4000-a000-000000000002', 2, 'ADMIN_HOTEL', FALSE, TRUE),
('00000000-0000-4000-a000-000000000002', 3, 'ADMIN_HOTEL', FALSE, TRUE),
('00000000-0000-4000-a000-000000000003', 1, 'REVENUE_MANAGER', TRUE, TRUE),
('00000000-0000-4000-a000-000000000003', 2, 'REVENUE_MANAGER', FALSE, TRUE),
('00000000-0000-4000-a000-000000000004', 1, 'RECEPCIONISTA', TRUE, TRUE),
('00000000-0000-4000-a000-000000000005', 1, 'AUDITOR_CONTABLE', TRUE, TRUE)
ON CONFLICT (id_usuario, id_hotel) DO NOTHING;

-- 7. REGISTROS INICIALES DE AUDITORÍA (INICIO DE SESIÓN Y ALTA DE CATASTRO)
INSERT INTO bitacora_auditoria (id_usuario, email_intento, id_hotel, evento, modulo, resultado, tabla_afectada, id_registro_afectado, descripcion, ip_cliente) VALUES
('00000000-0000-4000-a000-000000000001', 'admin@alojamanta.ec', NULL, 'LOGIN_EXITOSO', 'AUTH', 'EXITO', 'usuario', '00000000-0000-4000-a000-000000000001', 'Inicio de sesión del Superadministrador cantonal', '127.0.0.1'),
('00000000-0000-4000-a000-000000000001', 'admin@alojamanta.ec', 1, 'ALTA_HOTEL', 'HOTELES', 'EXITO', 'hotel', '1', 'Carga inicial oficial de 116 establecimientos de Manta', '127.0.0.1'),
('00000000-0000-4000-a000-000000000001', 'admin@alojamanta.ec', 3, 'ALTA_HOTEL', 'HOTELES', 'EXITO', 'hotel', '3', 'Alta de segundo establecimiento compartiendo RUC 0200508570001 con distinto nombre comercial', '127.0.0.1');

-- 7. MÉTODOS DE PAGO INICIALES POR HOTEL (DIRECT-TO-MERCHANT: CONFIGURABLES POR CADA ESTABLECIMIENTO)
-- Cada establecimiento habilita en su panel los métodos propios con los que recibe pagos directos de los huéspedes.
INSERT INTO hotel_metodo_pago (id_hotel, tipo_metodo, proveedor, nombre_visible, ambiente, activo, orden_visual, datos_bancarios_publicos, instrucciones_huesped)
SELECT
    h.id_hotel,
    'TRANSFERENCIA_BANCARIA',
    'BANCO_LOCAL',
    'Transferencia Bancaria Directa al Hotel',
    'PRODUCCION',
    TRUE,
    1,
    jsonb_build_object(
        'titular', e.razon_social,
        'ruc_titular', e.ruc,
        'banco', COALESCE(h.banco_acreditacion, 'Por configurar en panel del hotel'),
        'tipo_cuenta', COALESCE(h.tipo_cuenta_bancaria, 'CORRIENTE')
    ),
    'Realiza la transferencia directa a la cuenta del alojamiento y adjunta tu comprobante para confirmación.'
FROM hotel h
JOIN empresa_propietaria e ON h.id_empresa = e.id_empresa
ON CONFLICT (id_hotel, tipo_metodo, proveedor) DO NOTHING;

INSERT INTO hotel_metodo_pago (id_hotel, tipo_metodo, proveedor, nombre_visible, ambiente, activo, orden_visual, instrucciones_huesped)
SELECT
    h.id_hotel,
    'PAGO_RECEPCION',
    'RECEPCION_HOTEL',
    'Pago Directo en Recepción del Hotel',
    'PRODUCCION',
    TRUE,
    2,
    'Abona el valor total directamente en la recepción del establecimiento al momento del check-in.'
FROM hotel h
ON CONFLICT (id_hotel, tipo_metodo, proveedor) DO NOTHING;

INSERT INTO hotel_metodo_pago (id_hotel, tipo_metodo, proveedor, nombre_visible, ambiente, activo, orden_visual, instrucciones_huesped)
SELECT
    h.id_hotel,
    'PAYPHONE',
    'PAYPHONE',
    'PayPhone Comercio del Hotel',
    'SANDBOX',
    (h.id_categoria IN ('5_ESTRELLAS', '4_ESTRELLAS', '3_ESTRELLAS')),
    3,
    'Cobro directo a la cuenta comercial PayPhone del establecimiento.'
FROM hotel h
ON CONFLICT (id_hotel, tipo_metodo, proveedor) DO NOTHING;

INSERT INTO hotel_metodo_pago (id_hotel, tipo_metodo, proveedor, nombre_visible, ambiente, activo, orden_visual, instrucciones_huesped)
SELECT
    h.id_hotel,
    'TARJETA_PASARELA',
    'DATAFAST',
    'Tarjeta de Crédito / Débito (Pasarela del Hotel)',
    'SANDBOX',
    (h.id_categoria IN ('5_ESTRELLAS', '4_ESTRELLAS')),
    4,
    'Cobro seguro en línea procesado directamente por el comercio del establecimiento.'
FROM hotel h
ON CONFLICT (id_hotel, tipo_metodo, proveedor) DO NOTHING;
