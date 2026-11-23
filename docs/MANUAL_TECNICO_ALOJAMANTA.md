# MANUAL TÉCNICO DEL PROTOTIPO — ALOJAMANTA
## Estructura de Componentes, Ejecución Local, Despliegue en GitHub Pages y Carga de Base de Datos Inicial

---

### 1. Alcance de este Manual Técnico

Este manual técnico documenta exactamente lo que se encuentra construido y operativo en esta fase del proyecto **AlojaManta**: el **prototipo web navegable** (portal de huéspedes, mapa interactivo de Manta, panel administrativo cantonal y panel operativo para hoteles), su **código fuente en React + TypeScript**, la forma en que está **publicado en línea mediante GitHub Pages** y el procedimiento para desplegar la **base de datos inicial en Supabase / PostgreSQL**.

Es importante aclarar que, como el backend definitivo en Python (FastAPI) y el dominio propio en producción corresponden a la siguiente etapa de desarrollo (detallada en el *Documento de Arquitectura del Sistema*, Entregable 2), el prototipo actual funciona íntegramente del lado del cliente y persiste las pruebas de reservas, mensajes y cambios de hoteles en el almacenamiento local del navegador (`localStorage`). Aun así, el código ya está separado en repositorios e interfaces limpias (`src/infrastructure/`) para que luego solo se reemplacen las llamadas locales por peticiones HTTP hacia la API en Python sin tener que rehacer las pantallas.

| Dato del Proyecto | Referencia Actual |
| :--- | :--- |
| **Nombre de la aplicación** | AlojaManta — Prototipo del Sistema de Reservas Hoteleras del Cantón Manta |
| **Enlace de demostración en línea** | https://lenekerc98.github.io/Prototipo_BookingHotelero/ |
| **Repositorio en GitHub** | https://github.com/lenekerc98/Prototipo_BookingHotelero.git (rama principal `main`) |
| **Script de Base de Datos Inicial** | `8.schema_database_alojamanta_postgresql.sql` / `schema_database_alojamanta_postgresql.sql` (27 tablas con `hotel_metodo_pago`, 345 columnas, 46 FKs, 6 vistas BI, 111 empresas RUC y 116 hoteles reales) |
| **Stack del Prototipo Actual** | React 19, TypeScript 5.7, Vite 8, Tailwind CSS v4, Leaflet 1.9.4, Vitest y Playwright |

---

### 2. Requerimientos Técnicos para Levantar el Prototipo

Para abrir, modificar o compilar el prototipo en cualquier computadora local solo se necesita tener instalado lo siguiente:

| Herramienta / Requisito | Versión Requerida | Para qué se utiliza |
| :--- | :--- | :--- |
| **Node.js** | **v22 LTS** (`>= 22.12.0` y `< 23`, definido en `package.json`) | Entorno de ejecución para instalar dependencias y levantar Vite. |
| **npm** | **v10.x** (viene instalado junto con Node.js 22) | Gestor de paquetes (`npm install`, `npm run dev`, `npm run build`). |
| **Navegador Web** | Chrome, Edge, Firefox o Safari actualizado | Visualización del prototipo y pruebas del flujo de reserva e impresión PDF. |
| **Git** *(opcional)* | Cualquier versión reciente | Clonar el repositorio desde GitHub y subir actualizaciones a `main`. |
| **Docker Desktop** *(opcional)* | Opcional si no se quiere instalar Node.js | Levantar el prototipo empaquetado sobre Nginx con `Dockerfile` y `compose.yaml`. |
| **Supabase / PostgreSQL 16+** *(solo para la BD inicial)* | Cuenta en Supabase o PostgreSQL 16 local | Ejecutar el script `schema_database_alojamanta_postgresql.sql` y revisar las 27 tablas. |

---

### 3. Cómo Está Organizado el Código Fuente y sus Componentes

El proyecto sigue una estructura directa y ordenada dentro de `src/`, separando las pantallas principales, los datos del catastro de Manta, los módulos de negocio (`features/`) y la capa de almacenamiento local (`infrastructure/`):

#### 3.1. Archivos Raíz de Configuración

| Archivo / Carpeta | Función dentro del prototipo |
| :--- | :--- |
| `index.html` | Documento base HTML donde React monta la aplicación (`<div id="root">`). |
| `package.json` y `package-lock.json` | Declaran las dependencias exactas (`react`, `leaflet`, `vite`, `tailwindcss`, `vitest`, `playwright`) y los scripts de desarrollo, compilación y pruebas. |
| `vite.config.ts` | Configuración del servidor local y compilador Vite. Define el puerto local por defecto **`8443`**, el alias `@` hacia `src/` y la variable de entorno **`APP_BASE_PATH`** para que el sitio funcione tanto en raíz (`/`) como en la subcarpeta `/Prototipo_BookingHotelero/` de GitHub Pages. |
| `.figma/make/site.json` | Archivo JSON de metadatos del sitio que importa `vite.config.ts` al arrancar y compilar (es indispensable conservarlo dentro del repositorio y del `.zip`). |
| `tsconfig.json` | Reglas de tipado estricto de TypeScript. |
| `public/` y `src/assets/` | Recursos estáticos, incluyendo la fotografía real de Playa El Murciélago (`manta-playa-murcielago.jpg`) usada en la portada. |
| `Dockerfile`, `compose.yaml` y `deploy/nginx.conf` | Configuración lista para compilar la aplicación y servir la carpeta `dist/` detrás de Nginx dentro de un contenedor Docker. |
| `.github/workflows/deploy.yml` | Flujo de GitHub Actions que compila y publica el prototipo en GitHub Pages. |

#### 3.2. Componentes y Módulos dentro de `src/`

| Archivo / Módulo | Qué hace exactamente en el prototipo |
| :--- | :--- |
| `src/main.tsx` y `src/index.css` | Punto de arranque de React y hoja de estilos principal (Tailwind CSS v4, variables de tema Claro/Oscuro y reglas `@media print` que ajustan el Voucher de reserva para que siempre se imprima en una sola hoja PDF). |
| `src/GuestPage.tsx` | **Portal Público del Huésped:** portada con buscador por zonas y puntos de interés de Manta, filtros por parroquia/estrellas/servicios, ficha del alojamiento estilo OTA (barra de anclas fija, mosaico fotográfico con visor lightbox sincronizado con la galería del hotel, disponibilidad y planes Flexible/No Reembolsable priorizados, comentarios, alrededores reales, normas y FAQ), modal de reserva en 3 pasos (*Datos y Tarifa → Pago Directo con los métodos configurados por el hotel → Voucher Oficial*), panel de reservas del cliente y descarga PDF. |
| `src/MantaMapModal.tsx` | **Mapa Interactivo de Manta:** construido con `Leaflet`, muestra pines con precios por noche de los alojamientos, puntos de referencia turísticos (Aeropuerto MEC, Terminal, Mall del Pacífico y playas) y permite alternar entre vista dividida, solo mapa, callejero y satélite. |
| `src/AuthPage.tsx` | **Pantalla de Acceso y Roles:** gestiona el ingreso de huéspedes y de los 5 perfiles internos de prueba (`superadmin`, `admin`, `manager`, `receptionist` y `auditor`) con registro de eventos en la bitácora de auditoría local. |
| `src/App.tsx` | **Consola Administrativa y Panel Hotelero:** controla la navegación principal, la barra lateral fija (siempre visible sin tener que bajar toda la pantalla), el selector multi-hotel (`Mi Hotel`), el interruptor global de IVA (`15 % normal` ↔ `8 % feriado`), el CRUD de los 116 hoteles con **autocompletado inteligente por RUC**, la configuración de **métodos de pago propios por hotel** (`hotel_metodo_pago`, sin retención ni tarjeta virtual), la gestión de galería, usuarios y vistas de métricas/auditoría. |
| `src/mantaHotels.ts` y `src/hotelData.ts` | Contienen el catálogo oficial de los **116 alojamientos de Manta** (cruzando el catastro 2026 con las direcciones, referencias y teléfonos reales de BanEcuador 2025, sin datos ficticios), sus 348 ofertas de habitación, los perfiles de métodos de pago por hotel (`HotelPaymentConfig`), las funciones de cálculo de distancia GPS y los registros de auditoría/errores locales. |
| `src/features/reservations/` | Lógica completa del ciclo de vida de reservas (`types.ts`, `status.ts`, `workflow.ts`, `availability.ts`, `deadlines.ts`, `operations.ts`) y pantallas operativas del hotel (`OperationsViews.tsx`, `ReservationDialog.tsx`, `ReservationSummary.tsx`, `ArrivalTimeSettings.tsx`). |
| `src/features/payments/` y `src/PaymentLinkModal.tsx` | Formularios y modal de recepción (`ReceptionModal.tsx`, `ReceptionForms.tsx`, `receipts.ts`) para confirmar cobros directos al hotel (pasarela propia, billeteras, transferencia bancaria validada o pago presencial en mostrador, sin retención ni VCC) y anotar el número de comprobante comercial propio del hotel. |
| `src/features/messaging/` | **Centro de Mensajería Interna** (`messagingStore.ts` y `MessagingComponents.tsx`): burbuja flotante estilo Messenger para el huésped y bandeja de entrada para Recepción, Administrador del Hotel y Superadministrador, con separación entre *Canal de Reserva* (solo activo si existe reserva, con alerta de problema y escalamiento) y *Canal de Soporte*. |
| `src/infrastructure/` | Repositorios locales sobre `localStorage` (`localGuestReservationRepository.ts`, `localRoomAvailabilityRepository.ts`, `localArrivalTimeRepository.ts` y `resetLocalOperations.ts`). Están aislados a propósito para poder sustituirlos por llamadas a la futura API de Python/FastAPI sin tocar los componentes visuales. |
| `src/i18n.ts` | Diccionario bilingüe (`Español` / `Inglés`) con 1.765 claves verificadas y helpers de formato de fechas y moneda. |

---

### 4. Cómo Levantar el Prototipo en una Computadora Local

#### 4.1. Opción 1 — Ejecución Directa con Node.js (Recomendada)

```powershell
# 1. Clonar el repositorio desde GitHub (o descomprimir el archivo ZIP entregado)
git clone https://github.com/lenekerc98/Prototipo_BookingHotelero.git
cd Prototipo_BookingHotelero

# 2. Instalar todas las dependencias definidas en package-lock.json
npm install

# 3. Levantar el servidor local de desarrollo
npm run dev
```

Una vez ejecutado `npm run dev`, Vite levantará el prototipo en la dirección:
- **`http://127.0.0.1:8443`**

Otros comandos útiles ya configurados en `package.json`:

```powershell
# Verificar que no existan errores de tipos TypeScript
npm run typecheck

# Ejecutar pruebas unitarias con Vitest
npm test

# Generar el compilado optimizado de producción (carpeta dist/)
npm run build

# Previsualizar localmente la carpeta dist/ compilada
npm run preview
```

#### 4.2. Opción 2 — Ejecución con Docker (Sin instalar Node.js)

```powershell
docker compose up --build
```
Docker compila el proyecto con Node 22 en una primera etapa y luego sirve los archivos estáticos compilados mediante Nginx usando `deploy/nginx.conf`.

---

### 5. Cómo Está Habilitado y Publicado en GitHub Pages

Para que cualquier evaluador, hotelero o interesado pueda probar el prototipo directamente desde su navegador sin instalar nada en su equipo, lo tenemos desplegado en línea en:

👉 **https://lenekerc98.github.io/Prototipo_BookingHotelero/**

#### 5.1. Cómo funciona internamente esta publicación

1. **Rama principal (`main`):** Todo el código actualizado del prototipo vive en la rama `main` del repositorio `lenekerc98/Prototipo_BookingHotelero`.
2. **Flujo de GitHub Actions (`.github/workflows/deploy.yml`):** El repositorio cuenta con un workflow llamado **`Deploy demo manually to GitHub Pages`** configurado con disparador manual (`workflow_dispatch`) para controlar exactamente en qué momento se actualiza la versión pública.
3. **Ajuste de subruta (`APP_BASE_PATH`):** Como GitHub Pages sirve el sitio dentro de una subcarpeta (`/Prototipo_BookingHotelero/`) y no en la raíz de un dominio propio, el workflow le pasa a Vite la variable de entorno:
   ```yaml
   APP_BASE_PATH: /${{ github.event.repository.name }}/
   ```
   En `vite.config.ts`, esa variable configura la propiedad `base`, asegurando que todos los archivos compilados (`.js`, `.css` y la foto de portada `manta-playa-murcielago.jpg`) carguen correctamente sin errores `404`.
4. **Compilación y publicación automática de artefactos:** El runner de GitHub Actions (`ubuntu-latest`) instala Node.js 22, corre `npm ci`, ejecuta `npm run build` para generar la carpeta `./dist`, sube `./dist` con `actions/upload-pages-artifact@v3` y lo publica en el entorno `github-pages` mediante `actions/deploy-pages@v4`.

#### 5.2. Cómo actualizar la página de GitHub Pages cuando se suben cambios nuevos

1. Subir los cambios locales a GitHub en la rama principal:
   ```powershell
   git add .
   git commit -m "Actualización del prototipo"
   git push origin main
   ```
2. Entrar a la pestaña **Actions** del repositorio en GitHub:  
   `https://github.com/lenekerc98/Prototipo_BookingHotelero/actions`
3. Seleccionar a la izquierda **`Deploy demo manually to GitHub Pages`**.
4. Pulsar **`Run workflow`**, verificar que esté marcada la rama **`main`** y confirmar con el botón verde **`Run workflow`**.
5. En aproximadamente 1 minuto el proceso termina en verde y el enlace `https://lenekerc98.github.io/Prototipo_BookingHotelero/` queda actualizado (recomendable recargar con `Ctrl + Shift + R` para evitar caché anterior del navegador).

---

### 6. Almacenamiento Local del Prototipo (`localStorage`) y Reinicio de Pruebas

Mientras se construye el backend en Python + Supabase, el prototipo guarda las pruebas dentro del navegador del usuario en `localStorage` (por ejemplo: el listado editable de hoteles `hoteldirekt.hotels.manta_116`, reservas creadas, hilos de mensajería, bitácora de auditoría, tema visual `alojamanta.theme.v2` y estado del IVA 8%/15%).

- **Ventaja en demostraciones:** Si creas una reserva como huésped en el portal público, inmediatamente puedes iniciar sesión como Administrador de Hotel o Recepcionista en el mismo navegador y ver esa reserva real reflejada en la bandeja, validar el pago y responderle por el chat interno.
- **Cómo limpiar los datos de prueba:** Desde el panel de Superadministrador existe el botón **`Restaurar listado original`** para los hoteles, o se puede limpiar el `localStorage` desde las herramientas del navegador (*F12 → Application → Local Storage → Clear*) para dejar el prototipo desde cero.

---

### 7. Despliegue de la Base de Datos Inicial en Supabase (PostgreSQL 16+)

Aunque el prototipo web corre de forma autónoma en el navegador, la **base de datos inicial completa** ya está construida y verificada en un único archivo SQL maestro: **`8.schema_database_alojamanta_postgresql.sql`** (*2.206 líneas*, incluido también en el repositorio como `schema_database_alojamanta_postgresql.sql`).

#### 7.1. Cómo cargarla en Supabase (Plataforma objetivo del proyecto)

1. Crear un proyecto en **Supabase** (motor PostgreSQL 16+).
2. Abrir la sección **SQL Editor** en el panel izquierdo de Supabase y pulsar **New query**.
3. Copiar y pegar el contenido completo de `8.schema_database_alojamanta_postgresql.sql` y ejecutar con **Run**.
4. El script crea automáticamente las extensiones (`uuid-ossp`, `pgcrypto`), las **27 tablas** (345 columnas y 46 llaves foráneas, incluyendo `hotel_metodo_pago` para cobro directo sin retención), índices, triggers, las **6 vistas analíticas BI** y realiza la carga inicial real del catastro de Manta junto con los métodos de pago base de los 116 hoteles.

#### 7.2. Alternativa en PostgreSQL 16 Local (`psql`)

```powershell
createdb -U postgres -E UTF8 alojamanta_db
psql -U postgres -d alojamanta_db -f 8.schema_database_alojamanta_postgresql.sql
```

#### 7.3. Consulta Rápida de Verificación de Carga

```sql
SELECT
    (SELECT COUNT(*) FROM parroquia_manta)      AS parroquias,          -- 7
    (SELECT COUNT(*) FROM rol)                  AS roles_rbac,          -- 6
    (SELECT COUNT(*) FROM empresa_propietaria)  AS empresas_ruc,        -- 111 (id_empresa 1..111)
    (SELECT COUNT(*) FROM hotel)                AS hoteles_manta,       -- 116 (id_hotel 1..116)
    (SELECT COUNT(*) FROM tipo_habitacion)      AS tipos_habitacion,    -- 348
    (SELECT COUNT(*) FROM hotel_metodo_pago)    AS metodos_pago_hotel;  -- >= 232 (medios activos por hotel)
```

---

### 8. Paso a la Siguiente Fase (Conexión al Producto Final)

Una vez validado este prototipo y aprobada la arquitectura del Entregable 2, la transición hacia el producto en producción no requiere rehacer la interfaz ni la base de datos:
1. **Frontend:** Se despliega este mismo código React/Vite en **Vercel** (o Render Static) apuntando al dominio propio (`alojamanta.ec`).
2. **Backend:** Se implementan los endpoints REST en **Python (FastAPI)** alojados en **Render** (`api.alojamanta.ec`), reemplazando los repositorios locales de `src/infrastructure/` por peticiones HTTP con JWT hacia FastAPI.
3. **Base de Datos y Archivos:** El backend en Python se conecta directamente al proyecto de **Supabase PostgreSQL 16+** donde ya corre `schema_database_alojamanta_postgresql.sql`, utilizando **Supabase Storage** para fotos y comprobantes de transferencia.
