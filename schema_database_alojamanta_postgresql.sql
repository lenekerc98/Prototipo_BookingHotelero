-- ==============================================================================
-- SISTEMA DE GESTIÓN Y COMERCIALIZACIÓN HOTELERA: ALOJAMANTA
-- BASE DE DATOS RELACIONAL POSTGRESQL 16+
-- ==============================================================================
-- Ámbito: Cantón Manta, Provincia de Manabí, República del Ecuador
-- Normativa: Ley de Turismo del Ecuador (Art. 41 - 10% Servicio), Decretos Ejecutivos de IVA (15% / 8%),
--            Ordenanza Municipal GAD Manta (Tasa de Pernoctación US$ 2.50), Ficha Técnica SRI Facturación
--            Electrónica v2.1 (Algoritmo Módulo 11) y Ley Orgánica de Protección de Datos Personales (LOPDP).
-- Modelo de Negocio: Intermediación OTA con cobro online al huésped, liquidación al hotel mediante
--                   Tarjeta Virtual B2B (VCC) para cobro en POS (Datafast/Medianet), y Facturación Electrónica
--                   SRI directa emitida por el Hotel al Huésped a la llegada.
-- ==============================================================================

-- Habilitar extensiones necesarias
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- 1. MÓDULO DE GOBERNANZA, CATASTRO TURÍSTICO Y CLASIFICACIÓN
-- ==============================================================================

-- Catálogo de Parroquias del Cantón Manta
CREATE TABLE parroquia_manta (
    id_parroquia SERIAL PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL UNIQUE,
    tipo_zona VARCHAR(20) NOT NULL CHECK (tipo_zona IN ('URBANA', 'RURAL')),
    descripcion TEXT,
    codigo_postal VARCHAR(10) DEFAULT '130801',
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE parroquia_manta IS 'División territorial oficial del Cantón Manta para análisis geo-espacial y catastro.';

-- Clasificación de Modalidad de Alojamiento (Ministerio de Turismo de Ecuador)
CREATE TABLE tipo_alojamiento (
    id_tipo_alojamiento VARCHAR(30) PRIMARY KEY, -- 'HOTEL', 'HOSTAL', 'HOSTERIA', 'RESORT', 'CABANAS', 'APART_HOTEL'
    denominacion VARCHAR(80) NOT NULL,
    descripcion TEXT,
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

-- Categorización Oficial por Estrellas (MINTUR)
CREATE TABLE categoria_hotel (
    id_categoria VARCHAR(30) PRIMARY KEY, -- '5_ESTRELLAS', '4_ESTRELLAS', '3_ESTRELLAS', '2_ESTRELLAS', '1_ESTRELLA'
    estrellas SMALLINT NOT NULL CHECK (estrellas BETWEEN 1 AND 5),
    denominacion VARCHAR(50) NOT NULL
);

-- ==============================================================================
-- 2. MÓDULO DE CONTROL DE ACCESO, ROLES (RBAC) Y USUARIOS
-- ==============================================================================

-- Catálogo de Roles del Sistema
CREATE TABLE rol (
    id_rol VARCHAR(30) PRIMARY KEY, -- 'SUPERADMIN', 'ADMIN_HOTEL', 'REVENUE_MANAGER', 'RECEPCIONISTA', 'AUDITOR_CONTABLE', 'HUESPED'
    nombre VARCHAR(60) NOT NULL,
    descripcion TEXT,
    nivel_jerarquia SMALLINT NOT NULL DEFAULT 5, -- 1: Superadmin, 2: Gerente, 3: Revenue, 4: Operativo, 5: Huésped
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Catálogo de Permisos Granulares
CREATE TABLE permiso (
    id_permiso VARCHAR(60) PRIMARY KEY, -- Ej: 'hoteles:registro', 'tarifas:actualizar', 'vcc:redimir_pos', 'sri:emitir_factura'
    modulo VARCHAR(40) NOT NULL,        -- 'HOTELES', 'TARIFAS', 'RESERVAS', 'VCC_B2B', 'FACTURACION_SRI', 'ANALITICA', 'USUARIOS'
    descripcion TEXT NOT NULL
);

-- Tabla Puente: Permisos por Rol
CREATE TABLE rol_permiso (
    id_rol VARCHAR(30) NOT NULL REFERENCES rol(id_rol) ON DELETE CASCADE,
    id_permiso VARCHAR(60) NOT NULL REFERENCES permiso(id_permiso) ON DELETE CASCADE,
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id_rol, id_permiso)
);

-- Usuarios del Sistema (Personal de AlojaManta, Hoteles y Huéspedes)
CREATE TABLE usuario (
    id_usuario UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_rol_predeterminado VARCHAR(30) NOT NULL REFERENCES rol(id_rol),
    email VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL, -- Hashing Argon2id o bcrypt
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

-- ==============================================================================
-- 3. MÓDULO INTEGRAL DE REGISTRO DEL HOTEL (MAESTRO ONBOARDING)
-- ==============================================================================
-- Contiene toda la información legal, tributaria (SRI), catastral (GAD Manta),
-- operativa, geoespacial y bancaria necesaria para operar y liquidar.

CREATE TABLE hotel (
    id_hotel VARCHAR(60) PRIMARY KEY, -- Identificador tipo slug, ej: 'poseidon', 'oro-verde-manta'
    
    -- Información Legal y Comercial
    razon_social VARCHAR(200) NOT NULL, -- Nombre jurídico registrado en SRI / Superintendencia
    nombre_comercial VARCHAR(200) NOT NULL, -- Rótulo comercial público
    ruc CHAR(13) NOT NULL UNIQUE CHECK (ruc ~ '^[0-9]{10}001$'), -- RUC ecuatoriano de 13 dígitos
    representante_legal_nombres VARCHAR(150) NOT NULL,
    representante_legal_identificacion VARCHAR(20) NOT NULL,
    representante_legal_email VARCHAR(120) NOT NULL,
    representante_legal_telefono VARCHAR(30) NOT NULL,
    
    -- Configuración Tributaria y Parámetros SRI para Facturación
    regimen_tributario VARCHAR(40) NOT NULL DEFAULT 'REGIMEN_GENERAL'
        CHECK (regimen_tributario IN ('REGIMEN_GENERAL', 'RIMPE_EMPRENDEDOR', 'RIMPE_NEGOCIO_POPULAR')),
    obligado_contabilidad BOOLEAN NOT NULL DEFAULT TRUE,
    agente_retencion_resolucion VARCHAR(60), -- Nro. de Resolución SRI si es agente de retención
    contribuyente_especial_resolucion VARCHAR(60), -- Nro. de Resolución si es Contribuyente Especial
    codigo_establecimiento_sri CHAR(3) NOT NULL DEFAULT '001', -- Código 'estab' 3 dígitos (ej: '001')
    punto_emision_sri CHAR(3) NOT NULL DEFAULT '001',          -- Código 'ptoEmi' 3 dígitos (ej: '001')
    secuencial_factura_actual BIGINT NOT NULL DEFAULT 1,      -- Contador de facturación electrónica
    ambiente_sri SMALLINT NOT NULL DEFAULT 2 CHECK (ambiente_sri IN (1, 2)), -- 1: Pruebas, 2: Producción
    firma_electronica_configurada BOOLEAN NOT NULL DEFAULT FALSE,
    firma_electronica_expiracion TIMESTAMP WITH TIME ZONE,
    
    -- Catastro Municipal y Licencias Cantón Manta
    clave_catastral_predial VARCHAR(60) NOT NULL UNIQUE, -- Clave catastral predial emitida por GAD Manta
    licencia_luaf VARCHAR(60) NOT NULL, -- Licencia Única Anual de Funcionamiento (GAD Manta)
    registro_mintur VARCHAR(60) NOT NULL, -- Código de Registro Nacional del Ministerio de Turismo
    id_tipo_alojamiento VARCHAR(30) NOT NULL REFERENCES tipo_alojamiento(id_tipo_alojamiento),
    id_categoria VARCHAR(30) NOT NULL REFERENCES categoria_hotel(id_categoria),
    
    -- Localización Geoespacial en Manta
    id_parroquia INT NOT NULL REFERENCES parroquia_manta(id_parroquia),
    direccion_calle_principal VARCHAR(150) NOT NULL,
    direccion_calle_secundaria VARCHAR(150),
    numero_inmueble VARCHAR(30) NOT NULL,
    referencia_ubicacion VARCHAR(255),
    latitud NUMERIC(10, 8) NOT NULL,
    longitud NUMERIC(11, 8) NOT NULL,
    distancia_aeropuerto_mec_km NUMERIC(5, 2),   -- Distancia al Aeropuerto Eloy Alfaro (MEC)
    distancia_terminal_terrestre_km NUMERIC(5, 2), -- Distancia al Terminal Terrestre El Palmar
    distancia_playa_murcielago_km NUMERIC(5, 2), -- Distancia al Malecón Escénico / Playa Murciélago
    distancia_mall_pacifico_km NUMERIC(5, 2),    -- Distancia a Mall del Pacífico
    
    -- Impuestos y Políticas Operativas
    aplica_servicio_10 BOOLEAN NOT NULL DEFAULT TRUE, -- 10% de Propina/Servicio Turístico (Art. 41 Ley Turismo)
    tarifa_iva_defecto NUMERIC(4, 2) NOT NULL DEFAULT 15.00 CHECK (tarifa_iva_defecto IN (15.00, 8.00, 0.00)),
    aplica_tasa_pernoctacion_gad BOOLEAN NOT NULL DEFAULT TRUE, -- US$ 2.50 / noche (Ordenanza Manta)
    hora_check_in TIME NOT NULL DEFAULT '14:00:00',
    hora_check_out TIME NOT NULL DEFAULT '11:00:00',
    dias_cancelacion_gratuita SMALLINT NOT NULL DEFAULT 2,
    
    -- Liquidación Financiera y Parámetros POS para cobro de Tarjetas Virtuales B2B
    banco_acreditacion VARCHAR(100) NOT NULL, -- Ej: Banco Pichincha, Banco Guayaquil, Banco Pacífico
    tipo_cuenta_bancaria VARCHAR(30) NOT NULL CHECK (tipo_cuenta_bancaria IN ('CORRIENTE', 'AHORROS')),
    numero_cuenta_bancaria VARCHAR(40) NOT NULL,
    titular_cuenta_bancaria VARCHAR(150) NOT NULL,
    identificacion_titular_cuenta VARCHAR(20) NOT NULL,
    email_notificaciones_financieras VARCHAR(150) NOT NULL,
    pos_red_adquirente VARCHAR(40) NOT NULL DEFAULT 'DATAFAST' CHECK (pos_red_adquirente IN ('DATAFAST', 'MEDIANET', 'AMBAS')),
    pos_codigo_establecimiento VARCHAR(50) NOT NULL, -- Merchant ID (MID) del hotel en el POS físico
    porcentaje_comision_ota NUMERIC(5, 2) NOT NULL DEFAULT 10.00 CHECK (porcentaje_comision_ota >= 0),
    
    -- Metadatos y Estado
    foto_portada_url TEXT,
    telefono_contacto VARCHAR(30) NOT NULL,
    email_contacto VARCHAR(120) NOT NULL,
    sitio_web VARCHAR(200),
    estado_hotel VARCHAR(30) NOT NULL DEFAULT 'PENDIENTE_APROBACION'
        CHECK (estado_hotel IN ('PENDIENTE_APROBACION', 'ACTIVO', 'SUSPENDIDO', 'INACTIVO')),
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_hotel_ruc ON hotel(ruc);
CREATE INDEX idx_hotel_parroquia ON hotel(id_parroquia);
CREATE INDEX idx_hotel_estado ON hotel(estado_hotel);
CREATE INDEX idx_hotel_coords ON hotel(latitud, longitud);

-- Relación N:M entre Usuarios y Hoteles (Permite que un usuario administre 1 o varios hoteles / cadenas)
CREATE TABLE usuario_hotel_acceso (
    id_usuario UUID NOT NULL REFERENCES usuario(id_usuario) ON DELETE CASCADE,
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    id_rol_en_hotel VARCHAR(30) NOT NULL REFERENCES rol(id_rol),
    es_predeterminado BOOLEAN NOT NULL DEFAULT FALSE,
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (id_usuario, id_hotel)
);

-- ==============================================================================
-- 4. MÓDULO DE HABITACIONES, CUPOS WEB Y REVENUE MANAGEMENT
-- ==============================================================================

-- Catálogo de Tipos de Habitación (Comercialización por Tipología y Cupos Web)
CREATE TABLE tipo_habitacion (
    id_tipo_habitacion UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    codigo_interno VARCHAR(40) NOT NULL, -- Ej: 'MAT-DLX-OCEAN', 'TWIN-STD'
    nombre VARCHAR(120) NOT NULL,        -- Ej: 'Habitación Matrimonial King con Vista al Mar'
    descripcion TEXT,
    tipo_cama VARCHAR(80) NOT NULL,      -- Ej: '1 Cama King Size (2x2m)', '2 Camas Twin'
    capacidad_adultos SMALLINT NOT NULL CHECK (capacidad_adultos > 0),
    capacidad_ninos SMALLINT NOT NULL DEFAULT 0,
    metraje_m2 NUMERIC(5, 2),
    precio_base_estandar NUMERIC(10, 2) NOT NULL CHECK (precio_base_estandar > 0),
    precio_referencial_tachado NUMERIC(10, 2),
    cupos_totales_asignados_web INT NOT NULL DEFAULT 5 CHECK (cupos_totales_asignados_web >= 0),
    incluye_desayuno BOOLEAN NOT NULL DEFAULT FALSE,
    amenidades JSONB DEFAULT '[]'::jsonb, -- Array de strings: ["WiFi", "AC", "Caja Fuerte", "Balcón"]
    fotos_urls JSONB DEFAULT '[]'::jsonb,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (id_hotel, codigo_interno)
);

CREATE INDEX idx_tipo_habitacion_hotel ON tipo_habitacion(id_hotel);

-- Control Diario de Cupos Web e Inventario (Desacoplado de PMS físico)
CREATE TABLE cupo_diario_habitacion (
    id_cupo UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_tipo_habitacion UUID NOT NULL REFERENCES tipo_habitacion(id_tipo_habitacion) ON DELETE CASCADE,
    fecha DATE NOT NULL,
    cupos_disponibles INT NOT NULL CHECK (cupos_disponibles >= 0),
    cupos_bloqueados_reserva INT NOT NULL DEFAULT 0 CHECK (cupos_bloqueados_reserva >= 0),
    parada_de_ventas BOOLEAN NOT NULL DEFAULT FALSE, -- Stop Sell activado por Revenue
    precio_especifico_fecha NUMERIC(10, 2),          -- Override tarifario para eventos (Carnaval, etc.)
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (id_tipo_habitacion, fecha)
);

CREATE INDEX idx_cupo_diario_fecha ON cupo_diario_habitacion(id_tipo_habitacion, fecha);

-- Temporadas Comerciales (Multiplicadores de Tarifa y Reglas de IVA 8% Feriados)
CREATE TABLE temporada (
    id_temporada UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    nombre VARCHAR(80) NOT NULL, -- Ej: 'Temporada de Ballenas Jorobadas', 'Carnaval Manta', 'Temporada Baja'
    fecha_inicio DATE NOT NULL,
    fecha_fin DATE NOT NULL,
    multiplicador_precio NUMERIC(4, 2) NOT NULL DEFAULT 1.00 CHECK (multiplicador_precio > 0),
    aplica_iva_8_decreto BOOLEAN NOT NULL DEFAULT FALSE, -- Bandera para activación automática del 8%
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    CHECK (fecha_fin >= fecha_inicio)
);

-- Planes Tarifarios (Condiciones de Venta)
CREATE TABLE plan_tarifa (
    id_plan_tarifa UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel) ON DELETE CASCADE,
    codigo_plan VARCHAR(40) NOT NULL, -- 'FLEXIBLE', 'NO_REEMBOLSABLE', 'DESAYUNO_PLUS'
    nombre VARCHAR(100) NOT NULL,
    es_reembolsable BOOLEAN NOT NULL DEFAULT TRUE,
    incluye_desayuno BOOLEAN NOT NULL DEFAULT FALSE,
    ajuste_porcentaje NUMERIC(5, 2) NOT NULL DEFAULT 0.00, -- Ej: -10.00 para No Reembolsable
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (id_hotel, codigo_plan)
);

-- ==============================================================================
-- 5. MÓDULO DE HUÉSPEDES, RESERVAS Y VOUCHERS
-- ==============================================================================

-- Maestro de Huéspedes (Sujetos de Facturación SRI y Análisis Demográfico)
CREATE TABLE huesped (
    id_huesped UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tipo_documento VARCHAR(20) NOT NULL CHECK (tipo_documento IN ('CEDULA', 'RUC', 'PASAPORTE', 'CONSUMIDOR_FINAL')),
    numero_documento VARCHAR(20) NOT NULL,
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    razon_social VARCHAR(200), -- Nombre corporativo en caso de requerir Factura con RUC
    email VARCHAR(150) NOT NULL,
    telefono_whatsapp VARCHAR(30),
    direccion_fiscal VARCHAR(255) DEFAULT 'Manta, Ecuador',
    
    -- Variables para Analítica Demográfica y Segmentación Turística
    pais_residencia CHAR(2) NOT NULL DEFAULT 'EC',
    provincia_residencia VARCHAR(80), -- Ej: 'Pichincha', 'Guayas', 'Azuay', 'Manabí'
    ciudad_residencia VARCHAR(80),
    nacionalidad VARCHAR(60) NOT NULL DEFAULT 'Ecuatoriana',
    consentimiento_lopdp BOOLEAN NOT NULL DEFAULT TRUE, -- Aceptación de política de privacidad
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (tipo_documento, numero_documento)
);

CREATE INDEX idx_huesped_doc ON huesped(tipo_documento, numero_documento);
CREATE INDEX idx_huesped_email ON huesped(email);
CREATE INDEX idx_huesped_provincia ON huesped(provincia_residencia);

-- Cabecera Transaccional de Reserva
CREATE TABLE reserva (
    id_reserva VARCHAR(40) PRIMARY KEY, -- Formato: 'RES-2026-004821'
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel),
    id_huesped UUID NOT NULL REFERENCES huesped(id_huesped),
    codigo_voucher VARCHAR(30) NOT NULL UNIQUE, -- Código alfanumérico seguro para validación (ej: 'VCH-MANTA-7492')
    
    -- Fechas y Parámetros de Estancia
    fecha_creacion TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    fecha_check_in DATE NOT NULL,
    fecha_check_out DATE NOT NULL,
    noches INT NOT NULL CHECK (noches > 0),
    cantidad_adultos INT NOT NULL CHECK (cantidad_adultos > 0),
    cantidad_ninos INT NOT NULL DEFAULT 0,
    hora_estimada_llegada TIME,
    observaciones_especiales TEXT,
    
    -- Desglose Financiero y Tributario Ecuatoriano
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
    
    -- Comisión de Plataforma y Liquidación B2B
    porcentaje_comision_ota NUMERIC(5, 2) NOT NULL DEFAULT 10.00,
    comision_ota_monto NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    monto_neto_hotel NUMERIC(10, 2) NOT NULL, -- Total a transferir/autorizar en Tarjeta Virtual VCC
    
    -- Estados Operativos
    estado_reserva VARCHAR(30) NOT NULL DEFAULT 'CONFIRMADA'
        CHECK (estado_reserva IN ('PENDIENTE_PAGO', 'CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA', 'CANCELADA', 'NO_SHOW')),
    voucher_validado BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_validacion_voucher TIMESTAMP WITH TIME ZONE,
    validado_por_usuario_id UUID REFERENCES usuario(id_usuario),
    
    -- Variables para Análisis de Datos y Revenue Management
    canal_adquisicion VARCHAR(40) NOT NULL DEFAULT 'MOTOR_WEB_ALOJAMANTA',
    motivo_viaje VARCHAR(60) DEFAULT 'VACACIONAL_PLAYA'
        CHECK (motivo_viaje IN ('VACACIONAL_PLAYA', 'CORPORATIVO_NEGOCIOS', 'EVENTO_DEPORTIVO', 'GASTRONOMIA', 'TRANSITO_AEROPUERTO')),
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

-- Detalle de Líneas de Habitación en la Reserva
CREATE TABLE reserva_detalle_item (
    id_detalle UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_reserva VARCHAR(40) NOT NULL REFERENCES reserva(id_reserva) ON DELETE CASCADE,
    id_tipo_habitacion UUID NOT NULL REFERENCES tipo_habitacion(id_tipo_habitacion),
    id_plan_tarifa UUID NOT NULL REFERENCES plan_tarifa(id_plan_tarifa),
    cantidad_habitaciones INT NOT NULL DEFAULT 1 CHECK (cantidad_habitaciones > 0),
    tarifa_noche_pactada NUMERIC(10, 2) NOT NULL,
    subtotal_linea NUMERIC(10, 2) NOT NULL
);

-- Servicios Adicionales Contratados (Traslado Aeropuerto MEC, Cama extra, etc.)
CREATE TABLE reserva_servicio_adicional (
    id_servicio_reserva UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_reserva VARCHAR(40) NOT NULL REFERENCES reserva(id_reserva) ON DELETE CASCADE,
    tipo_servicio VARCHAR(60) NOT NULL, -- 'TRASLADO_AEROPUERTO_MEC', 'CAMA_SUPLETORIA', 'CUNA_CORTESIA', 'LATE_CHECKOUT'
    descripcion VARCHAR(200) NOT NULL,
    costo_usd NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    es_cortesia BOOLEAN NOT NULL DEFAULT FALSE
);

-- ==============================================================================
-- 6. MÓDULO B2B DE TARJETAS VIRTUALES (VCC) - ALOJAMANTA -> HOTEL
-- ==============================================================================
-- El huésped paga online en AlojaManta. La plataforma emite una Tarjeta Virtual B2B (VCC)
-- exclusiva para que el recepcionista del hotel la redima en su POS físico (Datafast/Medianet).

CREATE TABLE tarjeta_virtual_vcc (
    id_vcc UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_reserva VARCHAR(40) NOT NULL UNIQUE REFERENCES reserva(id_reserva) ON DELETE RESTRICT,
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel),
    
    -- Datos de la Tarjeta Corporativa B2B (Seguridad PCI-DSS y Enmascaramiento)
    numero_tarjeta_enmascarado VARCHAR(25) NOT NULL, -- Ej: '•••• •••• •••• 9412' (Visible para referencia)
    numero_tarjeta_token TEXT NOT NULL,              -- Token seguro cifrado para desencriptar en recepción
    cvv_token TEXT NOT NULL,                         -- CVV dinámico cifrado
    fecha_expiracion_mes_anio CHAR(5) NOT NULL,      -- '12/28'
    titular_tarjeta VARCHAR(100) NOT NULL DEFAULT 'ALOJAMANTA B2B SETTLEMENT',
    monto_autorizado_usd NUMERIC(10, 2) NOT NULL CHECK (monto_autorizado_usd > 0),
    moneda CHAR(3) NOT NULL DEFAULT 'USD',
    
    -- Ventana de Activación y Caducidad
    fecha_activacion TIMESTAMP WITH TIME ZONE NOT NULL, -- Se activa a las 14:00 del día de check-in
    fecha_expiracion TIMESTAMP WITH TIME ZONE NOT NULL, -- Vence 7 días después de la fecha de check-out
    
    -- Registro de Redención en el Datáfono Físico del Hotel
    estado_vcc VARCHAR(30) NOT NULL DEFAULT 'PENDIENTE_ACTIVACION'
        CHECK (estado_vcc IN ('PENDIENTE_ACTIVACION', 'ACTIVA_PARA_COBRO', 'COBRADA_EN_POS', 'EXPIRADA', 'CANCELADA')),
    redimida_en_pos BOOLEAN NOT NULL DEFAULT FALSE,
    codigo_autorizacion_pos VARCHAR(40), -- Código emitido por el datáfono Datafast (ej: 'DF-684291')
    red_adquirente_pos VARCHAR(30) DEFAULT 'DATAFAST' CHECK (red_adquirente_pos IN ('DATAFAST', 'MEDIANET')),
    terminal_pos_id VARCHAR(50),
    fecha_cobro_pos TIMESTAMP WITH TIME ZONE,
    cobrado_por_usuario_id UUID REFERENCES usuario(id_usuario),
    comprobante_pos_voucher_url TEXT,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_vcc_reserva ON tarjeta_virtual_vcc(id_reserva);
CREATE INDEX idx_vcc_hotel ON tarjeta_virtual_vcc(id_hotel);
CREATE INDEX idx_vcc_estado ON tarjeta_virtual_vcc(estado_vcc);

-- ==============================================================================
-- 7. MÓDULO DE FACTURACIÓN ELECTRÓNICA SRI (HOTEL -> HUÉSPED)
-- ==============================================================================
-- Conforme a la Ficha Técnica de Facturación Electrónica del SRI Ecuador (v2.1).
-- El Hotel emite la factura electrónica directa al Huésped con su propia firma electrónica.

CREATE TABLE factura_electronica_sri (
    id_factura UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_hotel VARCHAR(60) NOT NULL REFERENCES hotel(id_hotel),
    id_reserva VARCHAR(40) NOT NULL REFERENCES reserva(id_reserva),
    
    -- Datos de Identificación del Comprobante según SRI
    clave_acceso_sri CHAR(49) NOT NULL UNIQUE CHECK (clave_acceso_sri ~ '^[0-9]{49}$'),
    numero_autorizacion_sri VARCHAR(49),
    fecha_autorizacion_sri TIMESTAMP WITH TIME ZONE,
    estab CHAR(3) NOT NULL, -- Código de establecimiento (ej: '001')
    pto_emi CHAR(3) NOT NULL, -- Punto de emisión (ej: '001')
    secuencial CHAR(9) NOT NULL, -- Secuencial de 9 dígitos (ej: '000004921')
    numero_comprobante_formato VARCHAR(20) NOT NULL, -- '001-001-000004921'
    fecha_emision DATE NOT NULL,
    tipo_ambiente SMALLINT NOT NULL DEFAULT 2 CHECK (tipo_ambiente IN (1, 2)), -- 1: Pruebas, 2: Producción
    
    -- Datos del Comprador / Receptor (Huésped)
    receptor_tipo_identificacion CHAR(2) NOT NULL CHECK (receptor_tipo_identificacion IN ('04', '05', '06', '07', '08')),
    -- '04': RUC, '05': Cédula, '06': Pasaporte, '07': Consumidor Final, '08': Identificación Exterior
    receptor_identificacion VARCHAR(20) NOT NULL,
    receptor_razon_social VARCHAR(200) NOT NULL,
    receptor_direccion VARCHAR(255) NOT NULL,
    receptor_email VARCHAR(150) NOT NULL,
    receptor_telefono VARCHAR(30),
    
    -- Desglose Tributario Oficial SRI
    subtotal_sin_impuestos NUMERIC(10, 2) NOT NULL CHECK (subtotal_sin_impuestos >= 0),
    subtotal_tarifa_cero NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    subtotal_tarifa_diferenciada NUMERIC(10, 2) NOT NULL CHECK (subtotal_tarifa_diferenciada >= 0),
    tarifa_iva_porcentaje NUMERIC(5, 2) NOT NULL CHECK (tarifa_iva_porcentaje IN (15.00, 8.00, 0.00)),
    total_iva NUMERIC(10, 2) NOT NULL CHECK (total_iva >= 0),
    total_propina_servicio_10 NUMERIC(10, 2) NOT NULL DEFAULT 0.00, -- 10% Propina / Servicio Turístico
    tasa_pernoctacion_municipal NUMERIC(10, 2) NOT NULL DEFAULT 0.00, -- Tasa GAD Manta
    importe_total NUMERIC(10, 2) NOT NULL CHECK (importe_total >= 0),
    
    -- Forma de Pago según Catálogo SRI
    forma_pago_sri_codigo CHAR(2) NOT NULL DEFAULT '19', -- '19': Tarjeta de Crédito, '20': Otros con Sist. Financiero
    plazo_dias INT NOT NULL DEFAULT 0,
    
    -- Trazabilidad y Archivos Digitales
    estado_sri VARCHAR(30) NOT NULL DEFAULT 'PENDIENTE_ENVIO'
        CHECK (estado_sri IN ('PENDIENTE_ENVIO', 'FIRMADA', 'ENVIADA', 'AUTORIZADA', 'NO_AUTORIZADA', 'DEVUELTA', 'ANULADA')),
    mensajes_error_sri TEXT,
    xml_firmado_almacenado TEXT,
    ride_pdf_url TEXT,
    generado_por_usuario_id UUID REFERENCES usuario(id_usuario),
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_factura_sri_hotel ON factura_electronica_sri(id_hotel);
CREATE INDEX idx_factura_sri_reserva ON factura_electronica_sri(id_reserva);
CREATE INDEX idx_factura_sri_clave ON factura_electronica_sri(clave_acceso_sri);
CREATE INDEX idx_factura_sri_estado ON factura_electronica_sri(estado_sri);

-- Detalle de Líneas de la Factura Electrónica SRI
CREATE TABLE factura_detalle_item (
    id_factura_detalle UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    id_factura UUID NOT NULL REFERENCES factura_electronica_sri(id_factura) ON DELETE CASCADE,
    codigo_principal VARCHAR(30) NOT NULL, -- Código de servicio, ej: 'HAB-MAT-01', 'TRASL-MEC'
    descripcion VARCHAR(300) NOT NULL,
    cantidad NUMERIC(8, 2) NOT NULL DEFAULT 1.00 CHECK (cantidad > 0),
    precio_unitario NUMERIC(10, 2) NOT NULL CHECK (precio_unitario >= 0),
    descuento NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    precio_total_sin_impuestos NUMERIC(10, 2) NOT NULL,
    aplica_iva BOOLEAN NOT NULL DEFAULT TRUE,
    tarifa_iva NUMERIC(5, 2) NOT NULL DEFAULT 15.00
);

-- ==============================================================================
-- 8. MÓDULO DE AUDITORÍA, SEGURIDAD Y CUMPLIMIENTO LOPDP
-- ==============================================================================

CREATE TABLE bitacora_auditoria (
    id_auditoria BIGSERIAL PRIMARY KEY,
    id_usuario UUID REFERENCES usuario(id_usuario) ON DELETE SET NULL,
    id_hotel VARCHAR(60) REFERENCES hotel(id_hotel) ON DELETE SET NULL,
    evento VARCHAR(80) NOT NULL,       -- 'LOGIN', 'ALTA_HOTEL', 'EDICION_DATOS_FISCALES', 'REDENCION_VCC_POS', 'EMISION_FACTURA_SRI'
    modulo VARCHAR(50) NOT NULL,       -- 'SEGURIDAD', 'HOTELES', 'TARIFAS', 'VCC_B2B', 'SRI_FACTURACION'
    tabla_afectada VARCHAR(60) NOT NULL,
    id_registro_afectado VARCHAR(100) NOT NULL,
    datos_previos JSONB,
    datos_nuevos JSONB,
    ip_cliente INET NOT NULL,
    user_agent TEXT,
    fecha_evento TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_auditoria_hotel ON bitacora_auditoria(id_hotel);
CREATE INDEX idx_auditoria_usuario ON bitacora_auditoria(id_usuario);
CREATE INDEX idx_auditoria_fecha ON bitacora_auditoria(fecha_evento);

-- ==============================================================================
-- 9. VISTAS ANALÍTICAS Y BUSINESS INTELLIGENCE (DATA ANALYTICS)
-- ==============================================================================

-- 9.1 Vista de KPIs Hoteleros: Ocupación, ADR, RevPAR y Estancia Media (ALOS)
CREATE OR REPLACE VIEW vista_analitica_kpis_hotel AS
SELECT 
    h.id_hotel,
    h.nombre_comercial,
    p.nombre AS parroquia,
    DATE_TRUNC('month', r.fecha_check_in)::DATE AS mes,
    COUNT(r.id_reserva) AS total_reservas_confirmadas,
    SUM(r.noches) AS total_noches_cuarto_vendidas,
    SUM(r.total_reserva) AS ingresos_brutos_usd,
    SUM(r.subtotal_hospedaje) AS ingresos_hospedaje_usd,
    SUM(r.comision_ota_monto) AS comision_alojamanta_usd,
    SUM(r.monto_neto_hotel) AS liquidado_neto_hotel_usd,
    -- ADR (Average Daily Rate): Tarifa promedio diaria por noche vendida
    ROUND(
        (SUM(r.subtotal_hospedaje) / NULLIF(SUM(r.noches), 0))::numeric, 2
    ) AS adr_promedio_diario_usd,
    -- ALOS (Average Length of Stay): Promedio de noches por estancia
    ROUND(
        AVG(r.noches)::numeric, 2
    ) AS alos_estancia_promedio_noches,
    -- Lead Time Promedio: Días de anticipación con que reserva el turista
    ROUND(
        AVG(r.dias_anticipacion_lead_time)::numeric, 1
    ) AS lead_time_promedio_dias,
    -- Facturación promedio por reserva
    ROUND(
        AVG(r.total_reserva)::numeric, 2
    ) AS ticket_promedio_reserva_usd
FROM hotel h
JOIN parroquia_manta p ON h.id_parroquia = p.id_parroquia
JOIN reserva r ON h.id_hotel = r.id_hotel
WHERE r.estado_reserva IN ('CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA')
GROUP BY h.id_hotel, h.nombre_comercial, p.nombre, DATE_TRUNC('month', r.fecha_check_in);

-- 9.2 Vista Demográfica: Procedencia de Huéspedes y Segmentación Turística en Manta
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

-- 9.3 Vista de Rendimiento por Parroquia del Cantón Manta
CREATE OR REPLACE VIEW vista_analitica_demanda_parroquias_manta AS
SELECT 
    p.nombre AS parroquia,
    p.tipo_zona,
    COUNT(DISTINCT h.id_hotel) AS cantidad_hoteles_activos,
    COUNT(r.id_reserva) AS total_reservas_captadas,
    SUM(r.noches) AS total_noches_ocupadas,
    SUM(r.total_reserva) AS volumen_total_ventas_usd,
    ROUND(AVG(r.total_reserva)::numeric, 2) AS ticket_promedio_zona_usd,
    ROUND(AVG(h.distancia_playa_murcielago_km)::numeric, 2) AS distancia_promedio_murcielago_km
FROM parroquia_manta p
LEFT JOIN hotel h ON p.id_parroquia = h.id_parroquia AND h.estado_hotel = 'ACTIVO'
LEFT JOIN reserva r ON h.id_hotel = r.id_hotel AND r.estado_reserva IN ('CONFIRMADA', 'VALIDADA_RECEPCION', 'COMPLETADA')
GROUP BY p.nombre, p.tipo_zona;

-- 9.4 Vista Fiscal y Recaudación SRI / GAD Manta
CREATE OR REPLACE VIEW vista_analitica_recaudacion_fiscal_sri AS
SELECT 
    f.id_hotel,
    h.nombre_comercial,
    h.ruc,
    DATE_TRUNC('month', f.fecha_emision)::DATE AS mes_fiscal,
    COUNT(f.id_factura) AS facturas_emitidas,
    SUM(f.subtotal_sin_impuestos) AS base_imponible_total_usd,
    SUM(CASE WHEN f.tarifa_iva_porcentaje = 15.00 THEN f.total_iva ELSE 0 END) AS iva_15_recaudado_usd,
    SUM(CASE WHEN f.tarifa_iva_porcentaje = 8.00 THEN f.total_iva ELSE 0 END) AS iva_8_feriado_recaudado_usd,
    SUM(f.total_propina_servicio_10) AS total_servicio_10_empleados_usd,
    SUM(f.tasa_pernoctacion_municipal) AS total_tasa_gad_manta_recaudada_usd,
    SUM(f.importe_total) AS total_facturado_autorizado_sri_usd
FROM factura_electronica_sri f
JOIN hotel h ON f.id_hotel = h.id_hotel
WHERE f.estado_sri = 'AUTORIZADA'
GROUP BY f.id_hotel, h.nombre_comercial, h.ruc, DATE_TRUNC('month', f.fecha_emision);

-- 9.5 Vista de Conciliación y Liquidación B2B de Tarjetas Virtuales (VCC)
CREATE OR REPLACE VIEW vista_analitica_conciliacion_vcc AS
SELECT 
    v.id_hotel,
    h.nombre_comercial,
    v.estado_vcc,
    v.red_adquirente_pos,
    COUNT(v.id_vcc) AS total_tarjetas_emitidas,
    SUM(v.monto_autorizado_usd) AS monto_total_autorizado_usd,
    COUNT(CASE WHEN v.redimida_en_pos = TRUE THEN 1 END) AS tarjetas_efectivizadas_pos,
    SUM(CASE WHEN v.redimida_en_pos = TRUE THEN v.monto_autorizado_usd ELSE 0 END) AS monto_total_cobrado_en_pos_usd,
    SUM(CASE WHEN v.redimida_en_pos = FALSE THEN v.monto_autorizado_usd ELSE 0 END) AS saldo_pendiente_cobro_hotel_usd
FROM tarjeta_virtual_vcc v
JOIN hotel h ON v.id_hotel = h.id_hotel
GROUP BY v.id_hotel, h.nombre_comercial, v.estado_vcc, v.red_adquirente_pos;

-- 9.6 Vista de Productividad y Desempeño Operativo por Rol de Usuario
CREATE OR REPLACE VIEW vista_analitica_desempeno_usuarios AS
SELECT 
    u.id_usuario,
    CONCAT(u.nombres, ' ', u.apellidos) AS usuario_nombre,
    u.email,
    r.nombre AS rol_nombre,
    h.nombre_comercial AS hotel_asignado,
    COUNT(DISTINCT res.id_reserva) AS vouchers_validados_en_recepcion,
    COUNT(DISTINCT vcc.id_vcc) AS cobros_vcc_efectivizados_pos,
    COUNT(DISTINCT fact.id_factura) AS facturas_sri_generadas,
    COUNT(DISTINCT b.id_auditoria) AS total_operaciones_registradas
FROM usuario u
JOIN rol r ON u.id_rol_predeterminado = r.id_rol
LEFT JOIN usuario_hotel_acceso uha ON u.id_usuario = uha.id_usuario AND uha.activo = TRUE
LEFT JOIN hotel h ON uha.id_hotel = h.id_hotel
LEFT JOIN reserva res ON u.id_usuario = res.validado_por_usuario_id
LEFT JOIN tarjeta_virtual_vcc vcc ON u.id_usuario = vcc.cobrado_por_usuario_id
LEFT JOIN factura_electronica_sri fact ON u.id_usuario = fact.generado_por_usuario_id
LEFT JOIN bitacora_auditoria b ON u.id_usuario = b.id_usuario
GROUP BY u.id_usuario, u.nombres, u.apellidos, u.email, r.nombre, h.nombre_comercial;

-- ==============================================================================
-- 10. DATOS SEMILLA (SEEDS) PARA INICIALIZACIÓN
-- ==============================================================================

-- 10.1 Parroquias Oficiales de Manta
INSERT INTO parroquia_manta (id_parroquia, nombre, tipo_zona, descripcion) VALUES
(1, 'Tarqui', 'URBANA', 'Zona comercial y tradicional pesquera, Playa de Tarqui y Parque del Marisco'),
(2, 'Los Esteros', 'URBANA', 'Sector industrial pesquero y acceso al Aeropuerto Eloy Alfaro (MEC)'),
(3, 'Manta', 'URBANA', 'Centro cívico, casco bancario, Puerto Marítimo y Playa El Murciélago'),
(4, 'Barbasquillo', 'URBANA', 'Distrito hotelero de lujo, corporativo, gastronómico y Mall del Pacífico'),
(5, 'San Mateo', 'RURAL', 'Puerto pesquero artesanal, surf y gastronomía marina tradicional'),
(6, 'Santa Marianita', 'RURAL', 'Playa de olas abiertas, capital ecuatoriana del Kitesurf y ecoturismo'),
(7, 'San Lorenzo', 'RURAL', 'Reserva marina y costera Pacoche, anidación de tortugas marinas y faro');

-- 10.2 Modalidades de Alojamiento
INSERT INTO tipo_alojamiento (id_tipo_alojamiento, denominacion, descripcion) VALUES
('HOTEL', 'Hotel', 'Establecimiento con habitaciones independientes y servicios integrales'),
('HOSTAL', 'Hostal', 'Alojamiento económico con áreas compartidas y habitaciones privadas'),
('HOSTERIA', 'Hostería', 'Alojamiento en entorno campestre o natural con áreas recreativas'),
('APART_HOTEL', 'Apart-Hotel', 'Suites o departamentos amoblados con cocina y servicio de hotel'),
('CABANAS', 'Cabañas', 'Alojamientos rústicos o ecológicos en entornos de playa o naturaleza'),
('RESORT', 'Resort', 'Complejo vacacional integral con piscinas, spa y entretenimiento');

-- 10.3 Categorías por Estrellas
INSERT INTO categoria_hotel (id_categoria, estrellas, denominacion) VALUES
('5_ESTRELLAS', 5, 'Cinco Estrellas (Lujo Superior)'),
('4_ESTRELLAS', 4, 'Cuatro Estrellas (Primera Categoría)'),
('3_ESTRELLAS', 3, 'Tres Estrellas (Turista Superior)'),
('2_ESTRELLAS', 2, 'Dos Estrellas (Turista Estándar)'),
('1_ESTRELLA', 1, 'Una Estrella (Económico Básico)');

-- 10.4 Roles del Sistema
INSERT INTO rol (id_rol, nombre, descripcion, nivel_jerarquia) VALUES
('SUPERADMIN', 'Superadministrador AlojaManta', 'Control global de la plataforma, liquidaciones VCC, auditoría cantonal y alta de hoteles', 1),
('ADMIN_HOTEL', 'Gerente / Administrador de Hotel', 'Administración general del establecimiento, datos fiscales SRI, cuentas bancarias y personal', 2),
('REVENUE_MANAGER', 'Revenue & Pricing Manager', 'Gestión de tarifas, cupos web diarios, temporadas, promociones y analítica ADR/RevPAR', 3),
('RECEPCIONISTA', 'Recepcionista Front Desk', 'Operación de mostrador, validación de vouchers, cobro en POS con VCC y facturación SRI', 4),
('AUDITOR_CONTABLE', 'Auditor / Contador del Hotel', 'Conciliación de pagos, libros de ventas SRI, archivo XML/RIDE y reportes fiscales', 4),
('HUESPED', 'Huésped / Cliente Web', 'Consulta de alojamientos, reserva web, visualización de vouchers y descarga de facturas', 5);

-- 10.5 Catálogo de Permisos
INSERT INTO permiso (id_permiso, modulo, descripcion) VALUES
('hoteles:crear', 'HOTELES', 'Registrar un nuevo hotel en el catastro de AlojaManta'),
('hoteles:editar_fiscal', 'HOTELES', 'Modificar RUC, firma electrónica y datos de facturación SRI del hotel'),
('tarifas:ajustar_cupos', 'TARIFAS', 'Modificar inventario diario y activar parada de ventas (Stop Sell)'),
('tarifas:gestionar_precios', 'TARIFAS', 'Crear temporadas y modificar tarifas base'),
('vcc:ver_datos_sensibles', 'VCC_B2B', 'Visualizar número completo y CVV de la tarjeta virtual para cobro POS'),
('vcc:redimir_en_pos', 'VCC_B2B', 'Registrar código de autorización de la redención POS Datafast/Medianet'),
('facturacion:emitir_sri', 'FACTURACION_SRI', 'Generar y autorizar comprobantes electrónicos ante el SRI'),
('facturacion:anular', 'FACTURACION_SRI', 'Anular facturas electrónicas y emitir notas de crédito'),
('reservas:validar_voucher', 'RESERVAS', 'Verificar código de confirmación QR del huésped a la llegada'),
('analitica:ver_kpis', 'ANALITICA', 'Visualizar dashboards de ADR, RevPAR, ocupación y demografía'),
('usuarios:gestionar', 'USUARIOS', 'Crear y asignar roles y permisos a operadores');

-- 10.6 Asignación de Permisos por Rol
-- Superadmin: Todos los permisos
INSERT INTO rol_permiso (id_rol, id_permiso)
SELECT 'SUPERADMIN', id_permiso FROM permiso;

-- Admin Hotel: Gestión integral de su hotel
INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('ADMIN_HOTEL', 'hoteles:editar_fiscal'),
('ADMIN_HOTEL', 'tarifas:ajustar_cupos'),
('ADMIN_HOTEL', 'tarifas:gestionar_precios'),
('ADMIN_HOTEL', 'vcc:ver_datos_sensibles'),
('ADMIN_HOTEL', 'vcc:redimir_en_pos'),
('ADMIN_HOTEL', 'facturacion:emitir_sri'),
('ADMIN_HOTEL', 'reservas:validar_voucher'),
('ADMIN_HOTEL', 'analitica:ver_kpis'),
('ADMIN_HOTEL', 'usuarios:gestionar');

-- Revenue Manager: Tarifas, inventario y métricas de mercado
INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('REVENUE_MANAGER', 'tarifas:ajustar_cupos'),
('REVENUE_MANAGER', 'tarifas:gestionar_precios'),
('REVENUE_MANAGER', 'analitica:ver_kpis');

-- Recepcionista: Operativa de mostrador, validación, cobro POS de VCC y factura SRI
INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('RECEPCIONISTA', 'reservas:validar_voucher'),
('RECEPCIONISTA', 'vcc:ver_datos_sensibles'),
('RECEPCIONISTA', 'vcc:redimir_en_pos'),
('RECEPCIONISTA', 'facturacion:emitir_sri');

-- Auditor Contable: Facturación y analítica contable
INSERT INTO rol_permiso (id_rol, id_permiso) VALUES
('AUDITOR_CONTABLE', 'facturacion:emitir_sri'),
('AUDITOR_CONTABLE', 'analitica:ver_kpis');
