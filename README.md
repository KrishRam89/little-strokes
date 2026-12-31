# LittleStrokes 🌙🐑🚗🎨

**From tiny keystrokes to keepsake art.**

An open-source, **child-development-informed**, toddler-safe macOS keyboard playground built with Apple's **macOS Tahoe Liquid Glass** design language. LittleStrokes lets toddlers explore typing safely without switching apps or deleting files — wrapped in dreamy bedtime picture-book worlds, anti-overstimulation safeguards, session replay, and generative abstract art shaped by how their little hands moved across the keyboard.

---

## Child-Development Research & Anti-Addiction Safeguards

LittleStrokes is designed around pediatric and developmental psychology research to keep toddler play calm, joyful, and non-addictive:

1. **Zero Variable-Ratio ("Slot Machine") Randomness** *(Skinnerian Reinforcement / Montessori Cause-and-Effect)*
   - Every key and combination is **100% deterministic**: `C` / `C+A` / `Space` always brings the friendly red Car; `S` / `S+H` / `Return` always brings the fluffy Sheep; `F` always brings the Fire Truck; `M` always brings the Cow. No random jackpots or escalating novelty loops.
2. **Low-Stimulation "Calm Storybook" Pacing** *(Lillard & Peterson, Pediatrics 2011 & 2015; AAP)*
   - Research shows fast-paced, chaotic media temporarily depletes young children's executive function, whereas slow, calm pacing does not.
   - Uses warm matte picture-book tones, unhurried motion, zero confetti explosions or flashing lights, strict on-screen clutter caps (max 5 letters / 2 vehicles / 3 animals), an ear-safe volume ceiling, and an **anti-mash sensory throttle** (all raw keystrokes are still recorded 100% faithfully for replay & abstract art).
3. **Natural "Sunset & Goodnight" Wind-Down** *(Toddler Transition Science)*
   - A configurable short timer (default **5 minutes**) transitions smoothly into a 60-second twilight wind-down where the sky deepens, characters slow down, and the sheep & car go to sleep (*"Goodnight, sheep. Goodnight, car. All done!"*). Once asleep, keys stop spawning new characters and only play a hushed lullaby twinkle.
   - Press **`⌃⌥⌘W`** (`Ctrl + Option + Cmd + W`) anytime to start a gentle 30-second goodnight wind-down on demand.
4. **Evening Bedtime Circadian Guard** *(PASTI Clinical Trials / AAP Sleep Guidance)*
   - Configurable quiet evening window (default **7:00 PM – 7:00 AM**) that applies a warm amber low-blue-light filter and caps sessions to 3 minutes.
5. **Subtle Parent Co-Play Prompts** *(AAP Joint Media Engagement)*
   - Displays quiet, frosted-glass conversation cues at the top edge (*"Ask: What sound does the fluffy sheep make? Baaaa!"*) to encourage sitting together and talking.

---

## Dreamy Bedtime Story Backgrounds

Switch anytime between 4 illustrated picture-book worlds in the minimalist Tahoe Liquid Glass launcher:
- **Starry Meadow** — Velvet twilight hills, smiling crescent moon, distant glowing cottage & quiet lane
- **Sleepy Cloud Castle** — Dusty lavender clouds, dangling paper moon & pastel fairytale turrets
- **Cozy Moonlit Forest** — Warm indigo pines, glowing full moon, drifting fireflies & mossy forest path
- **Quiet Harbor** — Calm twilight ocean, steady warm lighthouse lantern & seaside lane

---

## Safety, Controls & Creative Features

- **System-Level Toddler Lockdown:** Uses `CGEventTap` + macOS Kiosk mode across all displays to block `Cmd+Tab`, `Cmd+Q`, `Cmd+Space`, `Cmd+Delete`, Mission Control, Force Quit, Dock, Menu Bar, and media keys. *(Note: macOS hardware Power / Touch ID cannot be blocked by software; pressing it safely locks the screen.)*
- **Reliable Parent Controls:**
  - Type **`exit`** in sequence to exit immediately (trailing exit letters are automatically trimmed from the saved session)
  - Press **`⌃⌥⌘Q`** (`Ctrl + Option + Cmd + Q`) to exit immediately
  - Press **`⌃⌥⌘W`** (`Ctrl + Option + Cmd + W`) to start a gentle 30-second goodnight wind-down
- **Synthesized Audio (Zero External Assets):** Built-in `AVAudioEngine` synthesizer with warm pentatonic marimba notes, gentle chords for palm smashes, music-box lullaby chimes, car *Vroom/Beep-Beep*, sheep *Baaaa!*, and 10 other friendly animal & vehicle sounds.
- **Local Session Storage & Replay Studio:** Every session is stored locally as JSON in `~/Library/Application Support/LittleStrokes/Sessions/` and can be replayed at `0.5×`–`4×` speed with a live keyboard heatmap & hand-movement trail.
- **Generative Abstract Art Studio:** Transforms your child's keyboard `(x, y)` hand trajectory, speed, pauses, and palm smashes into 5 distinct art styles (*Kinetic Ribbons*, *Constellation Web*, *Watercolor Blooms*, *Bauhaus Rhythm*, *Topographic Waves*) with 6 palettes, optional Gallery Mat Frame, and **3000×2000 print-ready PNG export**.

---

## Build & Run

- **Requirements:** macOS 14 (Sonoma) or newer (native Liquid Glass on macOS 26 Tahoe; frosted glass material on macOS 14–15), Swift 5.9+ (Xcode or Command Line Tools)

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
open dist/LittleStrokes.app
```

Grant **Accessibility** permission once in **System Settings → Privacy & Security → Accessibility** for full system-shortcut blocking.

### Run Unit Tests
```bash
swift test --disable-xctest --enable-swift-testing
```

---

## Privacy & License

100% offline and local-first. Zero telemetry, zero analytics, zero network calls. Licensed under the [MIT License](LICENSE).
