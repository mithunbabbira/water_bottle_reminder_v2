# PCB design brief — Smart Water Bottle base (ESP32-WROOM)

Design a compact production-ready PCB for a **standalone smart water-bottle base** that reminds the user to drink. Match the existing firmware pin map exactly. Do **not** use ESP32-C3 pinouts.

Source of truth in this repo:

- `bottle/Config.h` — GPIO map
- `README.md` — hardware overview
- `docs/HARDWARE_TESTING.md` / `docs/RELEASE_CHECKLIST.md` — GPIO12 / buzzer / LED notes

---

## Product function

- Load cell under the bottle detects lift / drink / refill / missing bottle.
- Local alerts via **common-anode RGB LED**, **white LED**, and **active buzzer**.
- Connectivity: **Wi‑Fi 2.4 GHz** (NTP time) + **Bluetooth LE** (app config) + **Bluetooth Classic** (phone presence / remote-name). App does not need to stay open for alerts.
- MCU must be **classic ESP32 with Bluedroid Classic + BLE** (ESP32-WROOM / ESP32-D0WD class), **not** BLE-only C3/S3 variants.

---

## MCU / module

- **ESP32-WROOM-32** (or footprint-compatible WROOM module), prefer **4 MB flash** (firmware uses `huge_app` partition).
- Bring out USB–UART for programming (CP2102 / CH340 / native USB-UART bridge): **TX/RX**, **EN/RST**, **GPIO0 (BOOT)** with auto-reset circuit preferred.
- Decoupling per Espressif: 10 µF + 0.1 µF near module 3V3; solid GND plane.
- RF: keep antenna keep-out clear; no ground under PCB antenna; place Wi‑Fi/BT antenna at board edge.
- UART programming baud historically **115200** for upload.

---

## Exact GPIO map (firmware-locked — do not remap)

| Function | ESP32 GPIO | Drive polarity / notes |
|---|---|---|
| HX711 **DOUT/DT** | **32** | Input (no pull-up on ESP32 DOUT) |
| HX711 **SCK** | **33** | Output |
| White LED | **25** | **HIGH = on** |
| Active buzzer enable | **26** | **HIGH = on** (use transistor driver, not bare GPIO) |
| RGB **R** | **27** | Common-anode: **LOW = lit** |
| RGB **G** | **14** | Common-anode: **LOW = lit** |
| RGB **B** | **12** | Common-anode: **LOW = lit** — **bootstrap pin**; must not be forced HIGH/LOW incorrectly at reset/boot |

Unused GPIOs may be left as test pads. Do not move these seven assigned pins.

---

## Bill of materials (functional)

### Core

1. ESP32-WROOM-32 module (+ antenna / IPEX as chosen)
2. USB-C or Micro-USB connector + ESD protection
3. USB–UART bridge (CP2102N / CH340C / equivalent)
4. Auto-program circuit (DTR/RTS → EN + GPIO0) optional but recommended
5. 3.3 V LDO sized for ESP peaks + peripherals (AMS1117-3.3 or better low-noise LDO; add bulk caps)
6. Power input: 5 V USB; optional barrel jack only if same 5 V rail

### Weighing

7. **HX711** load-cell amplifier (24-bit), Channel A gain **128** (firmware default)
8. **Single-point load cell** (4-wire), rated for filled bottle + margin (prototype used ~1.5–2 kg class readings)
9. Connector for load cell (JST / screw terminal): **E+, E−, A+, A−** (B+/B− unused)
10. Short twisted pairs from cell to HX711; keep analog away from Wi‑Fi antenna and switching regulators
11. HX711: **VCC = 3.3 V**, **GND** common; optional AVDD filtering per HX711 datasheet

> Wire-color → E+/E−/A+/A− is **not** fixed in firmware docs; silkscreen must label **signal names**, not only colors. Provide a documented mapping pad legend.

### Indicators / sound

12. **Common-anode RGB LED** (or common-anode module): anode → **3V3**; cathodes via resistors → GPIO **27 / 14 / 12**
13. Series resistors on R/G/B (choose for ~2–5 mA/channel from 3.3 V; validate brightness)
14. **White LED** + series resistor: anode → resistor → **GPIO25**, cathode → GND
15. **Active buzzer** (DC type, not passive piezo): driven by **NPN/MOSFET** from **GPIO26**, flyback diode if inductive, buzzer powered from 3.3 V or 5 V per part rating
16. Optional current-limit / transistor for white LED if brightness needs more than GPIO can supply

### Passives / protection

17. Decoupling caps on HX711 and LDO
18. Bulk capacitor on 5 V and 3.3 V rails (brownout protection when Wi‑Fi TX + buzzer)
19. TVS on USB VBUS/D+/D− as appropriate
20. Reset button on EN; BOOT button on GPIO0
21. Status LED optional (not used by current firmware unless wired as white/RGB)

---

## Electrical design rules

- Common GND for MCU, HX711, LEDs, buzzer driver.
- **Do not** power heavy buzzer directly from GPIO26; use transistor + supply rail.
- **GPIO12** strap: ensure RGB wiring / leakage cannot violate Espressif boot strapping; verify cold-boot with USB and with external 5 V.
- Avoid routing noisy SCK/digital next to HX711 analog inputs.
- Keep HX711 and load-cell wiring mechanically strain-relieved at the base.
- Firmware assumes **active buzzer** (DC HIGH = tone). Passive buzzer will not work without a tone driver.
- RGB must be **common-anode**. Common-cathode will invert colors relative to firmware.

---

## Mechanical / enclosure

- PCB fits under bottle platform / base.
- Load cell mounting holes per chosen cell datasheet (one end fixed to base, other to platform).
- Keep liquids away: conformal coat or sealed enclosure; no open vias under splash zones.
- External connectors: USB for power/program; optional service header (3V3, GND, TX, RX, EN, IO0).

---

## Firmware compatibility checklist (must pass)

- [ ] Pin map exactly as table above
- [ ] HX711 Channel A, gain 128
- [ ] RGB common-anode inverted drive (LOW = lit)
- [ ] White HIGH-on, buzzer HIGH-on via driver
- [ ] ESP32 dual-mode BT + Wi‑Fi 2.4 GHz
- [ ] 4 MB flash / huge_app-capable
- [ ] Cold boot reliable with GPIO12 RGB attached
- [ ] USB serial flash works without holding BOOT manually (if auto-reset present)

---

## Deliverables requested from PCB designer

1. Schematic + BOM with manufacturer PNs
2. PCB Gerbers + drill + pick-and-place
3. Assembly drawing with silkscreen pin names: `HX711_DT`, `HX711_SCK`, `LED_W`, `BUZ`, `RGB_R/G/B`
4. 3D STEP of board + suggested base outline
5. Boot-strap / GPIO12 risk note
6. Current budget: idle, Wi‑Fi TX, buzzer on, all LEDs on

---

## Explicit non-goals

- No ESP32-C3 Super Mini pinout
- No Raspberry Pi / ESP-NOW peer MCU on this board
- No display, no motor pump in current firmware
- No battery management unless added as a clearly optional revision (current prototype is USB-powered)

---

## Pin reference (from `bottle/Config.h`)

```text
PIN_DT      = 32   // HX711 DOUT
PIN_SCK     = 33   // HX711 SCK
PIN_WHITE   = 25   // white LED, HIGH = on
PIN_BUZZER  = 26   // active buzzer enable, HIGH = on
PIN_R       = 27   // RGB red,   common-anode LOW = lit
PIN_G       = 14   // RGB green, common-anode LOW = lit
PIN_B       = 12   // RGB blue,  common-anode LOW = lit (boot strap)
```
