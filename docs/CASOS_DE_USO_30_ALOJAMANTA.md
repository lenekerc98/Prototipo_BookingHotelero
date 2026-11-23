# CASOS DE USO DEL SISTEMA — ALOJAMANTA (`CU-01` a `CU-30`)
## Lista Resumen y 30 Fichas Detalladas en Formato `FRPB-DAS` (100 % Alineadas a `RF-01`–`RF-30`, sin QR ni Habitaciones Físicas)

---

## 1. LISTA DE CASOS DE USO (`CU-01` a `CU-30`)

| Identificador | Nombre del Caso de Uso | RF Asociado | Actores | Complejidad | Prioridad |
| :-: | :--- | :-: | :--- | :-: | :-: |
| **CU-01** | Búsqueda dinámica y cotización de alojamientos por zona, fechas y aforo | `RF-01` | Huésped / Turista | Media | Alta |
| **CU-02** | Consulta comparativa de disponibilidad y tipos de habitación | `RF-02` | Huésped / Turista | Baja | Alta |
| **CU-03** | Cálculo y desglose tributario adaptativo en tiempo real | `RF-03` | Huésped / Turista · Sistema | Media | Alta |
| **CU-04** | Autenticación por correo/contraseña, Guest Checkout y Consentimiento LOPDP | `RF-04` | Huésped / Turista | Media | Alta |
| **CU-05** | Selección de planes tarifarios comerciales | `RF-05` | Huésped / Turista | Baja | Media |
| **CU-06** | Visualización de ficha técnica y galería multimedia del alojamiento | `RF-06` | Huésped / Turista | Baja | Media |
| **CU-07** | Selección de servicios complementarios de alojamiento (Extras) | `RF-07` | Huésped / Turista | Baja | Media |
| **CU-08** | Exploración en mapa interactivo cantonal y puntos de interés de Manta | `RF-08` | Huésped / Turista | Media | Alta |
| **CU-09** | Registro y consulta de comentarios y calificaciones verificadas | `RF-09` | Huésped / Turista · Admin Hotel | Baja | Media |
| **CU-10** | Emisión de Voucher Oficial de Reserva PDF en 1 Página (RES-XXXXX + PIN) | `RF-10` | Huésped / Turista · Sistema | Media | Alta |
| **CU-11** | Gestión de bandeja operativa de reservas en tiempo real para el hotel | `RF-11` | Admin Hotel · Recepcionista · Auditor | Media | Alta |
| **CU-12** | Confirmación o rechazo ágil de solicitudes de reserva en panel hotelero | `RF-12` | Admin Hotel · Recepcionista | Media | Alta |
| **CU-13** | Validación de llegada (Check-in) y registro de comprobante en recepción | `RF-13` | Recepcionista · Admin Hotel | Media | Alta |
| **CU-14** | Gestión normalizada de Empresas Propietarias por RUC (1:N hacia Hoteles) | `RF-14` | Superadministrador | Media | Alta |
| **CU-15** | Cobro seguro mediante pasarela externa y verificación de transferencias | `RF-15` | Huésped / Turista · Recepcionista | Alta | Alta |
| **CU-16** | Esquemas comerciales B2B y liquidación financiera al hotel (Convenio, Comisión, Mensualidad y VCC) | `RF-16` | Superadministrador · Admin Hotel · Recepcionista · Auditor | Alta | Alta |
| **CU-17** | Consulta y búsqueda en el directorio de huéspedes del hotel | `RF-17` | Admin Hotel · Recepcionista | Baja | Media |
| **CU-18** | Control dinámico de cupos web diarios y parada de ventas (Stop-Sell) | `RF-18` | Admin Hotel · Revenue Manager | Media | Alta |
| **CU-19** | Administración de tarifas base por tipo de habitación | `RF-19` | Admin Hotel · Revenue Manager | Media | Alta |
| **CU-20** | Configuración de temporadas y multiplicadores tarifarios | `RF-20` | Admin Hotel · Revenue Manager | Media | Media |
| **CU-21** | Conmutador global de IVA 15 % / 8 % para feriados turísticos | `RF-21` | Superadministrador | Baja | Alta |
| **CU-22** | Procesamiento de pagos digitales con tarjetas locales e internacionales | `RF-22` | Huésped / Turista · Sistema | Alta | Alta |
| **CU-23** | Registro y validación de transferencias bancarias y billeteras locales | `RF-23` | Huésped / Turista · Recepcionista · Admin Hotel | Media | Alta |
| **CU-24** | Conciliación automática de reservas vía webhooks firmados e idempotentes | `RF-24` | Sistema (Pasarela Externa → Backend Python) | Alta | Alta |
| **CU-25** | Configuración independiente de la Tasa de Servicio Turístico del 10 % por hotel | `RF-25` | Superadministrador · Admin Hotel | Baja | Alta |
| **CU-26** | CRUD integral de hoteles y catastro oficial de Manta (116 establecimientos) | `RF-26` | Superadministrador · Admin Hotel | Alta | Alta |
| **CU-27** | Gestión de catálogos maestros (Modalidades, Categorías y Parroquias) | `RF-27` | Superadministrador | Baja | Media |
| **CU-28** | Administración de usuarios, roles RBAC y acceso multi-hotel | `RF-28` | Superadministrador · Admin Hotel | Media | Alta |
| **CU-29** | CRUD de Tipos de Habitación, Tarifas Base y Cupos Web Diarios | `RF-29` | Admin Hotel · Revenue Manager | Media | Alta |
| **CU-30** | Centro de Mensajería Interna en Dos Canales, Escalamiento y Analítica BI Cantonal | `RF-30` | Huésped · Recepcionista · Admin Hotel · Superadministrador · Auditor | Alta | Alta |

---

## 2. DESCRIPCIÓN DETALLADA DE LOS 30 CASOS DE USO

### CU-01 — Búsqueda dinámica y cotización de alojamientos por zona, fechas y aforo
- **Requerimiento Funcional Asociado:** `RF-01` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-02, CU-03, CU-08
- **Descripción:** El huésped selecciona zona o punto de interés de Manta, fechas de entrada/salida, número de adultos/niños y opcionalmente el filtro «Viajo por trabajo» para consultar establecimientos disponibles y sus tarifas calculadas.
- **Notas / Reglas de Negocio:** La fecha de salida debe ser estrictamente posterior a la fecha de entrada y el aforo mayor a cero.
- **Criterios de Aceptación:** El sistema lista únicamente establecimientos activos con cupos disponibles en cupo_diario_habitacion y recalcula la cotización en menos de 1 segundo.
- **ES-01.1 (Flujo Principal):** Flujo principal exitoso: el huésped ingresa fechas válidas (2 noches, 2 adultos) y recibe el listado filtrado de alojamientos disponibles con tarifa por noche.
- **ES-01.2 (Flujo Alterno):** Flujo alterno: el huésped activa filtros adicionales (parroquia, estrellas, «Viajo por trabajo» o rango de precio) y el catálogo se refina instantáneamente.
- **ES-01.3 (Excepción):** Excepción controlada: si el rango de fechas es inválido o no existen cupos disponibles, el sistema muestra aviso claro y sugiere fechas o sectores alternativos.
- **Riesgos:** Alta latencia en consultas simultáneas durante feriados si no se aplican índices sobre parroquia y cupos.

### CU-02 — Consulta comparativa de disponibilidad y tipos de habitación
- **Requerimiento Funcional Asociado:** `RF-02` | **Complejidad:** Baja | **Prioridad:** Alta
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-01, CU-05, CU-06
- **Descripción:** El huésped visualiza las categorías comerciales disponibles dentro de un establecimiento seleccionado, comparando capacidad, metraje, tipo de cama, cupos web restantes y precio por estadía.
- **Notas / Reglas de Negocio:** Solo se muestran registros activos de tipo_habitacion con cupo disponible y sin parada de ventas (Stop-Sell).
- **Criterios de Aceptación:** Cada categoría muestra información completa y habilita la selección directa hacia el flujo de checkout.
- **ES-02.1 (Flujo Principal):** Flujo principal exitoso: el usuario revisa 3 tipos de habitación del hotel y selecciona la opción Matrimonial Queen para reservar.
- **ES-02.2 (Flujo Alterno):** Flujo alterno: el huésped cambia el número de huéspedes y el sistema ajusta las opciones compatibles con el nuevo aforo.
- **ES-02.3 (Excepción):** Excepción controlada: si una categoría alcanza cupo cero o tiene Stop-Sell activo, aparece deshabilitada como «Agotada para estas fechas».
- **Riesgos:** Desincronización visual de cupos si otro usuario reserva el último cupo al mismo instante (mitigado por bloqueo ACID).

### CU-03 — Cálculo y desglose tributario adaptativo en tiempo real
- **Requerimiento Funcional Asociado:** `RF-03` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Huésped / Turista · Sistema | **Casos de Uso Asociados:** CU-01, CU-21, CU-25
- **Descripción:** El sistema calcula y presenta de forma desglosada el Subtotal Neto, el IVA vigente (15 % ordinario u 8 % en feriado decretado), el Servicio Turístico del 10 % (si aplica al hotel) y la Tasa Municipal de Pernoctación GAD Manta (USD 2.50 por noche).
- **Notas / Reglas de Negocio:** La tasa municipal de USD 2.50/noche es fija y exenta de base de IVA y comisión de plataforma.
- **Criterios de Aceptación:** Los totales calculados en servidor coinciden exactamente con el desglose mostrado en el checkout y en el Voucher PDF.
- **ES-03.1 (Flujo Principal):** Flujo principal exitoso: para un hotel con servicio activo en fecha ordinaria, se calcula Subtotal + 15 % IVA + 10 % Servicio + USD 2.50/noche.
- **ES-03.2 (Flujo Alterno):** Flujo alterno: para un hostal exento del 10 % o durante un feriado turístico activo, el motor aplica automáticamente 0 % de servicio y/o 8 % de IVA.
- **ES-03.3 (Excepción):** Excepción controlada: ante un intento de alterar precios desde el cliente, el backend Python recalcula y prevalece el importe oficial de servidor.
- **Riesgos:** Error de redondeo decimal si no se emplea precisión exacta NUMERIC(10,2).

### CU-04 — Autenticación por correo/contraseña, Guest Checkout y Consentimiento LOPDP
- **Requerimiento Funcional Asociado:** `RF-04` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-01, CU-10
- **Descripción:** El huésped inicia sesión o se registra con correo y contraseña, o continúa en modalidad Guest Checkout (invitado), aceptando obligatoriamente la cláusula de tratamiento de datos personales (LOPDP).
- **Notas / Reglas de Negocio:** No requiere autenticación OAuth de terceros; la aceptación LOPDP es requisito indispensable antes de guardar la reserva.
- **Criterios de Aceptación:** El registro queda persistido en la tabla huesped con fecha/hora de consentimiento LOPDP y credenciales cifradas (Argon2id) en usuarios registrados.
- **ES-04.1 (Flujo Principal):** Flujo principal exitoso: el huésped inicia sesión con su correo y contraseña o completa sus datos en Guest Checkout aceptando LOPDP.
- **ES-04.2 (Flujo Alterno):** Flujo alterno: un usuario nuevo crea su cuenta en el modal de acceso para consultar luego todas sus reservas y mensajes en «Mi cuenta».
- **ES-04.3 (Excepción):** Excepción controlada: si omite marcar el consentimiento LOPDP o ingresa clave incorrecta, el sistema bloquea el avance e informa el error.
- **Riesgos:** Intentos de acceso por fuerza bruta (mitigados mediante rate-limiting y bloqueo temporal de cuenta).

### CU-05 — Selección de planes tarifarios comerciales
- **Requerimiento Funcional Asociado:** `RF-05` | **Complejidad:** Baja | **Prioridad:** Media
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-02, CU-03, CU-20
- **Descripción:** El huésped elige el plan comercial disponible para la habitación (Tarifa Flexible con cancelación gratuita, Tarifa No Reembolsable -10 % o Plan Desayuno Incluido +12 %) antes de confirmar su reserva.
- **Notas / Reglas de Negocio:** Los planes se consultan desde plan_tarifa configurados por cada establecimiento.
- **Criterios de Aceptación:** Al cambiar de plan comercial, el total a pagar y las condiciones de cancelación se actualizan inmediatamente.
- **ES-05.1 (Flujo Principal):** Flujo principal exitoso: el huésped selecciona «Plan Desayuno Incluido (+12 %)» y el desglose refleja la tarifa ajustada.
- **ES-05.2 (Flujo Alterno):** Flujo alterno: el huésped cambia a «Tarifa No Reembolsable (-10 %)» y el sistema muestra el aviso de restricción de cancelación.
- **ES-05.3 (Excepción):** Excepción controlada: si un plan fue desactivado por el hotel, deja de ofrecerse en la selección.
- **Riesgos:** Confusión del huésped si no se muestran claramente las políticas de reembolso del plan seleccionado.

### CU-06 — Visualización de ficha técnica y galería multimedia del alojamiento
- **Requerimiento Funcional Asociado:** `RF-06` | **Complejidad:** Baja | **Prioridad:** Media
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-02, CU-08, CU-09
- **Descripción:** El huésped abre la ficha completa de un establecimiento para inspeccionar fotografías, descripción, dirección real y referencia del catastro, amenidades, calificaciones y habitaciones disponibles.
- **Notas / Reglas de Negocio:** Los datos de dirección, referencia y contacto corresponden al catastro real de Manta 2025–2026 (sin datos ficticios).
- **Criterios de Aceptación:** La ficha carga fotografías, ubicación, amenidades y listado de habitaciones sin errores de maquetación en móvil ni escritorio.
- **ES-06.1 (Flujo Principal):** Flujo principal exitoso: el turista hace clic en «Ver habitaciones» y revisa galería, servicios y ofertas del hotel.
- **ES-06.2 (Flujo Alterno):** Flujo alterno: el usuario alterna el idioma (ES/EN) o el tema (Claro/Oscuro) manteniendo la legibilidad completa de la ficha.
- **ES-06.3 (Excepción):** Excepción controlada: si un hotel nuevo del catastro 2026 no tiene teléfono o dirección detallada publicada, se indica «No registrado en catastro» sin mostrar datos inventados.
- **Riesgos:** Imágenes pesadas que ralenticen la carga móvil (mitigado mediante compresión y Supabase Storage/CDN).

### CU-07 — Selección de servicios complementarios de alojamiento (Extras)
- **Requerimiento Funcional Asociado:** `RF-07` | **Complejidad:** Baja | **Prioridad:** Media
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-03, CU-10
- **Descripción:** Durante el proceso de reserva, el huésped puede añadir servicios complementarios propios del alojamiento (traslado aeropuerto MEC, desayuno adicional o parqueadero) registrados en reserva_servicio_adicional.
- **Notas / Reglas de Negocio:** No incluye comercialización de tours externos; únicamente extras directos de la estadía.
- **Criterios de Aceptación:** Cada extra seleccionado se suma al subtotal de la reserva y aparece detallado en el Voucher Oficial.
- **ES-07.1 (Flujo Principal):** Flujo principal exitoso: el huésped añade traslado aeropuerto y el resumen incorpora el cargo adicional al total.
- **ES-07.2 (Flujo Alterno):** Flujo alterno: el huésped desmarca un extra antes de pagar y el total se recalcula de inmediato.
- **ES-07.3 (Excepción):** Excepción controlada: si un hotel ofrece un servicio como cortesía (es_cortesia = TRUE), el sistema lo muestra con costo USD 0.00.
- **Riesgos:** Descuadre en el total si un extra no se registra en reserva_servicio_adicional.

### CU-08 — Exploración en mapa interactivo cantonal y puntos de interés de Manta
- **Requerimiento Funcional Asociado:** `RF-08` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Huésped / Turista | **Casos de Uso Asociados:** CU-01, CU-06
- **Descripción:** El huésped abre el mapa interactivo de Manta (Leaflet) para visualizar los alojamientos con pines de precio, filtrar por las 7 parroquias y revisar distancias a Playa El Murciélago, Mall del Pacífico, Aeropuerto MEC y Terminal Terrestre.
- **Notas / Reglas de Negocio:** Soporta vista dividida (mapa + listado), solo mapa, vista callejero y vista satélite HD.
- **Criterios de Aceptación:** Los pines muestran el precio correcto y al seleccionarlos permiten abrir directamente la ficha del hotel.
- **ES-08.1 (Flujo Principal):** Flujo principal exitoso: el usuario pulsa «Ver en el mapa», filtra por «Barbasquillo» y selecciona un pin de precio para abrir la ficha del alojamiento.
- **ES-08.2 (Flujo Alterno):** Flujo alterno: el usuario cambia a vista «Satélite HD» o filtra por rango de precio («Hasta $25», «$26 – $50», «Más de $50»).
- **ES-08.3 (Excepción):** Excepción controlada: si los mosaicos cartográficos tardan por baja conectividad, el panel lateral de listado continúa completamente operable.
- **Riesgos:** Interrupción temporal del proveedor externo de mapas base.

### CU-09 — Registro y consulta de comentarios y calificaciones verificadas
- **Requerimiento Funcional Asociado:** `RF-09` | **Complejidad:** Baja | **Prioridad:** Media
- **Actores:** Huésped / Turista · Admin Hotel | **Casos de Uso Asociados:** CU-06, CU-13
- **Descripción:** Los huéspedes con estadía completada pueden emitir una calificación y comentario verificado (comentario_calificacion), y el Administrador del Hotel puede publicar una respuesta oficial.
- **Notas / Reglas de Negocio:** Se restringe la publicación únicamente a reservas finalizadas para evitar reseñas falsas.
- **Criterios de Aceptación:** El promedio del hotel se actualiza automáticamente y la reseña se visualiza en su ficha pública.
- **ES-09.1 (Flujo Principal):** Flujo principal exitoso: un huésped que completó su estancia califica limpieza, ubicación y servicio, y publica su comentario.
- **ES-09.2 (Flujo Alterno):** Flujo alterno: el Administrador del Hotel redacta una respuesta oficial que queda visible debajo del comentario.
- **ES-09.3 (Excepción):** Excepción controlada: si un usuario sin reserva completada intenta calificar o ya calificó esa reserva, el sistema deniega la duplicación.
- **Riesgos:** Publicación de contenido ofensivo (mitigado con moderación administrativa y verificación de reserva).

### CU-10 — Emisión de Voucher Oficial de Reserva PDF en 1 Página (RES-XXXXX + PIN)
- **Requerimiento Funcional Asociado:** `RF-10` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Huésped / Turista · Sistema | **Casos de Uso Asociados:** CU-03, CU-04, CU-13
- **Descripción:** Al confirmarse una reserva, el sistema genera inmediatamente el Voucher Oficial descargable/imprimible en PDF optimizado en una sola página (@media print) con código único RES-XXXXX, PIN de seguridad, resumen de estadía y desglose tributario.
- **Notas / Reglas de Negocio:** No se generan códigos QR ni facturas SRI desde AlojaManta; el voucher indica explícitamente que la factura comercial la entrega el hotel directamente.
- **Criterios de Aceptación:** El voucher se genera en menos de 2 segundos y al imprimir/guardar como PDF ajusta limpiamente en 1 sola hoja.
- **ES-10.1 (Flujo Principal):** Flujo principal exitoso: tras confirmar la reserva, se despliega el voucher RES-XXXXX con PIN y el botón «Descargar Voucher PDF».
- **ES-10.2 (Flujo Alterno):** Flujo alterno: el huésped accede posteriormente a «Mis reservas» para reimprimir su voucher o abrir el chat con el hotel.
- **ES-10.3 (Excepción):** Excepción controlada: si la reserva está pendiente de validación de transferencia, el voucher indica claramente el estado pendiente hasta ser aprobado.
- **Riesgos:** Desconfiguración de márgenes en navegadores antiguos si se omiten las reglas @media print.

### CU-11 — Gestión de bandeja operativa de reservas en tiempo real para el hotel
- **Requerimiento Funcional Asociado:** `RF-11` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Admin Hotel · Recepcionista · Auditor | **Casos de Uso Asociados:** CU-12, CU-13, CU-30
- **Descripción:** El personal autorizado del hotel consulta todas las reservas de su establecimiento clasificadas por estado (Pendiente de pago, Pendiente de validación, Confirmada, En estancia, Finalizada, Cancelada y No-Show).
- **Notas / Reglas de Negocio:** El listado respeta el aislamiento multi-hotel (usuario_hotel_acceso y RLS por id_hotel); el rol Auditor solo puede consultar en modo lectura.
- **Criterios de Aceptación:** Las reservas nuevas creadas desde el portal público aparecen en la bandeja del hotel correspondiente con sus filtros operativos.
- **ES-11.1 (Flujo Principal):** Flujo principal exitoso: recepción abre «Bandeja de reservas», filtra las llegadas de hoy y revisa el estado de pago de cada reserva.
- **ES-11.2 (Flujo Alterno):** Flujo alterno: un Administrador con varios hoteles a cargo cambia de propiedad en el selector «Mi Hotel» y la bandeja actualiza al instante.
- **ES-11.3 (Excepción):** Excepción controlada: si un usuario intenta acceder a reservas de un hotel no asignado, el backend devuelve 403 Forbidden.
- **Riesgos:** Retraso de actualización si se pierde conectividad (mitigado con recarga automática y estado persistente).

### CU-12 — Confirmación o rechazo ágil de solicitudes de reserva en panel hotelero
- **Requerimiento Funcional Asociado:** `RF-12` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Admin Hotel · Recepcionista | **Casos de Uso Asociados:** CU-11, CU-18
- **Descripción:** El operador del hotel revisa el detalle de una reserva entrante o pendiente de validación y ejecuta su aceptación o rechazo justificado.
- **Notas / Reglas de Negocio:** El rechazo o cancelación devuelve automáticamente el cupo descontado a cupo_diario_habitacion y pasa el chat de reserva a solo lectura.
- **Criterios de Aceptación:** El cambio de estado queda registrado en reserva y en bitacora_auditoria indicando el usuario responsable.
- **ES-12.1 (Flujo Principal):** Flujo principal exitoso: recepción verifica la solicitud y pulsa «Confirmar», actualizando el estado a CONFIRMADA.
- **ES-12.2 (Flujo Alterno):** Flujo alterno: el hotel rechaza una transferencia no acreditada ingresando el motivo, liberando el cupo para otros huéspedes.
- **ES-12.3 (Excepción):** Excepción controlada: si la reserva ya venció por plazo de atención, el sistema impide confirmarla manualmente sin revalidar cupo.
- **Riesgos:** Doble clic accidental en acciones de aprobación (mitigado con bloqueo de botón e idempotencia).

### CU-13 — Validación de llegada (Check-in) y registro de comprobante en recepción
- **Requerimiento Funcional Asociado:** `RF-13` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Recepcionista · Admin Hotel | **Casos de Uso Asociados:** CU-10, CU-11, CU-16
- **Descripción:** A la llegada presencial del huésped, recepción valida el código RES-XXXXX y el PIN de seguridad del voucher, registra el cobro presencial o VCC si corresponde y anota el número de comprobante comercial emitido por el hotel.
- **Notas / Reglas de Negocio:** No gestiona asignación de llaves ni estados físicos de limpieza; únicamente valida la reserva contratada y su trazabilidad de cobro/comprobante.
- **Criterios de Aceptación:** La reserva pasa a estado CHECKED_IN y almacena referencia de cobro, número de comprobante del hotel y operador responsable.
- **ES-13.1 (Flujo Principal):** Flujo principal exitoso: recepción ingresa código RES-XXXXX y PIN válido, registra el comprobante del hotel y marca la llegada.
- **ES-13.2 (Flujo Alterno):** Flujo alterno: si hubo un error tipográfico en el número de comprobante del hotel, recepción lo corrige quedando el historial previo en bitacora_auditoria.
- **ES-13.3 (Excepción):** Excepción controlada: si el PIN no coincide o la reserva fue cancelada, el sistema rechaza la validación y muestra alerta.
- **Riesgos:** Registro erróneo del número de comprobante comercial (mitigado con historial auditable de correcciones).

### CU-14 — Gestión normalizada de Empresas Propietarias por RUC (1:N hacia Hoteles)
- **Requerimiento Funcional Asociado:** `RF-14` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Superadministrador | **Casos de Uso Asociados:** CU-26, CU-28
- **Descripción:** El Superadministrador registra o actualiza empresas propietarias (empresa_propietaria: id_empresa 1..111, RUC único de 13 dígitos, Razón Social, Representante Legal y datos fiscales reales) y vincula uno o varios hoteles a un mismo RUC.
- **Notas / Reglas de Negocio:** Al escribir un RUC existente en el formulario de creación/edición de hotel, los datos de la empresa se autocompletan automáticamente evitando duplicados.
- **Criterios de Aceptación:** La relación 1:N entre empresa_propietaria y hotel mantiene integridad referencial estricta y cero datos ficticios.
- **ES-14.1 (Flujo Principal):** Flujo principal exitoso: al digitar el RUC 0200508570001 en «+ Añadir Hotel», el sistema detecta la empresa existente (Gavilanes Gutierrez Luis Alberto) y vincula el nuevo establecimiento.
- **ES-14.2 (Flujo Alterno):** Flujo alterno: al ingresar un RUC de 13 dígitos nuevo, el sistema crea automáticamente el registro en empresa_propietaria y luego el nuevo hotel.
- **ES-14.3 (Excepción):** Excepción controlada: si el RUC no cumple 13 dígitos numéricos terminados en 001, el sistema rechaza el guardado con mensaje de validación.
- **Riesgos:** Inconsistencia fiscal si se duplicaran razones sociales manualmente (evitado por restricción UNIQUE sobre ruc).

### CU-15 — Cobro seguro mediante pasarela externa y verificación de transferencias
- **Requerimiento Funcional Asociado:** `RF-15` | **Complejidad:** Alta | **Prioridad:** Alta
- **Actores:** Huésped / Turista · Recepcionista | **Casos de Uso Asociados:** CU-03, CU-22, CU-23, CU-24
- **Descripción:** El huésped realiza el pago completo de su reserva mediante pasarela externa certificada (Tarjeta, PayPhone o DeUna) o sube el comprobante de transferencia bancaria a Supabase Storage para validación del hotel.
- **Notas / Reglas de Negocio:** No se generan códigos QR propios ni se almacenan números de tarjeta (PAN) ni CVV en la base de datos.
- **Criterios de Aceptación:** Todo intento de pago queda registrado en pago_pasarela con estado, monto, método e idempotency_key.
- **ES-15.1 (Flujo Principal):** Flujo principal exitoso: el huésped completa el pago en la pasarela externa y el sistema recibe la confirmación segura.
- **ES-15.2 (Flujo Alterno):** Flujo alterno: el huésped opta por transferencia bancaria, adjunta su comprobante y la reserva queda en estado PENDIENTE_VALIDACION_TRANSFERENCIA.
- **ES-15.3 (Excepción):** Excepción controlada: si la pasarela rechaza la tarjeta por fondos insuficientes, la reserva no se confirma y el cupo temporal se libera al expirar.
- **Riesgos:** Caída temporal de la pasarela externa (mitigado ofreciendo transferencia bancaria o pago en recepción).

### CU-16 — Esquemas comerciales B2B y liquidación financiera al hotel (Convenio, Comisión, Mensualidad y VCC)
- **Requerimiento Funcional Asociado:** `RF-16` | **Complejidad:** Alta | **Prioridad:** Alta
- **Actores:** Superadministrador · Admin Hotel · Recepcionista · Auditor | **Casos de Uso Asociados:** CU-13, CU-15, CU-24
- **Descripción:** El sistema aplica la modalidad comercial de cada hotel (CONVENIO_SIN_COBRO 0 %, COMISION_POR_RESERVA, MENSUAL_POR_HABITACION o HIBRIDO), genera liquidaciones en liquidacion_mensual_hotel y gestiona la Tarjeta Virtual B2B (tarjeta_virtual_vcc) para cobro en el POS físico del hotel.
- **Notas / Reglas de Negocio:** La revelación temporal de los datos de la VCC requiere permiso vcc:ver_datos_sensibles y queda registrada obligatoriamente en bitacora_auditoria.
- **Criterios de Aceptación:** El monto neto del hotel coincide con las reglas de su convenio vigente y cada cobro POS guarda su código de autorización Datafast/Medianet.
- **ES-16.1 (Flujo Principal):** Flujo principal exitoso: en fecha de check-in se activa la VCC por el monto neto del hotel; recepción la revela, la cobra en Datafast y registra el código de autorización.
- **ES-16.2 (Flujo Alterno):** Flujo alterno: para hoteles bajo modalidad MENSUAL_POR_HABITACION, el sistema genera al corte el estado de cuenta en liquidacion_mensual_hotel.
- **ES-16.3 (Excepción):** Excepción controlada: si un usuario sin permiso (ej. Auditor) intenta revelar o redimir una VCC, el sistema bloquea la acción y la registra en auditoría.
- **Riesgos:** Exposición indebida de datos de VCC (mitigada por cifrado, vigencia limitada y auditoría forense).

### CU-17 — Consulta y búsqueda en el directorio de huéspedes del hotel
- **Requerimiento Funcional Asociado:** `RF-17` | **Complejidad:** Baja | **Prioridad:** Media
- **Actores:** Admin Hotel · Recepcionista | **Casos de Uso Asociados:** CU-11, CU-13
- **Descripción:** El personal autorizado del hotel busca huéspedes registrados por nombre, correo o identificación (cédula/pasaporte) para consultar su historial de estadías en el establecimiento.
- **Notas / Reglas de Negocio:** Respeta privacidad LOPDP mostrando únicamente titulares vinculados a reservas del hotel activo.
- **Criterios de Aceptación:** La búsqueda devuelve coincidencias exactas o parciales con acceso directo al historial de reservas del huésped.
- **ES-17.1 (Flujo Principal):** Flujo principal exitoso: recepción busca una cédula y visualiza las estadías anteriores y datos de contacto del cliente.
- **ES-17.2 (Flujo Alterno):** Flujo alterno: el operador filtra por procedencia o motivo de viaje para analizar el perfil de sus clientes.
- **ES-17.3 (Excepción):** Excepción controlada: si no existen coincidencias, el directorio indica «Sin huéspedes encontrados».
- **Riesgos:** Acceso no autorizado a datos personales de otros hoteles (mitigado por aislamiento RLS).

### CU-18 — Control dinámico de cupos web diarios y parada de ventas (Stop-Sell)
- **Requerimiento Funcional Asociado:** `RF-18` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Admin Hotel · Revenue Manager | **Casos de Uso Asociados:** CU-02, CU-12, CU-29
- **Descripción:** El Administrador del Hotel o el Revenue Manager ajusta la cantidad de cupos diarios asignados a la web (cupo_diario_habitacion) y puede activar o desactivar la parada de ventas (Stop-Sell) por fecha y tipo de habitación.
- **Notas / Reglas de Negocio:** No se puede reducir el cupo web por debajo de las habitaciones ya bloqueadas por reservas confirmadas.
- **Criterios de Aceptación:** Cualquier ajuste de cupo o activación de Stop-Sell se refleja al instante en las búsquedas del portal público.
- **ES-18.1 (Flujo Principal):** Flujo principal exitoso: el Revenue Manager activa Stop-Sell para un feriado agotado y el portal deja de aceptar reservas para esa categoría.
- **ES-18.2 (Flujo Alterno):** Flujo alterno: el gestor amplía de 4 a 6 los cupos web disponibles para un fin de semana de alta demanda.
- **ES-18.3 (Excepción):** Excepción controlada: si intenta asignar menos cupos que los ya vendidos en esa fecha, el sistema impide el cambio y advierte el mínimo permitido.
- **Riesgos:** Sobreventa por reservas simultáneas (prevenida mediante bloqueo pesimista SELECT ... FOR UPDATE).

### CU-19 — Administración de tarifas base por tipo de habitación
- **Requerimiento Funcional Asociado:** `RF-19` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Admin Hotel · Revenue Manager | **Casos de Uso Asociados:** CU-02, CU-03, CU-20
- **Descripción:** El Administrador del Hotel o el Revenue Manager define y actualiza la tarifa base en USD por noche, el precio tachado referencial y las políticas de cada tipo de habitación.
- **Notas / Reglas de Negocio:** Los cambios de tarifa aplican únicamente a nuevas reservas y nunca alteran el importe de reservas ya confirmadas.
- **Criterios de Aceptación:** Las nuevas tarifas se guardan en tipo_habitacion y quedan auditadas en bitacora_auditoria.
- **ES-19.1 (Flujo Principal):** Flujo principal exitoso: el Revenue Manager actualiza la tarifa base de una habitación de USD 45 a USD 52 y guarda el cambio.
- **ES-19.2 (Flujo Alterno):** Flujo alterno: se configura un precio tachado promocional superior a la tarifa vigente para destacar descuentos.
- **ES-19.3 (Excepción):** Excepción controlada: si ingresa un valor menor o igual a cero o no numérico, el sistema rechaza el guardado.
- **Riesgos:** Error humano al digitar una tarifa excesivamente baja (mitigado con confirmación visual previa al guardado).

### CU-20 — Configuración de temporadas y multiplicadores tarifarios
- **Requerimiento Funcional Asociado:** `RF-20` | **Complejidad:** Media | **Prioridad:** Media
- **Actores:** Admin Hotel · Revenue Manager | **Casos de Uso Asociados:** CU-05, CU-19
- **Descripción:** El gestor configura las temporadas comerciales del establecimiento (temporada: Baja, Media, Alta y Feriados) con rangos de fechas y multiplicadores porcentuales sobre la tarifa base.
- **Notas / Reglas de Negocio:** Cada hotel cuenta inicialmente con 3 temporadas configuradas que puede personalizar según su calendario operativo.
- **Criterios de Aceptación:** El cotizador aplica automáticamente el multiplicador correspondiente a cada noche dentro de la vigencia de la temporada.
- **ES-20.1 (Flujo Principal):** Flujo principal exitoso: el Revenue Manager crea una temporada alta con multiplicador 1.35 para el periodo vacacional.
- **ES-20.2 (Flujo Alterno):** Flujo alterno: desactiva temporalmente una temporada sin eliminar su historial.
- **ES-20.3 (Excepción):** Excepción controlada: si las fechas se solapan con otra temporada activa del mismo hotel o la fecha fin es menor al inicio, el sistema muestra error.
- **Riesgos:** Cálculos inconsistentes por rangos superpuestos (mitigado por validación en servidor).

### CU-21 — Conmutador global de IVA 15 % / 8 % para feriados turísticos
- **Requerimiento Funcional Asociado:** `RF-21` | **Complejidad:** Baja | **Prioridad:** Alta
- **Actores:** Superadministrador | **Casos de Uso Asociados:** CU-03, CU-25
- **Descripción:** El Superadministrador activa o desactiva en un solo clic el régimen de IVA reducido al 8 % durante feriados turísticos decretados, actualizando parametro_sistema (IVA_PORCENTAJE_VIGENTE e IVA_FERIADO_ACTIVO).
- **Notas / Reglas de Negocio:** Solo el rol SUPERADMIN tiene permiso para modificar el parámetro tributario global.
- **Criterios de Aceptación:** Todas las nuevas cotizaciones del portal pasan de inmediato a calcular 8 % (o retornan a 15 % al finalizar el feriado), registrando el cambio en bitacora_auditoria.
- **ES-21.1 (Flujo Principal):** Flujo principal exitoso: el Superadministrador pulsa «8% feriado» y el portal refleja automáticamente el 8 % en todas las tarifas.
- **ES-21.2 (Flujo Alterno):** Flujo alterno: finalizado el feriado, pulsa «15% normal» para restablecer la tarifa ordinaria.
- **ES-21.3 (Excepción):** Excepción controlada: si un usuario con otro rol intenta invocar el endpoint, el backend responde 403 Forbidden.
- **Riesgos:** Olvido de restaurar el 15 % al concluir el feriado (mitigado con indicador visual verde destacado en el panel).

### CU-22 — Procesamiento de pagos digitales con tarjetas locales e internacionales
- **Requerimiento Funcional Asociado:** `RF-22` | **Complejidad:** Alta | **Prioridad:** Alta
- **Actores:** Huésped / Turista · Sistema | **Casos de Uso Asociados:** CU-15, CU-24
- **Descripción:** El sistema procesa cobros completos en USD con tarjetas Visa/Mastercard a través de pasarela certificada externa (Datafast / Kushki / PlacetoPay / PayPhone) bajo estándar PCI-DSS SAQ-A.
- **Notas / Reglas de Negocio:** El backend Python nunca recibe ni almacena PAN completo ni código CVV del huésped.
- **Criterios de Aceptación:** La transacción aprobada se guarda en pago_pasarela con últimos 4 dígitos, marca, referencia y estado APROBADA.
- **ES-22.1 (Flujo Principal):** Flujo principal exitoso: el huésped completa el pago en el Hosted Checkout y recibe confirmación inmediata de su reserva.
- **ES-22.2 (Flujo Alterno):** Flujo alterno: el huésped cambia a otro método de pago antes de finalizar la transacción.
- **ES-22.3 (Excepción):** Excepción controlada: si la entidad emisora declina la tarjeta, se informa el rechazo y se mantiene disponible el reintento.
- **Riesgos:** Fallas intermitentes de red con la adquirencia bancaria.

### CU-23 — Registro y validación de transferencias bancarias y billeteras locales
- **Requerimiento Funcional Asociado:** `RF-23` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Huésped / Turista · Recepcionista · Admin Hotel | **Casos de Uso Asociados:** CU-12, CU-15, CU-24
- **Descripción:** El huésped paga mediante billetera local integrada en pasarela (PayPhone / DeUna) o mediante transferencia bancaria directa adjuntando su comprobante en Supabase Storage para verificación del hotel.
- **Notas / Reglas de Negocio:** No requiere generación de códigos QR propios por parte de AlojaManta.
- **Criterios de Aceptación:** Las transferencias aprobadas actualizan la reserva a CONFIRMADA y generan el Voucher Oficial definitivo.
- **ES-23.1 (Flujo Principal):** Flujo principal exitoso: el huésped sube su comprobante de transferencia; el hotel verifica el depósito en su cuenta y aprueba el pago.
- **ES-23.2 (Flujo Alterno):** Flujo alterno: el huésped utiliza PayPhone o DeUna en la pasarela externa con confirmación asíncrona.
- **ES-23.3 (Excepción):** Excepción controlada: si el comprobante es ilegible o no se acredita el monto, el hotel rechaza el pago y se libera el cupo.
- **Riesgos:** Demora del hotel en revisar transferencias (mitigado con ventana máxima de validación).

### CU-24 — Conciliación automática de reservas vía webhooks firmados e idempotentes
- **Requerimiento Funcional Asociado:** `RF-24` | **Complejidad:** Alta | **Prioridad:** Alta
- **Actores:** Sistema (Pasarela Externa → Backend Python) | **Casos de Uso Asociados:** CU-15, CU-16, CU-22
- **Descripción:** El backend Python (FastAPI) recibe notificaciones webhook de la pasarela externa, verifica su firma criptográfica HMAC-SHA256 y valida la clave única idempotency_key para confirmar la reserva y emitir la VCC B2B.
- **Notas / Reglas de Negocio:** Garantiza que reintentos de red de la pasarela jamás dupliquen cobros ni reservas.
- **Criterios de Aceptación:** Toda confirmación válida actualiza pago_pasarela y reserva en una transacción atómica y responde HTTP 200.
- **ES-24.1 (Flujo Principal):** Flujo principal exitoso: llega webhook válido de pago aprobado, se confirma la reserva y se crea el registro en tarjeta_virtual_vcc.
- **ES-24.2 (Flujo Alterno):** Flujo alterno: la pasarela reenvía el mismo webhook; el sistema detecta idempotency_key existente y responde 200 sin duplicar cambios.
- **ES-24.3 (Excepción):** Excepción controlada: si la firma HMAC es inválida, el endpoint rechaza con HTTP 401 y registra incidente en log_errores_sistema.
- **Riesgos:** Falsificación de webhooks (mitigada estrictamente mediante firma criptográfica HMAC-SHA256).

### CU-25 — Configuración independiente de la Tasa de Servicio Turístico del 10 % por hotel
- **Requerimiento Funcional Asociado:** `RF-25` | **Complejidad:** Baja | **Prioridad:** Alta
- **Actores:** Superadministrador · Admin Hotel | **Casos de Uso Asociados:** CU-03, CU-21, CU-26
- **Descripción:** Permite activar o desactivar por establecimiento el campo aplica_servicio_10 (10 % de Servicio Turístico conforme Art. 41 de la Ley de Turismo).
- **Notas / Reglas de Negocio:** Los hostales y establecimientos no obligados operan con aplica_servicio_10 = FALSE (0 %).
- **Criterios de Aceptación:** Al cambiar el conmutador, las nuevas cotizaciones y vouchers del hotel reflejan inmediatamente la configuración tributaria.
- **ES-25.1 (Flujo Principal):** Flujo principal exitoso: se activa el 10 % de servicio en un hotel 4 estrellas y el cotizador incluye el rubro automáticamente.
- **ES-25.2 (Flujo Alterno):** Flujo alterno: se mantiene desactivado en un hostal 2 estrellas, mostrando únicamente IVA vigente y tasa GAD.
- **ES-25.3 (Excepción):** Excepción controlada: el cambio nunca altera retroactivamente reservas ya emitidas.
- **Riesgos:** Configuración tributaria incorrecta por categoría (mitigada con validación durante el registro catastral).

### CU-26 — CRUD integral de hoteles y catastro oficial de Manta (116 establecimientos)
- **Requerimiento Funcional Asociado:** `RF-26` | **Complejidad:** Alta | **Prioridad:** Alta
- **Actores:** Superadministrador · Admin Hotel | **Casos de Uso Asociados:** CU-14, CU-25, CU-27
- **Descripción:** El Superadministrador administra los 116 establecimientos reales de Manta (alta, edición, pausa y búsqueda por nombre, RUC, razón social, modalidad, categoría y 7 parroquias); el Admin Hotel edita los datos de sus hoteles asignados.
- **Notas / Reglas de Negocio:** Identificador numérico ascendente id_hotel (1..116) vinculado 1:N a empresa_propietaria (id_empresa 1..111) con datos oficiales reales.
- **Criterios de Aceptación:** Toda alta o edición se persiste en hotel y genera registro auditable en bitacora_auditoria.
- **ES-26.1 (Flujo Principal):** Flujo principal exitoso: el Superadministrador filtra por parroquia «Tarqui», edita los datos de un hotel y guarda los cambios.
- **ES-26.2 (Flujo Alterno):** Flujo alterno: se registra un nuevo establecimiento vinculándolo automáticamente a un RUC existente (CU-14).
- **ES-26.3 (Excepción):** Excepción controlada: si el número de registro turístico (registro_mintur) ya existe, el sistema impide el duplicado.
- **Riesgos:** Pérdida de integridad si se borrara un hotel con reservas históricas (evitado usando pausa/inactivación lógica).

### CU-27 — Gestión de catálogos maestros (Modalidades, Categorías y Parroquias)
- **Requerimiento Funcional Asociado:** `RF-27` | **Complejidad:** Baja | **Prioridad:** Media
- **Actores:** Superadministrador | **Casos de Uso Asociados:** CU-08, CU-26
- **Descripción:** El Superadministrador consulta y mantiene los catálogos maestros del cantón: parroquia_manta (7 parroquias), tipo_alojamiento (6 modalidades) y categoria_hotel (1 a 5 estrellas).
- **Notas / Reglas de Negocio:** Las tablas de catálogo alimentan todos los filtros del portal público, mapa y formularios administrativos.
- **Criterios de Aceptación:** Las llaves foráneas impiden eliminar catálogos que tengan establecimientos asociados.
- **ES-27.1 (Flujo Principal):** Flujo principal exitoso: el Superadministrador revisa los catálogos vigentes y actualiza la descripción de una parroquia.
- **ES-27.2 (Flujo Alterno):** Flujo alterno: agrega una nueva modalidad turística habilitada sin modificar el código fuente.
- **ES-27.3 (Excepción):** Excepción controlada: si intenta eliminar una parroquia con hoteles vinculados, la restricción de integridad bloquea la operación.
- **Riesgos:** Desalineación de filtros si se alteran identificadores de catálogo en producción.

### CU-28 — Administración de usuarios, roles RBAC y acceso multi-hotel
- **Requerimiento Funcional Asociado:** `RF-28` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Superadministrador · Admin Hotel | **Casos de Uso Asociados:** CU-11, CU-14, CU-26
- **Descripción:** El Superadministrador y el Administrador de Hotel gestionan cuentas de personal en usuario, asignan uno de los 6 roles RBAC (rol y rol_permiso) y definen los hoteles a cargo en usuario_hotel_acceso.
- **Notas / Reglas de Negocio:** El Admin Hotel solo puede crear o gestionar personal para sus propios establecimientos y nunca asignar el rol SUPERADMIN.
- **Criterios de Aceptación:** El usuario creado inicia sesión con sus permisos exactos y acceso restringido exclusivamente a sus hoteles asignados.
- **ES-28.1 (Flujo Principal):** Flujo principal exitoso: el Superadministrador crea una cuenta de Recepcionista asignándole 2 hoteles de un mismo propietario.
- **ES-28.2 (Flujo Alterno):** Flujo alterno: el administrador bloquea inmediatamente la cuenta de un colaborador por cese laboral (activo = FALSE).
- **ES-28.3 (Excepción):** Excepción controlada: si se ingresa un correo ya registrado o el Admin Hotel intenta escalar privilegios, el sistema rechaza la operación.
- **Riesgos:** Cuentas inactivas sin revocar (mitigado con bloqueo inmediato e invalidación de sesión).

### CU-29 — CRUD de Tipos de Habitación, Tarifas Base y Cupos Web Diarios
- **Requerimiento Funcional Asociado:** `RF-29` | **Complejidad:** Media | **Prioridad:** Alta
- **Actores:** Admin Hotel · Revenue Manager | **Casos de Uso Asociados:** CU-02, CU-18, CU-19
- **Descripción:** El Administrador del Hotel y el Revenue Manager crean, editan o pausan categorías comerciales de habitaciones (tipo_habitacion) con camas, capacidad, metraje, amenidades, precio base y cupos web asignados.
- **Notas / Reglas de Negocio:** Gestiona exclusivamente categorías comerciales y cupos web (cupo_diario_habitacion); no administra habitaciones físicas numeradas ni limpieza.
- **Criterios de Aceptación:** Cada tipo de habitación creado queda visible en el portal público si está activo y cuenta con cupos disponibles.
- **ES-29.1 (Flujo Principal):** Flujo principal exitoso: el Admin Hotel agrega una nueva categoría «Suite Familiar Frente al Mar» con 3 cupos web y tarifa USD 95.
- **ES-29.2 (Flujo Alterno):** Flujo alterno: desactiva temporalmente una categoría de habitación (activo = FALSE) sin perder el historial de reservas pasadas.
- **ES-29.3 (Excepción):** Excepción controlada: si se duplica el codigo_interno dentro del mismo hotel o faltan datos obligatorios, el sistema rechaza el guardado.
- **Riesgos:** Desactualización de cupos web frente a la operación presencial (mitigado con control rápido en CU-18).

### CU-30 — Centro de Mensajería Interna en Dos Canales, Escalamiento y Analítica BI Cantonal
- **Requerimiento Funcional Asociado:** `RF-30` | **Complejidad:** Alta | **Prioridad:** Alta
- **Actores:** Huésped · Recepcionista · Admin Hotel · Superadministrador · Auditor | **Casos de Uso Asociados:** CU-10, CU-11, CU-16
- **Descripción:** Gestiona el centro de mensajería (conversacion_mensajeria y mensaje_chat) en Canal A (chat ligado a reserva activa: consultas a Recepción, alerta prioritaria de Inconveniente al Admin Hotel y escalamiento en 1 clic a Superadmin) y Canal B (Soporte de Plataforma), junto con el enlace a WhatsApp y los tableros BI sobre las 6 vistas analíticas SQL.
- **Notas / Reglas de Negocio:** Si una reserva se cancela o rechaza, su hilo de chat pasa automáticamente a solo lectura; cada mensaje registra nombre y rol del operador.
- **Criterios de Aceptación:** Las alertas de inconveniente y escalamientos se visualizan en tiempo real en la bandeja correspondiente y las 6 vistas BI reportan métricas reales (ADR, ALOS, parroquias, demografía y liquidaciones).
- **ES-30.1 (Flujo Principal):** Flujo principal exitoso: un huésped con reserva activa envía una consulta a recepción y recibe respuesta identificada con nombre y rol del operador.
- **ES-30.2 (Flujo Alterno):** Flujo alterno: el huésped reporta un «Inconveniente en el hospedaje», alertando al Admin del Hotel, y si no se resuelve se escala en 1 clic al Superadministrador; además los gerentes consultan el tablero BI de su hotel o del cantón.
- **ES-30.3 (Excepción):** Excepción controlada: si un huésped sin reserva intenta abrir el chat con un hotel, el sistema bloquea el Canal A e indica que solo está disponible para reservas activas (dejando habilitado el Canal B de Soporte).
- **Riesgos:** Saturación de mensajes sin atender (mitigada por contador de no leídos, prioridad visual roja y escalamiento).
