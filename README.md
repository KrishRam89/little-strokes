# Ethi Typing App 🚗🐑🎨

An open-source, toddler-safe macOS keyboard playground that lets little hands type freely without accidentally switching apps or deleting files — while turning every typing session into **replayable animations** and **print-ready abstract art** based on how their hands moved across the keyboard.

---

## Features

- **Toddler-Safe macOS Lockdown**
  - Uses a system-level `CGEventTap` + macOS Kiosk presentation mode across **all connected displays**.
  - Blocks `Cmd+Tab`, `Cmd+Q`, `Cmd+Space` (Spotlight), `Cmd+Delete`, Mission Control, Force Quit, the Dock, Menu Bar, and media/function keys.
  - **Note on macOS hardware:** The physical Power / Touch ID button is hardware-controlled by macOS and cannot be blocked by software (pressing it safely locks the screen).

- **Two Reliable Parent Exits**
  - Type **`exit`** in sequence (case-insensitive, resilient to prior toddler mashing), **OR**
  - Press **`Ctrl + Option + Cmd + Q`** (`⌃⌥⌘Q`) to exit immediately.
  - Exited `"exit"` keystrokes are automatically trimmed from the saved session so the replay and artwork remain 100% pure toddler typing.

- **Playful Animated World & Synthesized Sounds**
  - **Jumping Letter Characters:** Every key launches a cartoon letter with googly eyes, kicking arms/legs, squash-and-stretch bounce physics, confetti bursts, and a warm pentatonic marimba note.
  - **Cars, Sheep & Animal Surprises:** Zero external audio assets — all sounds are synthesized in real time with `AVAudioEngine`:
    - `C` / `C+A` / `Space` → Zooming **Car** (*Vroom! Beep-Beep!*)
    - `S` / `S+H` / Palm Smash → Bouncy **Fluffy Sheep** & **Sheep Flock** (*Baaaa!*)
    - `F` / `F+T` → **Fire Truck** (*Wee-Ooo!*)
    - `B` / `B+U` → **Happy Bus** (*Honk-Honk!*)
    - `T` / `T+R` → **Choo-Choo Train** (*Choo-Choo!*)
    - `M` / `M+O` → **Cow** (*Moooo!*), `Q` / `Q+U` → **Duck** (*Quack-Quack!*), `D` / `D+O` → **Puppy** (*Woof!*), `K` / `M+E` → **Kitty** (*Meow!*), `G` / `R+I` → **Frog** (*Ribbit!*), `L` → **Lion** (*Roar!*), `E` → **Elephant** (*Pawooo!*)
    - **Multi-key toddler palm smashes** automatically trigger vehicle & animal parades!

- **Local Session Storage & Replay Studio**
  - Every session is saved locally as JSON in `~/Library/Application Support/EthiTypingApp/Sessions/`.
  - Replay any session at `0.5×`, `1×`, `2×`, or `4×` speed with a live **keyboard heatmap & hand-movement trail**.

- **Generative Abstract Art Studio**
  - Maps physical Mac keyboard `(x, y)` coordinates, typing velocity, pauses, palm smashes, and hand leaps into **5 distinct generative art styles**:
    1. **Kinetic Ribbons** — calligraphic hand trails modulated by typing speed
    2. **Constellation Web** — celestial network connecting leaps and chord bursts
    3. **Watercolor Blooms** — layered organic ink washes & velocity splatter
    4. **Bauhaus Rhythm** — modernist geometry driven by left-hand vs. right-hand balance
    5. **Topographic Waves** — elevation contours rising from favorite keyboard hotspots
  - 6 curated color palettes, optional archival **Gallery Mat Frame & Plaque**, infinite seed variations, and **3000×2000 print-ready PNG export**.

---

## Requirements

- **macOS 14 (Sonoma) or newer**
- **Swift 5.9+** (Xcode or macOS Command Line Tools)

## Quick Start

### 1. Build the macOS `.app` bundle
```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
```

### 2. Launch the app
```bash
open dist/EthiTypingApp.app
```
(You can drag `dist/EthiTypingApp.app` into `/Applications` if you'd like!)

### 3. Grant Accessibility Permission (for full system shortcut lockdown)
1. Click **Open Accessibility Settings** inside the app (or go to **System Settings → Privacy & Security → Accessibility**).
2. Enable **Ethi Typing App**.
3. The shield icon turns green (**Full System Lock Ready**).

### Run Unit Tests
```bash
swift test
```

---

## Privacy

100% offline and local-first. Zero telemetry, zero analytics, zero network calls. All recorded typing sessions and exported artworks stay exclusively on your Mac.

## License

MIT License — see [LICENSE](LICENSE).
