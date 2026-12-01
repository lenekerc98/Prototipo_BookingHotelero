# 🏨 Plataforma de Booking & Gestión de Operaciones Hoteleras (Manta)

![React 19](https://img.shields.io/badge/React_19-20232A?style=for-the-badge&logo=react&logoColor=61DAFB)
![TypeScript](https://img.shields.io/badge/TypeScript_5.7-3178C6?style=for-the-badge&logo=typescript&logoColor=white)
![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS_4-06B6D4?style=for-the-badge&logo=tailwindcss&logoColor=white)
![Leaflet](https://img.shields.io/badge/Leaflet_Maps-199900?style=for-the-badge&logo=leaflet&logoColor=white)
![Playwright](https://img.shields.io/badge/Playwright_E2E_&_Vitest-2EAD33?style=for-the-badge&logo=playwright&logoColor=white)

Aplicación web moderna de **Reservas Hoteleras y Recepción Operativa** diseñada con arquitectura modular por dominios (*Feature-Sliced / Clean Architecture*). Integra exploración geográfica de hoteles en Manta con **Leaflet**, motor de disponibilidad de inventario en tiempo real, flujo completo de *Check-in / Recepción*, enlaces de pago, control de políticas de llegada (*deadlines*) y mensajería bidireccional entre huésped y recepción.

---

## ✨ Características Principales

- **🗺️ Exploración Geográfica Interactiva (`MantaMapModal.tsx`, `mantaHotels.ts`):**
  - Mapa interactivo con ubicación de hoteles en Manta (zona Playa El Murciélago y circuito turístico), tarifas, disponibilidad y catálogo detallado de habitaciones (`roomCatalog.ts`).
- **📅 Motor de Reservas, Disponibilidad y Políticas de Llegada:**
  - Gestión de estados de reserva (`workflow.ts`, `status.ts`, `availability.ts`), ventanas de tiempo límite (*deadlines*) y configuración de horarios de llegada (`ArrivalTimeSettings.tsx`, `arrivalPolicy.ts`).
- **💳 Módulo de Pagos, Enlaces de Cobro y Recepción (`PaymentLinkModal.tsx`, `ReceptionModal.tsx`):**
  - Generación de links de pago, validación de comprobantes (`receipts.ts`) y formularios operativos de recepción hotelera (`ReceptionForms.tsx`, `OperationsViews.tsx`).
- **💬 Mensajería Integrada Huésped ↔ Recepción (`MessagingComponents.tsx`, `messagingStore.ts`):**
  - Canal de comunicación directo dentro de la reserva para solicitudes especiales, confirmación de arribo y soporte.
- **🧪 Calidad de Software & Testing Automatizado (`QA Pipeline`):**
  - Suite completa de pruebas unitarias con **Vitest**, pruebas End-to-End (E2E) en navegador real con **Playwright**, análisis estático ultrarrápido con **Oxlint** y formateo con **Oxfmt**.

---

## 🏗️ Diagrama de Arquitectura Modular

```mermaid
flowchart TD
    UI["React 19 + TypeScript + Tailwind 4"] --> MAP["MantaMapModal (Leaflet)"]
    UI --> FEAT["Features por Dominio"]
    subgraph Domain["Capa de Dominio & Reglas"]
        FEAT --> RES["Reservas, Disponibilidad y Deadlines"]
        FEAT --> PAY["Pagos, Enlaces de Cobro y Recepción"]
        FEAT --> MSG["Mensajería Huésped <-> Recepción"]
    end
    RES --> REPO["Patrón Repositorio (Infrastructure)"]
    PAY --> REPO
    MSG --> REPO
    QA["QA Pipeline (Vitest + Playwright E2E + Oxlint)"] -.->|"Verifica"| UI
```

```text
src/
├── app/
│   ├── roomCatalog.ts                # Catálogo de habitaciones, tarifas y capacidades
│   ├── reservations.ts               # Lógica central de reservas
│   ├── arrivalPolicy.ts              # Reglas de negocio para horarios de check-in
│   └── useGuestReservations.ts       # Hook reactivo de gestión de reservas
├── features/
│   ├── reservations/                 # Flujo de reserva, disponibilidad, deadlines y vistas operativas
│   ├── payments/                     # Comprobantes, recepción y validación de pagos
│   └── messaging/                    # Chat y notificaciones entre huésped y hotel
├── infrastructure/
│   ├── localGuestReservationRepository.ts  # Persistencia desacoplada mediante patrón Repositorio
│   ├── localRoomAvailabilityRepository.ts  # Control transaccional de inventario local
│   └── localArrivalTimeRepository.ts
└── MantaMapModal.tsx & PaymentLinkModal.tsx
```

---

## 🛠️ Stack Tecnológico & Herramientas de QA

- **Frontend Core:** React 19, TypeScript 5.7, Vite 8, Tailwind CSS 4
- **Cartografía:** Leaflet 1.9
- **Testing & Calidad:** Playwright (E2E), Vitest (Unit Testing), Oxlint, Oxfmt
- **CI/CD:** GitHub Actions para despliegue automatizado en GitHub Pages

---

## 🚀 Instalación y Comandos

```bash
git clone https://github.com/lenekerc98/Prototipo_BookingHotelero.git
cd Prototipo_BookingHotelero

npm install
npm run dev
```

### Comandos de Calidad y Testing (QA)
```bash
npm run qa          # Ejecuta Typecheck (TSC) + Linter (Oxlint) + Unit Tests (Vitest) + Build
npm run test:e2e    # Ejecuta pruebas End-to-End con Playwright en Chromium
```

---

## 👨‍💻 Autor

**Ing. Leneker Neil Cedeño Zambrano**  
*Ingeniero de Software — Full-Stack Developer*  
[LinkedIn](https://www.linkedin.com/in/lenekerc98/) • [GitHub](https://github.com/lenekerc98)
