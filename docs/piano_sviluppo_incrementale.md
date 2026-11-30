# Piano di Sviluppo Professionale — Ortobio (Fondamenta → Vertical Slice → Espansione → Polish)

Seguendo le best practice di produzione indie per farming sim in **Godot 4**, dividiamo lo sviluppo in **4 fasi strutturate a micro-milestone**: prima costruiamo **le fondamenta architetturali** (`GameState`, `SaveManager`, `SceneManager`, `InventoryManager`), poi completiamo un **Vertical Slice giocabile** con tutto il loop chiuso, e solo dopo **scaliamo i contenuti** senza mai dover riscrivere codice.

```mermaid
flowchart LR
    F0["Fase 0 (Fatta ✅)<br/>Prototipo Campo<br/>v0.1 · v0.2a"] --> F1["Fase 1 (Fatta ✅)<br/>Fondamenta Godot 4<br/>v0.2b"]
    F1 --> F2["Fase 2 (Fatta ✅)<br/>Vertical Slice<br/>v0.3a – v0.3d"]
    F2 --> F3["Fase 3 — Alpha (Prossima)<br/>Espansione Contenuti<br/>v0.4a – v0.4d"]
    F3 --> F4["Fase 4 — Beta & Polish<br/>Atmosfera, UI & Android<br/>v0.5"]
```

---

## Fase 0 — Prototipo Campo & Agronomia Base *(Completata ✅)*

- **`v0.1` ✅:** Griglia verticale `10×30`, autotiling arrotondato 3D stile *Stardew Valley*, 3 semi opposti, clima senza stress mortale da caldo, contadino dettagliato `24×28` con coda azioni e animazioni per strumento all'arrivo.
- **`v0.2a` ✅:** Simulazione `N-P-K` lenta e nascosta di default, produttività reale in pezzi, **Piselli**, **Trifoglio** (concime verde interrabile con la Vanga), **Compost**, **Sonda Analisi Suolo**, vista cromatica `N-P-K` e stile visivo della terra concimata.

---

## Fase 1 — Fondamenta Architetturali *(Completata ✅)*

### `v0.2b` ✅ — Scheletro Professionale (`GameState`, `SaveManager`, `SceneManager`, `InventoryManager`)
*Obiettivo: spostare tutti i dati fuori dalle singole scene prima di costruire Mercato, Casa e Mappa, così ogni meccanica futura nasce già persistente e multi-schermata.*
- **`GameState` (Autoload):** unico stato persistente del mondo (`TimeWeatherManager`, dizionario dei Campi `Campo #1` già predisposto per `#2/#3`, monete, progressione contadino, livello villaggio).
- **`InventoryManager` (in `GameState`):** Hotbar 6 slot + Zaino 24 slot stile *Minecraft* per **Semi**, **Raccolti con Freschezza/Scadenza** (se scadono diventano *Scarti Vegetali*), **Concimi**, **Attrezzi con Durabilità** e **Materiali**.
- **`SaveManager` (Autoload):** pattern `to_dict()` / `from_dict()` per salvare e ricaricare su JSON locale (`user://savegame.json`) l'intero stato del gioco, testato con unit test automatici.
- **`SceneManager` (Autoload):** cambio schermata fluido con **Pausa Intelligente** centralizzata (`Campo` ↔ `Mappa` ↔ `Casa` ↔ `Mercato`).

---

## Fase 2 — Vertical Slice Giocabile *(Tutto il Loop Chiuso in Miniatura)*

*Riduciamo l'ampiezza (5 colture, 1 campo, 1 villaggio Lv. 1→2), ma colleghiamo tutti i pilastri del gioco da inizio a fine.*

### `v0.3a` ✅ — Mappa Generale, Casa Base, Riepilogo Serale & Zaino Vivo
- **Mappa Generale** illustrata 16-bit stile *Stardew Valley* con **pan & zoom** (**Casa**, **Campo #1**, **Villaggio/Mercato**, zone future) e Pausa Intelligente.
- **Casa base** con il nostro contadino, il **Letto** (schermata **Riepilogo Giornaliero** + salvataggio automatico) e il **Barometro** (previsione meteo di domani con consiglio agronomico).
- **Zaino Vivo:** raccolti con **Freschezza**, possibilità di **Mangiare i raccolti** per ricaricare Energia (`+10/+20`), **Sonda Analisi Suolo** rimossa dalla dotazione iniziale (acquistabile più avanti).
- *(Prossimo polish / integrazione)*: **Stradina + piccolo trattore** in cima al campo (animazione ~1–2s di salita + scelta destinazione tra orti della zona e Mappa Generale); struttura **Zone sulla Mappa → fino a 3 Orti/Recinti** (prima sbloccati, poi acquistati).

### `v0.3b` ✅ — Villaggio Navigabile, La Tua Bancarella, Domanda & Offerta, Clienti NPC & Riparazione Attrezzi
- **Villaggio `16×16` navigabile a piedi** (piazza in ciottolato dorato, pozzo, casette, laghetto, pathfinding BFS, trattorino a nord, 5 NPC cliccabili).
- **La Tua Bancarella** con **Cassette di Legno** potenziabili (Banco `Lv. 1→4`: da 3 a 9 cassette; Cassette `Lv. 1→4`: da 6 a 20 prodotti).
- **Domanda & Offerta giornaliera** (`0.75×` / `1.0×` / `1.3×` / `1.6×` con saturazione), **Clienti NPC** che comprano sia dal vivo in piazza sia a fine giornata (nel Riepilogo Serale), **Negozio Semi di Nonno Piero** (con rete **anti-soft-lock**), **Banco Riparazioni di Mastro Bruno** e vendita d'emergenza all'ingrosso (`80%`) da Gina.

### `v0.3c` ✅ — Rimedi Clima (`Costruisci` `1×1`) & Concimi Mirati `N / P / K`
- Modalità `Costruisci` sul Campo (già salvata da `SaveManager`): **Telo TNT**, **Campana di Vetro** (protezione gelo + velocità) e **Irrigatore Base (`3×3`)**.
- **Concimi semplici per `N-P-K`** (*Concime Foglie `N`*, *Concime Radici `P`*, *Concime Frutti / Cenere `K`*).

### `v0.3d` ✅ — Build del Contadino, Villaggio `Lv. 1 → Lv. 2`, Bacheca Ordini & Almanacco v1
- **XP & Punti Abilità** spendibili nelle **6 caratteristiche** (*Agilità*, *Destrezza*, *Resistenza*, *Agronomia*, *Selezione Semi*, *Commercio & Fattoria*) con **Talenti Lv. 5**.
- **Villaggio `Lv. 1 → Lv. 2`** (investimento in monete che apre **Bottega Agronomo** per Sonda/Telo TNT, **Fabbro Ferro**, **Falegname** e amplia la domanda del mercato; `0 NPC` fino al Lv. 3).
- **Bacheca Ordini settimanali** (zero penalità se scadono) e **Almanacco v1** (schede colture, meteo oggi/domani, collezione).

---

## Fase 3 — Alpha / Espansione Contenuti *(Scalare sul Motore Solido)*

### `v0.4a` — Bonifica Campo, 10–12 Colture (Piante Compagne) & Alberi (`Melo`, `Ulivo`)
- Bonifica progressiva (erba alta, rami, pietre → **Legna, Pietra, Fibre**).
- Espansione catalogo semi (incluse **Piante Compagne** leggere e facoltative) + primi alberi `2×2` (**Melo**, **Ulivo**) con potatura invernale e raccolta.

### `v0.4b` — Fattoria #1, Recinti Flood-Fill, Pollaio & Compostiera
- Sblocco **Fattoria #1** sulla Mappa: staccionate + calcolo area interna (**flood-fill**), **Pollaio + Galline**, **Compostiera** (Scarti + Pollina → Compost) e **Banco Fresco** in Bancarella.

### `v0.4c` — Mid-Game: Villaggio `Lv. 3`, Locanda (1° NPC), Eventi, Traguardi & Sagre
- **Locanda del Borgo** (reclutamento **1° NPC**: *Bracciante* o *Fattore* che cresce con l'esperienza), **Mercante Ambulante** (semi rari/varietà antiche), **Campo #2**.
- **Eventi Randomici** (*Carovana dei Mercanti*, *Rugiada Rigenerante*, *Settimana a Tema*), **Traguardi della Valle (Bundle)** e **Sagra di Fine Stagione (G.28)** con premio permanente **"Marchio del Borgo"**.

### `v0.4d` — Late-Game: Raffinazione, Villaggio `Lv. 4–5`, Casa *The Sims* & Serra
- **Frantoio, Cantina & Conserve** (prodotti senza scadenza ad alto valore) + **Scaffale Vasetti**, **Rastrelliera Bottiglie** e **Banco Specialità** in Bancarella + **Vigna**, **Api**, **Capre/Maiali/Mucche** + **Sonda `Lv. 2` (`3×3`)** + **NPC Artigiano & Venditore**.
- **Casa a blocchi stile *The Sims*** multi-piano (`+1/+2`) e **Sotterranei (`-1` Cantina, `-2` Conservazione fresca)** + **Serra Fredda**, **Tunnel Basso**, **Irrigazione a Goccia**.

---

## Fase 4 — Beta, Polish Visivo/UI & Lancio Android (`v0.5`)

- **Restyling Menu Inferiore (`ToolDock`):** interfaccia curata in pixel art / legno caldo e più comoda col pollice (categorie pulite Attrezzi / Semi / Concimi / Costruisci).
- **Atmosfera Viva & Stagioni:** animazione del **vento** sulle piante, **ombre delle nuvole** che scorrono sul campo, **ombre dinamiche orientate dal sole** dall'alba al tramonto, e dettagli stagionali ricchi (fiori, foglie che cadono, neve/brina).
- **Bilanciamento & Release Android:** test simulato dell'economia su più anni, audio ambientale/musica leggera, ottimizzazione touch su telefono reale ed export **APK/AAB Google Play**.
