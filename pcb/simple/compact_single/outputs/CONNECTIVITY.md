# Connectivity: bottle_compact vs bottle_single

## Schematic netlist (kicad-cli sch export netlist)
- nets: single 39, compact 39; identical net names and pin members: **True**
- components: single 14, compact 14; identical refs, values, footprints: **True**

## PCB pad -> net map (every pad of every footprint)
- pads+footprint ids: single 82, compact 82; identical: **True**

## Nets (compact)
- `/3V3_A`: D101.2, J102.15, J103.4, J106.3
- `/5V_A`: J101.15, J106.1
- `/GND_A`: BZ101.2, D102.1, J101.14, J102.14, J103.1, J106.2, R105.2
- `/IO12_RGB_B_A`: J101.12, R103.1, R105.1
- `/IO13_SPARE_A`: J101.13, J106.4
- `/IO14_RGB_G_A`: J101.11, R102.1
- `/IO16_SPARE_A`: J102.10, J106.6
- `/IO25_LED_W_A`: J101.8, R104.1
- `/IO26_BUZ_A`: BZ101.1, J101.9
- `/IO27_RGB_R_A`: J101.10, R101.1
- `/IO32_HX_DT_A`: J101.6, J103.2
- `/IO33_HX_SCK_A`: J101.7, J103.3
- `/IO4_SPARE_A`: J102.11, J106.5
- `/LC_AN_A`: J104.3, J105.3
- `/LC_AP_A`: J104.4, J105.4
- `/LC_EN_A`: J104.2, J105.2
- `/LC_EP_A`: J104.1, J105.1
- `/LED_W_A_A`: D102.2, R104.2
- `/RGB_BK_A`: D101.4, R103.2
- `/RGB_GK_A`: D101.3, R102.2
- `/RGB_RK_A`: D101.1, R101.2
- plus 18 single-pin "unconnected-" nets (unused DevKit/HX711 pins), same as bottle_single
