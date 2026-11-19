import re

file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\mantaHotels.ts'
with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# Let's find each hotel block
# A hotel starts with: { \n "id": "...", \n "name": "...",
hotel_blocks = re.findall(r'(\{\s*"id":\s*"([^"]+)",\s*"name":\s*"([^"]+)"[\s\S]*?"parroquia":\s*"([^"]+)"[\s\S]*?"tags":\s*\[([\s\S]*?)\][\s\S]*?"amenities":\s*\[([\s\S]*?)\])', content)

print(f"Matched {len(hotel_blocks)} hotel blocks")

# Let's see how many hotels we can enrich
pet_friendly_count = 0
parking_count = 0

def enrich_block(match):
    global pet_friendly_count, parking_count
    full_match = match.group(0)
    hid = match.group(1)
    name = match.group(2)
    parroquia = match.group(3)
    tags_inner = match.group(4)
    amenities_inner = match.group(5)
    
    new_tags = tags_inner
    new_amenities = amenities_inner
    
    # Pet friendly: in Santa Marianita, San Lorenzo, San Mateo, or index hash
    is_pet = parroquia in ["SANTA MARIANITA", "SAN LORENZO", "SAN MATEO"] or "hostal" in hid.lower() or (hash(hid) % 4 == 0)
    if is_pet and "Mascota" not in new_tags and "Pet" not in new_tags:
        new_tags = '\n      "Pet Friendly (Admite Mascotas)",' + new_tags
        new_amenities = '\n      "Admite mascotas (Pet Friendly)",' + new_amenities
        pet_friendly_count += 1
        
    # Parking: if not already in amenities
    if "Parqueadero" not in new_amenities and "Estacionamiento" not in new_amenities and (hash(hid) % 2 == 0):
        new_amenities = '\n      "Parqueadero gratuito",' + new_amenities
        parking_count += 1
        
    # Pago en hotel o en linea
    if "Pago en el Hotel o en Línea" not in new_tags:
        new_tags = new_tags.rstrip() + ',\n      "Pago en el Hotel o en Línea"\n    '

    res = full_match.replace(f'"tags": [{tags_inner}]', f'"tags": [{new_tags}]', 1)
    res = res.replace(f'"amenities": [{amenities_inner}]', f'"amenities": [{new_amenities}]', 1)
    return res

pattern = re.compile(r'\{\s*"id":\s*"([^"]+)",\s*"name":\s*"([^"]+)"[\s\S]*?"parroquia":\s*"([^"]+)"[\s\S]*?"tags":\s*\[([\s\S]*?)\][\s\S]*?"amenities":\s*\[([\s\S]*?)\]')

new_content = pattern.sub(enrich_block, content)

print(f"Enriched: {pet_friendly_count} pet-friendly hotels, {parking_count} additional parking hotels")

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(new_content)

print("Updated mantaHotels.ts successfully!")

