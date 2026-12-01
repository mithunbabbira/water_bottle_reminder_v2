# Hardware wiring reference — replica build

Complete wiring and parts reference for building another Bottle base that matches
the current firmware. Source of truth: `bottle/Config.h`, `bottle/Outputs.h`,
`README.md`, and the bring-up sketches under `wroom_scale_test/`,
`rgb_buzzer_test/`, `gpio26_test/`.

**Board class:** classic **ESP32-WROOM** (ESP32-D0WD / dual-mode Classic + BLE).  
**Do not use** ESP32-C3 Super Mini pin maps or BLE-only modules.

Related docs:

- [`PCB_BRIEF.md`](PCB_BRIEF.md) — PCB design brief
- [`HARDWARE_TESTING.md`](HARDWARE_TESTING.md) — smoke / acceptance tests
- [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md) — pre-ship checks

---

## 1. Parts list (one replica)

| Qty | Part | Notes |
| --- | --- | --- |
| 1 | ESP32-WROOM-32 DevKit (or equivalent WROOM module board) | Prefer **4 MB flash**. Must support Bluetooth Classic + BLE + Wi‑Fi 2.4 GHz |
| 1 | HX711 load-cell amplifier breakout | Channel A, gain **128** (firmware default) |
| 1 | Single-point **4-wire** load cell | Sized for bottle + water (prototype class ~1.5–2 kg) |
| 1 | Common-anode **RGB LED** (or module) | Anode to 3V3; cathodes via resistors to GPIO |
| 3 | Series resistors for RGB | Typically 220–1 kΩ; pick for ~2–5 mA/channel @ 3.3 V |
| 1 | **White LED** | With series resistor |
| 1 | Series resistor for white LED | Same guidance as RGB |
| 1 | **Active** (DC) buzzer | Not a passive piezo. HIGH on enable = tone |
| 1 | NPN transistor **or** N-MOSFET (recommended) | Drive buzzer from supply, gated by GPIO26 |
| 1 | Base/gate resistor | e.g. 1 kΩ for NPN |
| 1 | Flyback diode across buzzer (if inductive) | Cathode toward supply |
| — | Dupont / JST wires, breadboard or soldered proto | Keep load-cell leads short |
| 1 | USB cable for power + flash | Bench port often `/dev/cu.usbserial-0001` |

Optional: BOOT and EN buttons already on most DevKits; USB–UART bridge on DevKit.

---

## 2. Master pin map (firmware-locked)

Do **not** remap these pins without changing `bottle/Config.h` and all test
sketches.

| Function | ESP32 GPIO | Polarity / drive |
| --- | --- | --- |
| HX711 **DOUT / DT** | **32** | Input |
| HX711 **SCK** | **33** | Output |
| White LED | **25** | **HIGH = on**, LOW = off |
| Active buzzer enable | **26** | **HIGH = on**, LOW = off |
| RGB **Red** | **27** | Common-anode: **LOW = lit** |
| RGB **Green** | **14** | Common-anode: **LOW = lit** |
| RGB **Blue** | **12** | Common-anode: **LOW = lit** (**boot strap** — see §7) |

```text
From bottle/Config.h:
  PIN_DT     = 32
  PIN_SCK    = 33
  PIN_WHITE  = 25
  PIN_BUZZER = 26
  PIN_R      = 27
  PIN_G      = 14
  PIN_B      = 12
```

---

## 3. Power

```text
USB 5V ──► ESP32 DevKit 5V / VIN
ESP32 3V3 ──► HX711 VCC
ESP32 3V3 ──► RGB common anode
ESP32 GND ──► common ground for HX711, load cell shield/return, LEDs, buzzer driver

Buzzer supply: 3V3 or 5V per buzzer rating (prefer transistor + rail, not GPIO current)
```

Rules:

- One common **GND** for MCU, HX711, LEDs, buzzer driver.
- HX711 **VCC = 3.3 V** (not 5 V) on this build.
- Add bulk capacitance if Wi‑Fi TX + buzzer brown out the rail.
- Power off before changing load-cell wiring.

---

## 4. HX711 + load cell wiring

### 4.1 HX711 ↔ ESP32

```text
HX711          ESP32-WROOM
-----          -----------
VCC    ──────► 3V3
GND    ──────► GND
DT/DOUT──────► GPIO32
SCK    ──────► GPIO33
```

- Use **Channel A** (A+ / A−). Leave B+ / B− unused.
- Firmware / bogde HX711: gain **128** on Channel A.
- Keep DT/SCK wires short; keep analog side away from Wi‑Fi antenna and USB clutter.

### 4.2 Load cell ↔ HX711

4-wire single-point cell → HX711 excitation/sense:

| Load-cell signal | HX711 pad | Typical role |
| --- | --- | --- |
| **E+** | E+ | Excitation + |
| **E−** | E− | Excitation − |
| **A+** | A+ | Differential sense + |
| **A−** | A− | Differential sense − |

**Wire colors are not standardized in this repo.** Do not rely on red/black/white/green
memory from another seller’s listing. Label by **E+/E−/A+/A−**, and copy the
mapping from:

1. the load-cell datasheet for that exact cell, or  
2. a known-good working unit (ohmmeter: E+–E− is excitation resistance; A+/A− is bridge).

Wrong sense polarity usually just inverts the sign of grams (fixable in software
tare/cal). Wrong excitation or open wire → railed/unreadable scale (firmware treats
stuck full-scale as a wiring fault).

### 4.3 Mechanical

- One end of the load cell fixed to the base; the other to the bottle platform.
- Strain-relieve the cable at the cell and at the board.
- Level, vibration-free surface for calibration and drink detection.

---

## 5. RGB LED wiring (common-anode)

Firmware drives RGB with **inverted** logic (`Outputs.h`): a channel is lit by
driving that GPIO **LOW**.

```text
3V3 ──► RGB common ANODE

RGB Red   cathode ── resistor ──► GPIO27
RGB Green cathode ── resistor ──► GPIO14
RGB Blue  cathode ── resistor ──► GPIO12
```

| Color | GPIO | Lit when pin is |
| --- | --- | --- |
| Red | 27 | LOW |
| Green | 14 | LOW |
| Blue | 12 | LOW |
| Off (all channels) | — | all three HIGH |

**Must be common-anode.** Common-cathode inverts colors vs firmware expectations.

Suggested bring-up colors from firmware defaults (for sanity checks after flash):

| State | Approx RGB |
| --- | --- |
| Quiet / idle default | blue-ish / configured idle color |
| Reminder | cyan (`0x00FFFF`) |
| Missing bottle | red (`0xFF0000`) |
| Drink OK flash | green |

---

## 6. White LED wiring

```text
GPIO25 ──► series resistor ──► White LED anode (+)
White LED cathode (−) ──► GND
```

| Pin | Level | LED |
| --- | --- | --- |
| GPIO25 | HIGH | ON |
| GPIO25 | LOW | OFF |

If the LED is too dim or needs more current than the GPIO should source, use a
transistor/MOSFET stage the same way as the buzzer.

---

## 7. Active buzzer wiring

Firmware expects an **active** (self-oscillating) buzzer: DC HIGH = sound.
A passive piezo will stay silent on DC HIGH unless you add a tone driver
(product firmware does **not** generate a square wave for the buzzer).

### 7.1 Minimum (bench / light buzzer only)

```text
GPIO26 ──► buzzer (+)
buzzer (−) ──► GND
```

Only for small buzzers within GPIO current limits. Prefer §7.2 for replicas.

### 7.2 Recommended (transistor / MOSFET)

```text
              3V3 or 5V (buzzer rating)
                    │
                    ├──► buzzer (+)
                    │
                 buzzer (−)
                    │
                   NPN C  (or MOSFET D)
                    │
GPIO26 ── Rbase ── B
                    │
                   E ──► GND

Optional: diode across buzzer, cathode to supply, anode to switched node
```

| Pin | Level | Buzzer |
| --- | --- | --- |
| GPIO26 | HIGH | ON |
| GPIO26 | LOW | OFF |

Beep patterns (product firmware, ~520 ms cycle):

| `beep_type` | Meaning | Electrical pattern |
| --- | --- | --- |
| 0 | Off | Always LOW |
| 1 | Single | ~80 ms HIGH, then quiet |
| 2 | Double | ~80 ms, gap, ~80 ms (150–230 ms), then quiet |
| 3 | Long | Continuous HIGH until silenced |

---

## 8. GPIO12 bootstrap warning

**GPIO12 is an ESP32 strap pin** (flash voltage select). Blue channel of the RGB
is wired here.

On a replica:

1. Confirm cold boot with USB plugged in (bottle powered, RGB attached).
2. Confirm cold boot after power cycle (unplug/replug), not only soft reset.
3. If the board fails to boot or flash oddly with blue wired, check that the
   blue LED + resistor path is not holding GPIO12 in a bad strap state at reset.
4. Do not add strong external pull-ups/pull-downs on GPIO12 beyond the LED design
   without re-validating boot.

Validate before sealing the enclosure (`docs/RELEASE_CHECKLIST.md`).

---

## 9. Full connection diagram (ASCII)

```text
                         USB 5V
                           │
                     ESP32-WROOM DevKit
                     ┌─────────────────┐
                     │ 3V3          GND│───────────────────────────┐
                     │                 │                           │
          HX711 DT ◄─│ GPIO32          │                           │
         HX711 SCK ◄─│ GPIO33          │                           │
                     │                 │                           │
     white LED + ◄───│ GPIO25          │                           │
  buzzer enable ◄────│ GPIO26          │                           │
                     │                 │                           │
         RGB R ◄─────│ GPIO27          │                           │
         RGB G ◄─────│ GPIO14          │                           │
         RGB B ◄─────│ GPIO12          │                           │
                     └─────────────────┘                           │
                            │                                      │
                            │ 3V3                                  │
           ┌────────────────┼──────────────────────┐               │
           │                │                      │               │
        HX711 VCC      RGB anode              (buzzer rail)        │
           │                │                      │               │
        HX711 GND ──────────┴──────────────────────┴───────────────┘
           │
     E+ E− A+ A−  ←—— 4-wire load cell
```

---

## 10. Quick wiring checklist (before first power)

- [ ] Board is ESP32-WROOM class (not C3)
- [ ] HX711 VCC→3V3, GND→GND, DT→32, SCK→33
- [ ] Load cell E+/E−/A+/A− labeled from datasheet or known-good unit
- [ ] RGB is **common-anode** to 3V3; R→27, G→14, B→12 via resistors
- [ ] White: GPIO25 → resistor → LED+ ; LED− → GND
- [ ] Active buzzer on GPIO26 (prefer transistor driver)
- [ ] All grounds common
- [ ] No shorts between adjacent Dupont pins
- [ ] Power off while connecting the load cell

---

## 11. Bring-up order (recommended)

Power on only after §10. Flash with a known port (example):

```sh
# Product firmware (keep NVS if updating an already-calibrated board)
arduino-cli compile --fqbn esp32:esp32:esp32:PartitionScheme=huge_app,UploadSpeed=115200 --output-dir .build/esp32 bottle
arduino-cli upload --fqbn esp32:esp32:esp32:PartitionScheme=huge_app,UploadSpeed=115200 --port /dev/cu.usbserial-0001 --input-dir .build/esp32 bottle
```

Close serial monitors before upload. **Do not erase all flash** on an already
configured unit (wipes calibration and settings).

### Optional isolated tests (not product firmware)

| Sketch | What it checks |
| --- | --- |
| `gpio26_test/` | GPIO26 HIGH; white blinks on GPIO25 |
| `rgb_buzzer_test/` | Cycles R/G/B/white/buzzer (serial keys `r g b w z o a`) |
| `wroom_scale_test/` | Scale + all outputs; tare/cal helpers |

Product acceptance after flash: follow [`HARDWARE_TESTING.md`](HARDWARE_TESTING.md)
(serial smoke, then physical lift/drink/beep listening).

### First calibration (product)

1. Empty platform → tare (via app / protocol; needs consent and empty base).
2. Known reference mass → calibrate.
3. Place bottle; confirm stable grams; lift / drink / refill smoke checks.

---

## 12. Firmware thresholds that interact with wiring

These are software constants in `bottle/Config.h` (not wiring), but wrong wiring
shows up as failures against them:

| Constant | Default | Meaning |
| --- | --- | --- |
| `MISSING_GRAMS` | 100 g | Below → treated as lifted / missing path |
| `PRESENT_GRAMS` | 108 g | Above → returned |
| `DRINK_GRAMS` | 50 g | Drop counting as a drink |
| `REFILL_GRAMS` | 100 g | Rise counting as refill |
| `MISSING_ALERT_MS` | 180000 | Missing-bottle alert delay (3 min) |
| `BEEP_DELAY_MS` | 5000 | Light-only delay before buzzer |
| `STABILIZE_MS` | 2000 | Settle after return |

An open/shorted load-cell wire often yields railed ADC readings → “unreadable”
scale behavior, not plausible grams.

---

## 13. Common failure modes

| Symptom | Likely cause |
| --- | --- |
| No boot / weird flash with RGB attached | GPIO12 strap / blue LED path |
| Colors inverted or wrong channel | Common-cathode LED, or R/G/B pins swapped |
| White never lights | Polarity reversed, wrong GPIO, missing resistor path to GND |
| Buzzer silent on HIGH | Passive piezo used; or transistor wired wrong; or (+) / (−) swapped |
| Scale always ~0 / crazy / railed | HX711 power, DT/SCK swapped, load-cell open, wrong E/A mapping |
| Brownouts when beeping + Wi‑Fi | Weak USB supply / missing bulk caps |
| C3 board flashed with this map | Wrong MCU — Classic BT + these GPIOs will not match |

---

## 14. Serial / tools defaults for this bench

| Item | Value |
| --- | --- |
| USB serial baud | **115200** |
| Example port (macOS) | `/dev/cu.usbserial-0001` (use your actual port) |
| FQBN partition | `PartitionScheme=huge_app` |
| HX711 library | Vendored bogde under `bottle/src/` — do not swap API |

---

## 15. What this replica must match

1. ESP32-WROOM dual-mode (Classic + BLE + Wi‑Fi 2.4 GHz)  
2. Exact seven GPIO assignments above  
3. Common-anode RGB, inverted drive  
4. White HIGH-on, active buzzer HIGH-on  
5. HX711 on 3V3, DT32 / SCK33, Channel A gain 128  
6. Cold boot with GPIO12 RGB connected  

If any of those change, update `bottle/Config.h` / `Outputs.h` and retest before
treating the unit as firmware-compatible.
