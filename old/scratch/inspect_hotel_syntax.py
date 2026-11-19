import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\mantaHotels.ts'
with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# Pattern for hotel objects in MANTA_HOTELS
# Let's inspect how tags and amenities are defined in the first 2 hotels
samples = re.findall(r'"name":\s*"([^"]+)",[\s\S]*?"tags":\s*\[(.*?)\][\s\S]*?"amenities":\s*\[(.*?)\]', content[:4000])
for s in samples[:2]:
    print(f"Hotel: {s[0]}")
    print(f"Tags: {s[1]}")
    print(f"Amenities: {s[2]}")

