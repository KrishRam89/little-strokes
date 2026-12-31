# Ethi Typing App 🌙🐑🚗🎨

An open-source, **child-development-informed**, toddler-safe macOS keyboard playground that lets little hands explore typing safely without switching apps or deleting files — designed around dreamy bedtime picture-book aesthetics, anti-overstimulation safeguards, and generative abstract art from your child's keyboard hand movements.

---

## Child-Development Research & Anti-Addiction Safeguards

Ethi Typing App is intentionally engineered to avoid overstimulation and addictive reward loops, guided by pediatric and developmental psychology research:

1. **Zero Variable-Ratio ("Slot Machine") Randomness** *(Skinnerian Reinforcement / Montessori Cause-and-Effect)*
   - Every key and combination is **100% deterministic**: `C` / `C+A` / `Space` always brings the friendly red Car; `S` / `S+H` / `Return` always brings the fluffy Sheep; `F` always brings the Fire Truck; `M` always brings the Cow. No unpredictable jackpots or escalating novelty loops.
2. **Low-Stimulation "Calm Storybook" Pacing** *(Lillard & Peterson, Pediatrics 2011 & 2015; AAP)*
   - Research shows fast-paced, visually chaotic media temporarily depletes young children's executive function, whereas slow, calm pacing does not.
   - Uses warm matte picture-book tones, unhurried motion, zero confetti explosions or flashing lights, strict on-screen object caps (max 5 letters / 2 vehicles / 3 animals), and an **anti-mash sensory throttle** (all raw keystrokes are still recorded locally for replay & art, while visual/audio output stays calm and paced).
3. **Natural "Sunset & Goodnight" Wind-Down** *(Toddler Transition Science)*
   - Abruptly closing a screen causes toddler meltdowns. Instead, a configurable short timer (default **5 minutes**) transitions smoothly into a 60-second twilight wind-down where the sky deepens, characters slow down, and the sheep & car go to sleep (*"Goodnight, sheep. Goodnight, car. All done!"*). Once asleep, keys stop spawning new characters and only play a hushed lullaby twinkle.
   - Press **`Ctrl + Option + Cmd + W`** (`⌃⌥⌘W`) anytime to trigger a gentle 30-second goodnight wind-down on demand.
4. **Evening Bedtime Circadian Guard** *(PASTI Clinical Trials / AAP Sleep Guidance)*
   - Configurable quiet evening window (default **7:00 PM – 7:00 AM**) that reminds parents of bedtime screen guidance, applies a warm amber low-blue-light filter, and caps sessions to 3 minutes.
5. **Subtle Parent Co-Play Prompts** *(AAP Joint Media Engagement)*
   - Displays quiet, low-contrast conversation cues at the top edge (*"Ask: What sound does the fluffy sheep make? Baaaa!"*) to encourage sitting together and talking — the primary way 18–24 month toddlers learn language.

---

## Dreamy Bedtime Story Backgrounds

Switch anytime between 4 illustrated picture-book worlds:
- **Starry Meadow** — Velvet twilight hills, smiling crescent moon, distant glowing cottage & quiet lane
- **Sleepy Cloud Castle** — Dusty lavender clouds, dangling paper moon & pastel fairytale turrets
- **Cozy Moonlit Forest** — Warm indigo pines, glowing full moon, drifting fireflies & mossy forest path
- **Quiet Harbor** — Calm twilight ocean, steady warm lighthouse lantern & seaside lane

---

## Safety, Controls & Creative Features

- **System-Level Toddler Lockdown:** Uses `CGEventTap` + macOS Kiosk mode across all displays to block `Cmd+Tab`, `Cmd+Q`, `Cmd+Space`, `Cmd+Delete`, Mission Control, Force Quit, Dock, Menu Bar, and media keys. *(Note: macOS hardware Power / Touch ID cannot be blocked by software; pressing it safely locks the screen.)*
- **Reliable Parent Controls:**
  - Type **`exit`** in sequence to exit immediately (trailing exit letters are automatically trimmed from the recording)
  - Press **`⌃⌥⌘Q`** (`Ctrl + Option + Cmd + Q`) to exit immediately
  - Press **`⌃⌥⌘W`** (`Ctrl + Option + Cmd + W`) to start a gentle 30-second goodnight wind-down
- **Synthesized Sounds (Zero External Assets):** Built-in ear-safe `AVAudioEngine` synthesizer with warm pentatonic marimba notes, gentle chords for palm smashes, lullaby music-box chimes, car *Vroom/Beep-Beep*, sheep *Baaaa!*, and 10 other friendly animal & vehicle sounds.
- **Local Session Storage & Replay Studio:** Every session is stored locally as JSON in `~/Library/Application Support/EthiTypingApp/Sessions/` and can be replayed at `0.5×`–`4×` speed with a live keyboard heatmap & hand-movement trail.
- **Generative Abstract Art Studio:** Transforms your child's keyboard `(x, y)` hand trajectory, speed, pauses, and palm smashes into 5 distinct art styles (*Kinetic Ribbons*, *Constellation Web*, *Watercolor Blooms*, *Bauhaus Rhythm*, *Topographic Waves*) with 6 palettes, optional Gallery Mat Frame, and **3000×2000 print-ready PNG export**.

---

## Build & Run

- **Requirements:** macOS 14 (Sonoma) or newer, Swift 5.9+ (Xcode or Command Line Tools)

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
open dist/EthiTypingApp.app
```

Grant **Accessibility** permission once in **System Settings → Privacy & Security → Accessibility** for full system-shortcut blocking.

### Run Unit Tests
```bash
swift test --disable-xctest --enable-swift-testing
```

---

## Privacy & License

100% offline and local-first. Zero telemetry, zero analytics, zero network calls. Licensed under the [MIT License](LICENSE).
