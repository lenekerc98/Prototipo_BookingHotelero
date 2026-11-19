file_path = r'c:\Users\leneker\OneDrive\Neil\Prototipo_Sistema de reservas hoteleras\src\GuestPage.tsx'
with open(file_path, 'r', encoding='utf-8') as f:
    text = f.read()

bad = """            <div className="flex items-center gap-2 flex-wrap">
              {onOpenMap && (
                <button
                  type="button"
                  onClick={() => onOpenMap()}
                  className="px-3 py-1.5 rounded-lg bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1.5 shadow-xs transition-all cursor-pointer hover:scale-105"
                  title="Explorar todos los alojamientos en el plano interactivo de Manta"
                >
                  <span>🗺️</span>
                  <span>Ver en Plano ({results.length})</span>
                </button>
              )}
              <div className="flex gap-1.5 text-xs">
                <span className="text-slate-400 self-center">Ordenar:</span>
              {[{ k: "rating" as const, l: "Valoración" }, { k: "price" as const, l: "Precio" }].map(s => (
                <button key={s.k} onClick={() => setSortBy(s.k)} className="px-3 py-1.5 rounded-lg font-semibold border transition-all" style={{ background: sortBy === s.k ? "#f59e0b" : "#fff", color: sortBy === s.k ? "#0c1220" : "#64748b", borderColor: sortBy === s.k ? "#f59e0b" : "#e2e8f0" }}>{s.l}</button>
              ))}
            </div>
          </div>"""

good = """            <div className="flex items-center gap-2 flex-wrap">
              {onOpenMap && (
                <button
                  type="button"
                  onClick={() => onOpenMap()}
                  className="px-3 py-1.5 rounded-lg bg-amber-500 hover:bg-amber-400 text-slate-950 font-bold text-xs flex items-center gap-1.5 shadow-xs transition-all cursor-pointer hover:scale-105"
                  title="Explorar todos los alojamientos en el plano interactivo de Manta"
                >
                  <span>🗺️</span>
                  <span>Ver en Plano ({results.length})</span>
                </button>
              )}
              <div className="flex gap-1.5 text-xs">
                <span className="text-slate-400 self-center">Ordenar:</span>
                {[{ k: "rating" as const, l: "Valoración" }, { k: "price" as const, l: "Precio" }].map(s => (
                  <button key={s.k} onClick={() => setSortBy(s.k)} className="px-3 py-1.5 rounded-lg font-semibold border transition-all" style={{ background: sortBy === s.k ? "#f59e0b" : "#fff", color: sortBy === s.k ? "#0c1220" : "#64748b", borderColor: sortBy === s.k ? "#f59e0b" : "#e2e8f0" }}>{s.l}</button>
                ))}
              </div>
            </div>
          </div>"""

assert bad in text, "Bad snippet not found"
text = text.replace(bad, good, 1)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Fixed JSX div tags successfully!")

