with open(r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx', 'r', encoding='utf-8') as f:
    text = f.read()

# Let's verify presence of key sections
targets = [
    "function ResultsView({ params, onChange, onSearch, onSelect, onOpenMap }: { params: SearchParams; onChange: (p: SearchParams) => void; onSearch: () => void; onSelect: (h: Hotel) => void; onOpenMap?: (hotelId?: string) => void }) {",
    "function HotelCard({ hotel, nights, onSelect, onOpenMap }: { hotel: Hotel; nights: number; onSelect: () => void; onOpenMap?: (hotelId: string) => void }) {",
    "function HotelDetail({ hotel, params, onBack, onBook, onOpenMap }: { hotel: Hotel; params: SearchParams; onBack: () => void; onBook: (r: RoomOffer) => void; onOpenMap?: (hotelId: string) => void }) {",
    "function ModalReserva({",
    "export function InvoiceModal({ res, onClose }: { res: MyReservation; onClose: () => void }) {"
]

for i, t in enumerate(targets):
    print(f"Target {i+1} found:", t in text)

