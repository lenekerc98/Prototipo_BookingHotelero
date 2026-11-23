# MANUAL DE USUARIO DEL PROTOTIPO NAVEGABLE — ALOJAMANTA
## Guía Ilustrada de Navegación por Roles (Portal del Huésped, Panel Administrativo y Panel para Hoteles)

---

## 1. Propósito y Alcance del Prototipo Navegable

Este documento constituye el Manual de Usuario del Prototipo Navegable de AlojaManta (Sistema de Reservas Hoteleras y Gestión Operativa del Cantón Manta). Su objetivo es guiar paso a paso a evaluadores, turistas, personal hotelero y administradores en el recorrido interactivo de todas las pantallas implementadas en el prototipo.

IMPORTANTE (Alcance de Prototipo): Al tratarse de un prototipo funcional frontend (React 19 + TypeScript + Vite) diseñado para validar experiencia de usuario, reglas de negocio y flujos operativos antes de la fase de construcción del backend productivo, las reservas, cambios de tarifas, mensajes y altas de hoteles realizadas durante la demostración se almacenan localmente en el navegador (localStorage) y no ejecutan cargos bancarios reales ni envíos a servidores externos.

| Perfil de Prueba en el Prototipo | Correo de Acceso | Contraseña | Módulo que Demuestra |
| :--- | :--- | :--- | :--- |
| Huésped / Turista (Acceso libre) | Navegación pública o registro rápido | Libre (demo) | Portal Público, Mapa de Manta, Checkout, Voucher PDF y Messenger |
| Superadministrador Cantonal | admin@alojamanta.ec | admin123 | Panel Administrativo Global, Catastro de 116 Hoteles, Autocompletado RUC, IVA 15%/8%, Usuarios RBAC y Soporte |
| Administrador de Hotel | direccion@voyagermanta.ec | hotel123 | Panel Operativo para Hoteles (Multi-hotel), Reservas, Recepción, Tarifas y Atención de Inconvenientes |
| Revenue Manager | revenue@voyagermanta.ec | hotel123 | Gestión de Habitaciones, Cupos Diarios, Temporadas y Parada de Ventas (Stop-Sell) |
| Recepcionista Front Desk | recepcion@voyagermanta.ec | recep123 | Bandeja de Reservas, Validación de Vouchers, Cobros en Recepción y Consultas de Huéspedes |
| Auditor / Contador | auditoria@voyagermanta.ec | hotel123 | Consulta de Solo Lectura de Pagos, Conciliaciones, Métricas y Bitácora de Auditoría |

## 2. Cómo Abrir el Prototipo Localmente

Para explorar el prototipo interactivo en cualquier computadora con Node.js 22 LTS instalado:

1. Descomprimir el paquete 3-4-5-7.Codigo_Fuente_Prototipo_AlojaManta.zip y abrir una terminal dentro de la carpeta AlojaManta_Prototipo.

2. Ejecutar npm install (únicamente la primera vez) y luego npm run dev.

3. Abrir el navegador en http://127.0.0.1:8443. El sistema abre directamente en el Portal Público de Huéspedes en modo claro, con conmutador de idioma (ES / EN) y modo visual (Claro / Oscuro) en la parte superior.

## 3. Recorrido del Portal Público — Motor de Reservas (Huéspedes)

### 3.1. Pantalla de Inicio y Buscador Multicriterio

Al ingresar al prototipo, el huésped visualiza la portada con la fotografía de Playa El Murciélago de Manta y la barra de búsqueda unificada. Desde aquí puede seleccionar una zona o punto de interés de Manta (Aeropuerto MEC, Terminal Terrestre, Mall del Pacífico, Playa El Murciélago, Barbasquillo, Tarqui, Los Esteros, Santa Marianita, San Mateo, San Lorenzo o Eloy Alfaro), definir fechas de entrada y salida, indicar el número de huéspedes y activar el filtro rápido «Viajo por trabajo».

![Figura 1. Portada del prototipo navegable AlojaManta con buscador por zonas/fechas, selector de idioma y acceso de usuarios.](screenshots_manual/01_portal_inicio.png)
*Figura 1. Portada del prototipo navegable AlojaManta con buscador por zonas/fechas, selector de idioma y acceso de usuarios.*

### 3.2. Catálogo Oficial de los 116 Alojamientos de Manta y Filtros

Al desplazarse hacia abajo, el prototipo despliega los 116 establecimientos reales del Catastro Turístico de Manta (39 hoteles, 76 hostales y 1 hostería) con dirección real, categoría en estrellas, etiquetas de servicios, distancia a playas/aeropuerto/terminal y tarifa referencial por noche. El visitante puede filtrar por parroquia, estrellas, clasificación, rango de precio, amenidades y ordenar resultados.

![Figura 2. Catálogo navegable con los 116 alojamientos de Manta, barra de filtros laterales y tarjetas con precios directos.](screenshots_manual/02_catalogo_hoteles.png)
*Figura 2. Catálogo navegable con los 116 alojamientos de Manta, barra de filtros laterales y tarjetas con precios directos.*

### 3.3. Mapa Interactivo de Manta por Zonas, Precios y Puntos de Interés

Al hacer clic en el botón «Ver en el mapa», se abre el mapa georreferenciado del cantón Manta. Cada establecimiento aparece como un pin interactivo con su precio desde por noche, junto con marcadores diferenciados para puntos clave de la ciudad (Aeropuerto Internacional Eloy Alfaro, Terminal Terrestre, Mall del Pacífico y playas principales). Al pulsar un pin se previsualiza el alojamiento y se puede abrir su ficha directamente.

![Figura 3. Mapa interactivo del prototipo con pines de precios por alojamiento y puntos de referencia turísticos de Manta.](screenshots_manual/03_mapa_interactivo.png)
*Figura 3. Mapa interactivo del prototipo con pines de precios por alojamiento y puntos de referencia turísticos de Manta.*

### 3.4. Ficha del Alojamiento y Selección de Habitación

Al pulsar «Ver habitaciones» en cualquier establecimiento, se despliega su ficha detallada con descripción, amenidades, datos reales de contacto y ubicación del catastro, y las opciones de habitación disponibles (Matrimonial, Individual, Doble Twin, Triple o King según categoría), mostrando capacidad, metraje, tipo de cama, cupos disponibles y botón «Reservar».

![Figura 4. Ficha detallada del establecimiento con listado de tipos de habitación, cupos disponibles y tarifas por noche.](screenshots_manual/04_ficha_hotel.png)
*Figura 4. Ficha detallada del establecimiento con listado de tipos de habitación, cupos disponibles y tarifas por noche.*

### 3.5. Flujo de Checkout — Paso 1: Datos del Huésped y Desglose Tributario

Al seleccionar una habitación se abre el asistente de reserva en 3 pasos. En el Paso 1 (Datos y Tarifa), el huésped ingresa sus datos de titular (nombre, correo, teléfono, cédula/pasaporte, ciudad de procedencia, motivo de viaje y aceptación LOPDP) visualizando el desglose fiscal transparente: Subtotal, IVA vigente (15 % normal u 8 % si el Superadmin activa feriado turístico), 10 % de Servicio Turístico (solo en hoteles que lo gravan) y la Tasa Municipal de Pernoctación de Manta (US$ 2.50 por noche).

![Figura 5. Paso 1 del asistente de reserva: datos del titular y cálculo transparente de impuestos.](screenshots_manual/05_checkout_reserva.png)
*Figura 5. Paso 1 del asistente de reserva: datos del titular y cálculo transparente de impuestos.*

### 3.6. Flujo de Checkout — Paso 2: Selección de Método de Pago (Simulado)

En el Paso 2 (Pago Seguro), el prototipo permite probar las modalidades de cobro proyectadas para la plataforma: Tarjeta Visa/Mastercard (incluyendo botón rápido «Llenar tarjeta demo»), PayPhone, DeUna (QR Pichincha) y Transferencia Bancaria Directa. Al ser un prototipo navegable, este paso valida los campos en interfaz sin realizar cargos financieros reales.

![Figura 6. Paso 2 del checkout: pasarela simulada del prototipo con Tarjeta, PayPhone, DeUna y Transferencia.](screenshots_manual/05b_pago_seguro.png)
*Figura 6. Paso 2 del checkout: pasarela simulada del prototipo con Tarjeta, PayPhone, DeUna y Transferencia.*

### 3.7. Voucher Oficial de Confirmación e Impresión PDF en 1 Página

Al confirmar el pago de demostración en el prototipo, el sistema emite inmediatamente el Paso 3 (Voucher Oficial) con código único (RES-XXXXX), PIN de seguridad, resumen de estadía, monto total y datos del hotel. El botón «Imprimir / Guardar PDF» utiliza reglas dedicadas (@media print) para generar un documento limpio en 1 sola página listo para presentar en recepción.

![Figura 7. Paso 3 del checkout: Voucher oficial de confirmación generado por el prototipo listo para descarga PDF.](screenshots_manual/06_voucher_confirmacion.png)
*Figura 7. Paso 3 del checkout: Voucher oficial de confirmación generado por el prototipo listo para descarga PDF.*

### 3.8. Centro de Mensajería Flotante del Huésped (Estilo Messenger)

En el portal del huésped se dispone de la ventana flotante de «Mensajes». Este prototipo implementa dos canales claros: (1) Canal de Reserva con el Hotel, habilitado exclusivamente cuando el turista ya tiene una reserva activa, permitiendo enviar consultas normales a Recepción o marcar un «Inconveniente en el hospedaje» (alerta prioritaria al Administrador del Hotel con opción de escalamiento a AlojaManta); y (2) Canal de Soporte AlojaManta para consultas técnicas sobre la plataforma.

![Figura 8. Ventana flotante de mensajería del huésped mostrando el hilo ligado a la reserva y el canal de soporte.](screenshots_manual/07_mensajeria_huesped.png)
*Figura 8. Ventana flotante de mensajería del huésped mostrando el hilo ligado a la reserva y el canal de soporte.*

## 4. Acceso por Roles y Panel Administrativo (Superadministrador)

### 4.1. Inicio de Sesión por Perfil (Huésped vs. Personal de Hotel / Admin)

Al hacer clic en «Iniciar sesión» en la barra superior del portal, el prototipo muestra dos pestañas: «Huésped» y «Personal de Hotel / Admin». Desde la pestaña de personal se pueden probar los 5 roles internos (Superadministrador, Administrador de Hotel, Revenue Manager, Recepcionista y Auditor) utilizando las credenciales de demostración indicadas en la Sección 1.

![Figura 9. Pantalla de autenticación del prototipo con acceso rápido por roles para Personal de Hotel / Administración.](screenshots_manual/08_login_roles.png)
*Figura 9. Pantalla de autenticación del prototipo con acceso rápido por roles para Personal de Hotel / Administración.*

### 4.2. Consola Cantonal del Superadministrador (Catastro, IVA y Barra Fija)

Al iniciar sesión con admin@alojamanta.ec / admin123, se accede al Panel Administrativo global. La barra lateral izquierda permanece fija al alto de la pantalla (mostrando siempre el botón rápido «Ver portal de huéspedes», el menú desplazable, los conmutadores de Idioma/Tema, «Cerrar sesión» y el usuario activo). En la parte superior del panel se encuentra el conmutador global de IVA (15 % normal ↔ 8 % feriado) que actualiza en vivo las cotizaciones del portal, junto con la gestión de los 116 establecimientos, usuarios RBAC, auditoría, reportes y bandeja de soporte/escalamientos.

![Figura 10. Panel Administrativo del Superadministrador con barra lateral fija, conmutador global de IVA 15%/8% y listado de los 116 hoteles.](screenshots_manual/09_panel_superadmin_hoteles.png)
*Figura 10. Panel Administrativo del Superadministrador con barra lateral fija, conmutador global de IVA 15%/8% y listado de los 116 hoteles.*

### 4.3. Registro de Hoteles con Autocompletado Inteligente por RUC (1:N)

Al hacer clic en «+ Añadir Hotel» (o editar un establecimiento), el formulario separa la sección «Datos de la Empresa Propietaria (Facturación por RUC)» de los datos comerciales del establecimiento. Al digitar un RUC de 13 dígitos que ya existe en el catastro (por ejemplo, 0200508570001), el prototipo reconoce automáticamente a la empresa propietaria (Gavilanes Gutierrez Luis Alberto), autocompleta su razón social y muestra el indicador verde confirmando cuántos hoteles ya opera ese mismo RUC.

![Figura 11. Formulario de registro/edición de hotel demostrando la detección automática de empresa propietaria al ingresar un RUC existente.](screenshots_manual/10_modal_hotel_ruc_empresa.png)
*Figura 11. Formulario de registro/edición de hotel demostrando la detección automática de empresa propietaria al ingresar un RUC existente.*

## 5. Panel Operativo para Hoteles (PMS del Establecimiento)

### 5.1. Panel Principal del Hotel y Selector Multi-Hotel

Al iniciar sesión como Administrador de Hotel (direccion@voyagermanta.ec / hotel123), el sistema restringe la vista únicamente a los establecimientos asignados a ese usuario. En la parte superior de la barra lateral izquierda aparece el selector «Mi Hotel» que permite alternar al instante entre los locales a su cargo (por ejemplo, Hotel Voyager Manta, Hostal El Náufrago y Hostal El Náufrago 2) y consultar los indicadores operativos del establecimiento.

![Figura 12. Panel operativo del establecimiento hotelero con selector multi-hotel en la barra lateral e indicadores de gestión.](screenshots_manual/11_panel_hotel_dashboard.png)
*Figura 12. Panel operativo del establecimiento hotelero con selector multi-hotel en la barra lateral e indicadores de gestión.*

### 5.2. Gestión de Reservas, Recepción y Validación de Llegadas

Desde la sección «Reservas» del menú lateral (accesible también para el rol Recepcionista con recepcion@voyagermanta.ec / recep123), el personal del hotel visualiza todas las reservas recibidas desde el portal público en tiempo real. Permite aceptar o rechazar solicitudes, validar la llegada del huésped (Check-in), registrar cobros presenciales o validar comprobantes de transferencia bancaria directa al hotel (sin retención ni tarjeta virtual), anotar el número de comprobante comercial emitido por el hotel y abrir directamente el chat con el huésped.

![Figura 13. Bandeja operativa de reservas del hotel mostrando estados, desglose de cobro y acciones rápidas de recepción.](screenshots_manual/12_panel_hotel_reservas.png)
*Figura 13. Bandeja operativa de reservas del hotel mostrando estados, desglose de cobro y acciones rápidas de recepción.*

### 5.3. Bandeja de Mensajes del Hotel y Escalamiento

En la sección «Mensajes y Soporte» del panel hotelero se concentran todas las conversaciones con huéspedes que poseen reserva y los tickets hacia Soporte AlojaManta. Los hilos marcados con inconveniente en el hospedaje aparecen resaltados con etiqueta prioritaria para atención inmediata del Administrador del Hotel, registrando el nombre y rol de cada operador que responde para asegurar continuidad entre cambios de turno.

![Figura 14. Bandeja de mensajería y soporte del panel hotelero con clasificación por estado y respuesta directa al huésped.](screenshots_manual/13_panel_hotel_mensajes.png)
*Figura 14. Bandeja de mensajería y soporte del panel hotelero con clasificación por estado y respuesta directa al huésped.*

## 6. Consideraciones Finales del Prototipo

• Persistencia local de demostración: Todas las acciones ejecutadas durante una sesión de evaluación (nuevas reservas, cambios de estado, mensajes enviados, altas/ediciones de hoteles o cambios de IVA 8%/15%) se conservan en el almacenamiento local del navegador (localStorage) para permitir probar flujos completos de extremo a extremo entre el Portal del Huésped, el Panel del Hotel y el Panel del Superadministrador.

• Reinicio de datos de prueba: Para restablecer el prototipo a su estado inicial limpio en cualquier momento, basta con limpiar los datos del sitio (localStorage) desde las herramientas del navegador o utilizar el botón de restauración del catálogo en el panel de Superadministrador.

• Idioma y Accesibilidad Visual: Tanto el Portal Público como los Paneles Administrativos soportan cambio instantáneo entre Español (ES) e Inglés (EN) y alternancia entre Modo Claro y Modo Oscuro.

