import re

with open(r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\mantaHotels.ts', 'r', encoding='utf-8') as f:
    text = f.read()

amenities = re.findall(r'"amenities":\s*\[(.*?)\]', text, re.DOTALL)
tags = re.findall(r'"tags":\s*\[(.*?)\]', text, re.DOTALL)

all_a = {}
for a_block in amenities:
    for item in re.findall(r'"([^"]+)"', a_block):
        all_a[item] = all_a.get(item, 0) + 1

all_t = {}
for t_block in tags:
    for item in re.findall(r'"([^"]+)"', t_block):
        all_t[item] = all_t.get(item, 0) + 1

print('Top amenities:')
for k, v in sorted(all_a.items(), key=lambda x: -x[1])[:20]:
    print(f" - {k}: {v}")

print('\nTop tags:')
for k, v in sorted(all_t.items(), key=lambda x: -x[1])[:15]:
    print(f" - {k}: {v}")

