# Pin table — compact bottle board (same for panel copies A–D)

Firmware source: `bottle/Config.h`. Schematic: `compact_single/bottle_compact.kicad_sch`. Copper: verified by geometry (see TRACE_CHECK.md). DevKit map: DOIT ESP32 DevKit V1, 30-pin, component side, USB at the bottom, antenna at the top. J101/J102 pad 1 is at the antenna end. RGB footprint: KiCad `LED_RAGB` / `LED_D5.0mm-4_RGB_Wide_Pins` (pin 1 = red cathode, 2 = common anode, 3 = green, 4 = blue). HX711: standard opposite-edge module, parts facing out on the back; match the names on the back silkscreen to the names on the module.

| Function | Firmware | DevKit pad | Board net | Path on this board | Polarity |
|---|---|---|---|---|---|
| HX711 DT / DOUT | GPIO **32** | J101 pad 6 | `/IO32_HX_DT_A` | J101.6 → J103.2 (DT) | input |
| HX711 SCK | GPIO **33** | J101 pad 7 | `/IO33_HX_SCK_A` | J101.7 → J103.3 (SCK) | output |
| HX711 VCC | 3V3 | J102 pad 15 | `/3V3_A` | J102.15 → J103.4 (VCC). **3.3 V, not 5 V** | — |
| HX711 GND | GND | J101.14 and J102.14 | `/GND_A` | → J103.1 (GND) | — |
| White LED | GPIO **25** | J101 pad 8 | `/IO25_LED_W_A` | J101.8 → R104 (100 Ω) → D102 pad 2 (anode). D102 pad 1 (cathode, silk flat, square pad) → GND | **HIGH = on** |
| Active buzzer | GPIO **26** | J101 pad 9 | `/IO26_BUZ_A` | J101.9 → BZ101 pad 1 (+, square pad, silk “+”). BZ101 pad 2 (−) → GND. No transistor (this variant) | **HIGH = on** |
| RGB red | GPIO **27** | J101 pad 10 | `/IO27_RGB_R_A` | J101.10 → R101 (470 Ω) → D101 pad 1 (RK). D101 pad 2 (anode) → 3V3 | **LOW = lit** |
| RGB green | GPIO **14** | J101 pad 11 | `/IO14_RGB_G_A` | J101.11 → R102 (100 Ω) → D101 pad 3 (GK) | **LOW = lit** |
| RGB blue | GPIO **12** | J101 pad 12 | `/IO12_RGB_B_A` | J101.12 → R103 (100 Ω) → D101 pad 4 (BK). Also R105 pad 1 (10 kΩ **DNP**) to GND | **LOW = lit**. GPIO12 is a boot strap; leave R105 unfitted |
| Load cell E+ | — | J105 pad 1 (JST pin 1, left) | `/LC_EP_A` | J105.1 → J104.1 | — |
| Load cell E− | — | J105 pad 2 | `/LC_EN_A` | J105.2 → J104.2 | — |
| Load cell A− | — | J105 pad 3 | `/LC_AN_A` | J105.3 → J104.3 | — |
| Load cell A+ | — | J105 pad 4 | `/LC_AP_A` | J105.4 → J104.4 | — |
| Spare 5 V | VIN | J101 pad 15 | `/5V_A` | J106.1 | — |
| Spare GND | GND | — | `/GND_A` | J106.2 | — |
| Spare 3V3 | 3V3 | J102 pad 15 | `/3V3_A` | J106.3 | — |
| Spare 13 | GPIO 13 | J101 pad 13 | `/IO13_SPARE_A` | J106.4 | — |
| Spare 4 | GPIO 4 | J102 pad 11 | `/IO4_SPARE_A` | J106.5 | — |
| Spare 16 | GPIO 16 | J102 pad 10 | `/IO16_SPARE_A` | J106.6 | — |

## DevKit V1 30-pin pad map (this footprint)

Antenna end (top of the board) is pad 1 on both rows. USB end is pad 15.

| J101 (left) pad | Silk | J102 (right) pad | Silk |
|---|---|---|---|
| 1 | EN (not used) | 1 | 23 (not used) |
| 2 | VP/36 (not used) | 2 | 22 (not used) |
| 3 | VN/39 (not used) | 3 | TX0 (not used) |
| 4 | 34 (not used) | 4 | RX0 (not used) |
| 5 | 35 (not used) | 5 | 21 (not used) |
| 6 | **32 DT** | 6 | 19 (not used) |
| 7 | **33 SCK** | 7 | 18 (not used) |
| 8 | **25 WHT** | 8 | 5 (not used) |
| 9 | **26 BUZ** | 9 | 17 (not used) |
| 10 | **27 R** | 10 | **16** (spare) |
| 11 | **14 G** | 11 | **4** (spare) |
| 12 | **12 B** | 12 | 2 (not used) |
| 13 | **13** (spare) | 13 | 15 (not used) |
| 14 | GND | 14 | GND |
| 15 | VIN 5V | 15 | 3V3 |

## HX711 on the back, parts facing out

J103 and J104 are on B.Cu, flipped. With the 4-pin in J103 and the 6-pin in J104, and the module parts facing away from the board, there is only one way it can go in.

As you look at the underside, the holes read **GND → DT → SCK → VCC** and **E+ → E− → A− → A+ → B− → B+**. That is the usual pin order on the common rectangular module that has those headers on opposite short edges. The back silkscreen repeats those names at each hole — line the module’s printed names up with the silk. A few modules print VCC and GND the other way around; do not force those in backwards.

Row spacing is 30.48 mm, pitch 2.54 mm.
