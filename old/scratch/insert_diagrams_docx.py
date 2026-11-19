import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH

doc_path = r"c:\Users\leneker\OneDrive\Neil\INFORME DE NECESIDAD\FRPB-DAS-PLANTILLA-ESPECIFICACION-DISENO_MODIFICADO.docx"
as_is_png = r"c:\Users\leneker\OneDrive\Neil\INFORME DE NECESIDAD\diagrama_as_is.png"
to_be_png = r"c:\Users\leneker\OneDrive\Neil\INFORME DE NECESIDAD\diagrama_to_be.png"

doc = docx.Document(doc_path)

# Let's locate "Diagrama AS-IS" and "Diagrama TO-BE"
p_as_is_idx = -1
p_to_be_idx = -1

for i, p in enumerate(doc.paragraphs):
    if "Diagrama AS-IS" in p.text and p_as_is_idx == -1:
        p_as_is_idx = i
    elif "Diagrama TO-BE" in p.text and p_to_be_idx == -1:
        p_to_be_idx = i

print(f"AS-IS paragraph: {p_as_is_idx}, TO-BE paragraph: {p_to_be_idx}")

# Under AS-IS, paragraph p_as_is_idx + 1:
# Insert description and picture
p_as_is_desc = doc.paragraphs[p_as_is_idx + 1]
p_as_is_desc.text = "El siguiente diagrama modela el flujo actual de reservas y operativa de mostrador en los establecimientos de Manta, evidenciando los canales manuales desconectados (WhatsApp, cuadernos de notas, Excel borrador y transferencias bancarias manuales) con sus puntos críticos de sobreventa y comisiones de OTAs:"

p_as_is_img = doc.paragraphs[p_as_is_idx + 2]
p_as_is_img.text = ""
p_as_is_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
run_as_is = p_as_is_img.add_run()
run_as_is.add_picture(as_is_png, width=Inches(6.2))

# Under TO-BE, paragraph p_to_be_idx + 1:
p_to_be_desc = doc.paragraphs[p_to_be_idx + 1]
p_to_be_desc.text = "El siguiente diagrama modela el flujo futuro implementado por la plataforma tecnológica centralizada, donde el motor de reservas online en React 19, la base de datos PostgreSQL 16+ con control transaccional ACID y las pasarelas locales (PayPhone y DeUna) automatizan la disponibilidad, cobranza y check-in express mediante Voucher con código QR:"

p_to_be_img = doc.paragraphs[p_to_be_idx + 2]
p_to_be_img.text = ""
p_to_be_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
run_to_be = p_to_be_img.add_run()
run_to_be.add_picture(to_be_png, width=Inches(6.2))

doc.save(doc_path)
print("Successfully inserted both diagrams into FRPB-DAS-PLANTILLA-ESPECIFICACION-DISENO_MODIFICADO.docx!")

