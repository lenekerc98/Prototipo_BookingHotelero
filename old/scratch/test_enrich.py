import re
import json

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\mantaHotels.ts'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

# Let's count how many hotels we have
hotel_ids = re.findall(r'"id":\s*"([^"]+)"', text)
print(f"Total hotel IDs found: {len(hotel_ids)}")

