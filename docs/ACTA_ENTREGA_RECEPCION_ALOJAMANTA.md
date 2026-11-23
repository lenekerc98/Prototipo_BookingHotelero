# ACTA DE ENTREGA - RECEPCIÓN DE PRODUCTOS Y ENTREGABLES
## Proyecto: Sistema de gestión de servicios operativos en establecimientos de alojamiento para la sostenibilidad turística del cantón Manta, Ecuador
**CUP:** `91880000.0000.390820` · **Plataforma:** AlojaManta · **Objetivo 2**

---

### 1. DATOS GENERALES

| Campo | Detalle |
| :--- | :--- |
| **Ciudad y Fecha** | Manta, Manabí, Ecuador — `[____ de ____________ de 2026]` |
| **Proyecto** | Sistema de gestión de servicios operativos en establecimientos de alojamiento para la sostenibilidad turística del cantón Manta, Ecuador (CUP: `91880000.0000.390820`) |
| **Alcance de la Entrega** | Entrega integral de los **12 productos / actividades** establecidos en los Términos de Referencia (Especificación funcional, Arquitectura, Prototipo navegable integrado, Base de datos inicial, Manuales, Repositorio y Plan de siguiente fase) |
| **Quien Entrega (Consultor / Desarrollador)** | `[Nombre Completo del Consultor]` — C.I.: `[__________________]` |
| **Quien Recibe (Administrador / Responsable)** | `[Nombre Completo del Receptor]` — Cargo: `[__________________]` |

---

### 2. ANTECEDENTES Y OBJETO

En cumplimiento de las actividades previstas en los Términos de Referencia para el Objetivo 2 del proyecto *«Sistema de gestión de servicios operativos en establecimientos de alojamiento para la sostenibilidad turística del cantón Manta, Ecuador»* (CUP: `91880000.0000.390820`), se procede a formalizar mediante la presente Acta la entrega y recepción digital de los **12 entregables técnicos y documentales** correspondientes a la plataforma **AlojaManta**.

---

### 3. DETALLE DE PRODUCTOS ENTREGADOS (MATRIZ DE CUMPLIMIENTO 12 / 12)

| Nº | Producto / Actividad Solicitada (TDR) | Archivo(s) / Recurso Digital Entregado | Resumen Técnico del Contenido Entregado | Estado |
| :-: | :--- | :--- | :--- | :-: |
| **1** | Documento de especificaciones funcionales | Integrado en:<br>• 1-2-6.Documento_Especificacion_Arquitectura_y_BD_AlojaManta.docx<br>(Anexo ficha RF/RNF: 1.Requerimientos_Funcionales_y_No_Funcionales_AlojaManta.docx) | Especificación funcional completa bajo plantilla institucional FRPB-DAS (propósito, alcance, reglas de negocio, 30 Requerimientos Funcionales RF-01 a RF-30, 10 Requerimientos No Funcionales RNF-01 a RNF-10, actores, 30 casos de uso, 30 diagramas de análisis e interfaces UI-01 a UI-12). | Entregado (100 %) [Consolidado 1-2-6] |
| **2** | Documento de arquitectura del sistema | Integrado en:<br>• 1-2-6.Documento_Especificacion_Arquitectura_y_BD_AlojaManta.docx<br>(Secciones: Vista Lógica, Vista de Implementación, Vista de Despliegue y Requisitos SW/HW) | Arquitectura cloud objetivo de producción con diagramas HD (Paquetes, Componentes y Despliegue: Dominio propio HTTPS/TLS 1.3, Frontend React/Vite en Vercel o Render, Backend en Python con FastAPI en Render, Base de Datos y Storage en Supabase PostgreSQL 16+), metodología de pago directo por métodos propios de cada hotel (hotel_metodo_pago, sin retención ni tarjeta virtual), liquidación mensual B2B y mensajería interna. | Entregado (100 %) [Consolidado 1-2-6] |
| **3** | Prototipo navegable del motor de reservas | Integrado en:<br>• 3-4-5-7.Codigo_Fuente_Prototipo_AlojaManta.zip<br>• 3-4-5-7-11.Enlace Github Repositorio Prototipo.txt<br>• Demo en línea: https://lenekerc98.github.io/Prototipo_BookingHotelero/ | Portal público interactivo para turistas/huéspedes (src/GuestPage.tsx y src/MantaMapModal.tsx): buscador multicriterio por zonas y puntos de interés de Manta, catálogo de 116 establecimientos reales, mapa interactivo Leaflet con precios, flujo de checkout en 3 pasos, desglose fiscal transparente, Voucher Oficial PDF en 1 hoja y chat flotante estilo Messenger. | Entregado (100 %) [Consolidado en Prototipo] |
| **4** | Diseño del panel administrativo | Integrado en:<br>• 3-4-5-7.Codigo_Fuente_Prototipo_AlojaManta.zip<br>• Demo en línea (acceso Superadministrador: admin@alojamanta.ec / admin123) | Consola cantonal de Superadministración (src/App.tsx): barra lateral fija, tablero global de los 116 alojamientos, CRUD de establecimientos con autocompletado inteligente por RUC de las 111 empresas propietarias (relación 1:N), conmutador global de IVA (15 % normal / 8 % feriado), gestión de usuarios/roles RBAC, bitácora de auditoría y bandeja de soporte/escalamientos. | Entregado (100 %) [Consolidado en Prototipo] |
| **5** | Diseño del panel para hoteles | Integrado en:<br>• 3-4-5-7.Codigo_Fuente_Prototipo_AlojaManta.zip<br>• Demo en línea (accesos Hotel: direccion@voyagermanta.ec, revenue@voyagermanta.ec, recepcion@voyagermanta.ec, auditoria@voyagermanta.ec) | Consola operativa PMS para hoteles (src/App.tsx y src/features/reservations/OperationsViews.tsx): selector multi-hotel en barra lateral, panel de control, gestión de tipos de habitación, cupos diarios y Stop-Sell, galería fotográfica, configuración de métodos de pago propios del hotel (sin retención ni tarjeta virtual), bandeja de reservas y recepción (validación de voucher y comprobantes), directorio de huéspedes, tarifas por temporada y centro de mensajes con huéspedes. | Entregado (100 %) [Consolidado en Prototipo] |
| **6** | Modelo de la base de datos | Integrado en:<br>• 1-2-6.Documento_Especificacion_Arquitectura_y_BD_AlojaManta.docx<br>(Sección: Vista de Datos — Diagrama MER HD, Diccionario 27 tablas, 46 FKs y 6 Vistas BI) | Modelo Entidad-Relación completo en Tercera Forma Normal (3FN) con Diagrama MER en alta resolución incrustado, regla de normalización empresa_propietaria (1:N) hotel, tabla hotel_metodo_pago (cobro directo por hotel), matriz completa de las 46 llaves foráneas, diccionario de datos exacto de las 27 tablas (345 columnas) y catálogo de las 6 vistas analíticas BI. | Entregado (100 %) [Consolidado 1-2-6] |
| **7** | Código fuente del módulo inicial integrado a la página existente | Integrado en:<br>• 3-4-5-7.Codigo_Fuente_Prototipo_AlojaManta.zip (69 archivos limpios + guía INSTRUCCIONES_EJECUCION.txt)<br>• Repositorio GitHub (rama main) | Código fuente completo y ejecutable en React 19, TypeScript 5.7, Vite 8 y Tailwind CSS v4, integrando en una única aplicación web el motor de reservas público, el mapa interactivo, el panel administrativo cantonal, el panel operativo hotelero, la mensajería interna, las pruebas automatizadas y la configuración Docker/Nginx. | Entregado (100 %) [Consolidado en ZIP y Repo] |
| **8** | Base de datos inicial | • 8.schema_database_alojamanta_postgresql.sql | Script SQL maestro unificado para PostgreSQL 16+ / Supabase (2.148 líneas): creación de las 27 tablas, restricciones, triggers, 6 vistas BI y carga inicial oficial 100 % real sin datos ficticios (7 parroquias de Manta, 6 roles RBAC, 12 permisos, 111 empresas propietarias id_empresa 1..111, 116 hoteles id_hotel 1..116, 348 tipos de habitación, 348 planes tarifarios y 348 temporadas). | Entregado (100 %) |
| **9** | Manual técnico | • 9.Manual_Tecnico_Prototipo_AlojaManta.docx | Manual técnico del prototipo construido: requerimientos de entorno (Node.js 22 LTS), organización real de componentes en src/, persistencia local de demostración, pasos de levantamiento local (puerto 8443 y Docker), explicación detallada del despliegue en GitHub Pages (.github/workflows/deploy.yml y APP_BASE_PATH) y carga de la base de datos inicial en Supabase/PostgreSQL. | Entregado (100 %) |
| **10** | Manual de usuario del prototipo | • 10.Manual_Usuario_Prototipo_AlojaManta.docx | Guía ilustrada de navegación paso a paso del prototipo ejecutable con 14 capturas de pantalla reales en alta resolución, cubriendo el Portal Público de Huéspedes (búsqueda, mapa, checkout, voucher PDF y Messenger), acceso por roles, Panel Administrativo Cantonal (incluyendo autocompletado por RUC) y Panel Operativo para Hoteles. | Entregado (100 %) |
| **11** | Repositorio del proyecto (GitHub, GitLab o equivalente) | • 3-4-5-7-11.Enlace Github Repositorio Prototipo.txt<br>• Repositorio GitHub: https://github.com/lenekerc98/Prototipo_BookingHotelero.git<br>• Demo publicada: https://lenekerc98.github.io/Prototipo_BookingHotelero/ | Repositorio público/controlado en GitHub con historial de versiones sincronizado en la rama principal main, código fuente completo, script SQL maestro, documentación técnica y flujo de publicación continua en GitHub Pages. | Entregado (100 %) |
| **12** | Plan para la implementación de la siguiente fase | • 12.Plan_Implementacion_Siguiente_Fase_AlojaManta.docx<br>• 12.Cronograma_AlojaManta_4_Meses.xlsx | Plan técnico de implementación y cronograma estructurado a 4 meses (16 semanas / 80 días hábiles, sin fechas fijas de calendario) con diagrama de Gantt visual en Excel, asignación de recursos, hitos de control (H1 a H4) y entregables por semana para la fase de construcción y paso a producción. | Entregado (100 %) |

---

### 4. NOTA ACLARATORIA SOBRE ENTREGABLES CONSOLIDADOS EN UN MISMO ARCHIVO Y ACCESO AL PROTOTIPO

Para facilitar la revisión, trazabilidad e integridad del sistema entregado, se deja constancia expresa de la correspondencia entre los puntos consolidados y sus respectivos archivos:

1. **Consolidación de los Puntos 3, 4, 5, 7 y 11 en una misma solución integrada:** Los entregables **3** (*Prototipo navegable del motor de reservas*), **4** (*Diseño del panel administrativo*), **5** (*Diseño del panel para hoteles*), **7** (*Código fuente del módulo inicial integrado*) y **11** (*Repositorio del proyecto*) se encuentran unificados dentro de la misma aplicación web React/TypeScript (paquete `3-4-5-7.Codigo_Fuente_Prototipo_AlojaManta.zip`, repositorio GitHub `https://github.com/lenekerc98/Prototipo_BookingHotelero.git` y demostración en vivo `https://lenekerc98.github.io/Prototipo_BookingHotelero/`). La separación entre el portal público, el panel administrativo cantonal y el panel operativo hotelero funciona dinámicamente mediante control de acceso por roles (RBAC) con las siguientes cuentas de prueba:
   - **Motor de reservas (Punto 3):** Acceso libre en portada (`https://lenekerc98.github.io/Prototipo_BookingHotelero/`).
   - **Panel administrativo cantonal (Punto 4):** `admin@alojamanta.ec` / `admin123` (Superadministrador).
   - **Panel operativo para hoteles (Punto 5):** `direccion@voyagermanta.ec` / `hotel123` (Admin Hotel), `revenue@voyagermanta.ec` / `hotel123` (Revenue), `recepcion@voyagermanta.ec` / `recep123` (Recepción) y `auditoria@voyagermanta.ec` / `hotel123` (Auditor).
2. **Consolidación de los Puntos 1, 2 y 6 en el Documento Maestro FRPB-DAS:** Por corresponder integralmente al Documento de Diseño y Arquitectura de Software, los entregables **1** (*Especificaciones funcionales*), **2** (*Arquitectura del sistema*) y **6** (*Modelo de la base de datos*) se entregan unificados bajo un mismo diseño institucional en `1-2-6.Documento_Especificacion_Arquitectura_y_BD_AlojaManta.docx`, integrando los 30 RF, 10 RNF, 30 Casos de Uso, diagramas HD de Paquetes, Componentes, Despliegue Cloud (**Dominio Propio + Vercel/Render + Python FastAPI + Supabase PostgreSQL 16+**) y Modelo Entidad-Relación (27 tablas con `hotel_metodo_pago` para cobro directo al hotel sin retención ni VCC, 345 columnas, 46 FKs y 6 vistas BI).
3. **Entrega independiente del Punto 9 (Manual Técnico del Prototipo):** El archivo `9.Manual_Tecnico_Prototipo_AlojaManta.docx` se entrega por separado como guía operativa y técnica del prototipo ejecutable actual, detallando sus componentes en `src/`, ejecución local (puerto `8443`), publicación en GitHub Pages (`APP_BASE_PATH`) y carga del script SQL maestro en Supabase/PostgreSQL.
4. **Veracidad de los datos en la Base de Datos Inicial (Puntos 6 y 8):** El script `8.schema_database_alojamanta_postgresql.sql` y la sección *Vista de Datos* de `1-2-6.Documento_Especificacion_Arquitectura_y_BD_AlojaManta.docx` contienen únicamente datos reales obtenidos del cruce oficial del Catastro Turístico de Manta 2025–2026 (**111 empresas propietarias por RUC** y **116 establecimientos hoteleros**), sin teléfonos, correos ni direcciones ficticias (los campos no publicados oficialmente permanecen en `NULL`).

---

### 5. CONFORMIDAD Y CONSTANCIA DE ENTREGA - RECEPCIÓN

Las partes dejan constancia de que los archivos digitales, enlaces de repositorio, demostración en línea y documentos técnicos detallados en la Cláusula 3 han sido entregados a satisfacción dentro del plazo convenido, quedando disponibles para su revisión, verificación y continuidad hacia la siguiente fase de implementación.

Para constancia de lo actuado, firman la presente Acta en la ciudad de Manta, en dos ejemplares de igual tenor y valor.

| **ENTREGUÉ CONFORME** | **RECIBÍ CONFORME** |
| :---: | :---: |
| <br><br>____________________________________<br>**`[Nombre Completo del Consultor]`**<br>C.I.: `[__________________]`<br>Consultor / Responsable Técnico | <br><br>____________________________________<br>**`[Nombre Completo del Receptor]`**<br>C.I.: `[__________________]`<br>Administrador / Responsable del Proyecto |
