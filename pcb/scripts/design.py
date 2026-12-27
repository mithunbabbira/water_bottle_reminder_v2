"""Single source of truth for the bottle base PCB, derived from
docs/PCB_BRIEF.md, docs/HARDWARE_WIRING.md and bottle/Config.h.
Every component: ref, lib symbol, value, footprint, schematic position,
pin->net map (None = no-connect), BOM notes (mpn 'unspecified' unless docs name a part)."""

def g(n): return round(n*2.54, 4)

R0603='Resistor_SMD:R_0603_1608Metric'
C0603='Capacitor_SMD:C_0603_1608Metric'
C0805='Capacitor_SMD:C_0805_2012Metric'
C1206='Capacitor_SMD:C_1206_3216Metric'

C=[]
def comp(ref, sym, value, fp, x, y, rot=0, nets=None, mpn='unspecified', note='', dnp=False, src=''):
    C.append(dict(ref=ref, sym=sym, value=value, fp=fp, x=x, y=y, rot=rot, nets=nets or {}, mpn=mpn, note=note, dnp=dnp, src=src))

def R(ref, value, n1, n2, x, y, rot=90, note='', dnp=False, fp=R0603):
    comp(ref, 'Device:R', value, fp, x, y, rot, {'1': n1, '2': n2}, note=note, dnp=dnp)
def Cap(ref, value, n1, n2, x, y, rot=90, fp=C0603, note=''):
    comp(ref, 'Device:C', value, fp, x, y, rot, {'1': n1, '2': n2}, note=note)

# ---------------- USB-C power + data ----------------
comp('J1', 'Connector:USB_C_Receptacle_USB2.0_16P', 'USB-C (5V in, programming)',
     'Connector_USB:USB_C_Receptacle_HRO_TYPE-C-31-M-12', g(14), g(24),
     nets={'A4': '+5V', 'A5': 'CC1', 'B5': 'CC2', 'A6': 'USB_DP', 'B6': 'USB_DP', 'A7': 'USB_DN', 'B7': 'USB_DN',
           'A8': None, 'B8': None, 'A1': 'GND', 'SH': 'GND'},
     note='PCB_BRIEF: "USB-C or Micro-USB connector". Footprint choice (HRO TYPE-C-31-M-12) is a suggestion.')
R('R1', '5.1k', 'CC1', 'GND', g(12), g(40), note='USB-C sink CC pull-down (USB-C spec), not in repo docs')
R('R2', '5.1k', 'CC2', 'GND', g(12), g(44), note='USB-C sink CC pull-down (USB-C spec), not in repo docs')
comp('U4', 'Power_Protection:USBLC6-2SC6', 'USBLC6-2SC6', 'Package_TO_SOT_SMD:SOT-23-6', g(14), g(56),
     nets={'1': 'USB_DP', '6': 'USB_DP', '3': 'USB_DN', '4': 'USB_DN', '5': '+5V', '2': 'GND'},
     mpn='USBLC6-2SC6 (suggested)', note='PCB_BRIEF asks for ESD/TVS on USB; exact part not specified in docs')

# ---------------- 3V3 regulator ----------------
comp('U3', 'Regulator_Linear:AMS1117-3.3', 'AMS1117-3.3', 'Package_TO_SOT_SMD:SOT-223-3_TabPin2', g(40), g(10),
     nets={'3': '+5V', '2': '+3V3', '1': 'GND'}, mpn='AMS1117-3.3', note='Named in PCB_BRIEF ("AMS1117-3.3 or better low-noise LDO")')
Cap('C1', '10uF', '+5V', 'GND', g(34), g(18), rot=0, fp=C0805, note='LDO input')
Cap('C2', '47uF', '+5V', 'GND', g(28), g(18), rot=0, fp=C1206, note='5V bulk (PCB_BRIEF: bulk caps vs Wi-Fi TX + buzzer brownout)')
Cap('C3', '22uF', '+3V3', 'GND', g(52), g(18), rot=0, fp=C1206, note='LDO output (AMS1117 stability)')
Cap('C4', '47uF', '+3V3', 'GND', g(58), g(18), rot=0, fp=C1206, note='3V3 bulk')

# ---------------- USB-UART CH340C + auto-program ----------------
comp('U5', 'Interface_USB:CH340C', 'CH340C', 'Package_SO:SOIC-16_3.9x9.9mm_P1.27mm', g(40), g(40),
     nets={'16': '+3V3', '4': '+3V3', '1': 'GND', '5': 'USB_DP', '6': 'USB_DN', '2': 'CH_TXD', '3': 'ESP_TXD',
           '13': 'DTR', '14': 'RTS', '9': None, '10': None, '11': None, '12': None, '15': None},
     mpn='CH340C', note='PCB_BRIEF lists CP2102N / CH340C; CH340C chosen (internal clock). Run at 3.3V (VCC=V3=3V3).')
Cap('C5', '100nF', '+3V3', 'GND', g(34), g(28), rot=0, note='CH340C decoupling')
R('R3', '470', 'CH_TXD', 'ESP_RXD', g(40), g(60), note='Series so an external adapter on J3 can override CH340 TX')
comp('Q1', 'Transistor_BJT:MMBT3904', 'MMBT3904', 'Package_TO_SOT_SMD:SOT-23', g(62), g(38),
     nets={'1': 'Q1_B', '2': 'RTS', '3': 'EN'}, mpn='MMBT3904 (suggested)', note='Auto-program (DTR/RTS -> EN/IO0), PCB_BRIEF item 4')
comp('Q2', 'Transistor_BJT:MMBT3904', 'MMBT3904', 'Package_TO_SOT_SMD:SOT-23', g(62), g(50),
     nets={'1': 'Q2_B', '2': 'DTR', '3': 'IO0'}, mpn='MMBT3904 (suggested)', note='Auto-program')
R('R4', '10k', 'DTR', 'Q1_B', g(50), g(38))
R('R5', '10k', 'RTS', 'Q2_B', g(50), g(50))

# ---------------- ESP32 ----------------
U1 = {'2': '+3V3', '[1,15,38,39]': 'GND', '3': 'EN', '25': 'IO0', '35': 'ESP_TXD', '34': 'ESP_RXD',
      '8': 'HX711_DT', '9': 'HX711_SCK', '10': 'LED_W', '11': 'BUZ', '12': 'RGB_R', '13': 'RGB_G', '14': 'RGB_B',
      '4': None, '5': None, '6': None, '7': None, '16': None, '23': None, '24': None, '26': None, '27': None,
      '28': None, '29': None, '30': None, '31': None, '33': None, '36': None, '37': None}
comp('U1', 'RF_Module:ESP32-WROOM-32E', 'ESP32-WROOM-32E (4MB)', 'RF_Module:ESP32-WROOM-32E', g(100), g(52), nets=U1,
     mpn='ESP32-WROOM-32E, 4 MB flash variant (exact ordering code not in docs)',
     note='PCB_BRIEF: "ESP32-WROOM-32 (or footprint-compatible WROOM module), prefer 4 MB flash". Classic dual-mode, NOT C3/S3.')
Cap('C6', '10uF', '+3V3', 'GND', g(86), g(10), rot=0, fp=C0805, note='Module 3V3 decoupling per PCB_BRIEF (10uF + 0.1uF)')
Cap('C7', '100nF', '+3V3', 'GND', g(92), g(10), rot=0, note='Module 3V3 decoupling')
R('R6', '10k', '+3V3', 'EN', g(74), g(26), note='EN pull-up (Espressif RC reset)')
Cap('C8', '1uF', 'EN', 'GND', g(74), g(30), rot=90, note='EN RC delay')
comp('SW1', 'Switch:SW_Push', 'RESET (EN)', 'Button_Switch_SMD:SW_Push_1P1T_NO_CK_KMR2', g(74), g(34), nets={'1': 'EN', '2': 'GND'},
     note='PCB_BRIEF item 20: reset button on EN. Switch part unspecified; footprint is a suggestion.')
R('R7', '10k', '+3V3', 'IO0', g(74), g(42), note='GPIO0 pull-up')
comp('SW2', 'Switch:SW_Push', 'BOOT (IO0)', 'Button_Switch_SMD:SW_Push_1P1T_NO_CK_KMR2', g(74), g(46), nets={'1': 'IO0', '2': 'GND'},
     note='PCB_BRIEF item 20: BOOT button on GPIO0. Switch part unspecified.')
comp('J3', 'Connector_Generic:Conn_01x06', 'SERVICE: 3V3 GND TX RX EN IO0', 'Connector_PinHeader_1.27mm:PinHeader_1x06_P1.27mm_Vertical',
     g(74), g(62), nets={'1': '+3V3', '2': 'GND', '3': 'ESP_TXD', '4': 'ESP_RXD', '5': 'EN', '6': 'IO0'},
     note='PCB_BRIEF: optional service header (3V3, GND, TX, RX, EN, IO0). 1.27 mm pitch chosen to fit the case-limited board. Can be left unpopulated.')
R('R8', '10k', 'RGB_B', 'GND', g(134), g(88), dnp=True,
  note='DNP. GPIO12 strap fallback: fit only if cold-boot validation shows GPIO12 floating high (see GPIO12 note).')

# ---------------- HX711 + load cell ----------------
comp('U2', 'Analog_ADC:HX711', 'HX711', 'Package_SO:SOIC-16_3.9x9.9mm_P1.27mm', g(150), g(34),
     nets={'1': '+3V3', '16': '+3V3', '5': 'GND', '2': 'HX_BASE', '3': 'AVDD', '4': 'VFB', '6': 'VBG',
           '7': 'LC_AN', '8': 'LC_AP', '9': None, '10': None, '11': 'HX711_SCK', '12': 'HX711_DT',
           '13': None, '14': 'GND', '15': 'GND'},
     mpn='HX711', note='Channel A gain 128 (firmware). XI=GND internal oscillator, RATE=GND 10 SPS (matches breakout default).')
comp('Q4', 'Transistor_BJT:MMBT3906', 'MMBT3906', 'Package_TO_SOT_SMD:SOT-23', g(126), g(14),
     nets={'1': 'HX_BASE', '2': '+3V3', '3': 'AVDD'}, mpn='MMBT3906 (suggested; HX711 datasheet example uses S8550)',
     note='HX711 AVDD pass transistor (datasheet reference circuit)')
R('R9', '12k', 'AVDD', 'VFB', g(126), g(26), note='AVDD = 1.25V*(R9+R10)/R10 ~ 3.08V (>=100mV below 3V3 VSUP)')
R('R10', '8.2k', 'VFB', 'GND', g(126), g(30))
Cap('C9', '10uF', 'AVDD', 'GND', g(126), g(40), rot=90, fp=C0805, note='AVDD / excitation decoupling')
Cap('C10', '100nF', 'AVDD', 'GND', g(126), g(44), rot=90)
Cap('C11', '100nF', 'VBG', 'GND', g(126), g(48), rot=90, note='VBG bypass (HX711 datasheet)')
Cap('C12', '100nF', '+3V3', 'GND', g(126), g(52), rot=90, note='HX711 VSUP/DVDD decoupling')
comp('J2', 'Connector_Generic:Conn_01x04', 'LOAD CELL: E+ E- A- A+', 'Connector_JST:JST_XH_B4B-XH-A_1x04_P2.50mm_Vertical',
     g(150), g(58), nets={'1': 'AVDD', '2': 'GND', '3': 'LC_AN', '4': 'LC_AP'},
     note='PCB_BRIEF item 9: JST or screw terminal, label E+/E-/A+/A- by signal (wire colours NOT fixed in docs). JST-XH is a suggestion.')

# ---------------- Indicators ----------------
comp('D2', 'Device:LED_RAGB', 'RGB LED, common-anode', 'LED_THT:LED_D5.0mm-4_RGB_Wide_Pins', g(150), g(80),
     nets={'2': '+3V3', '1': 'RGB_RK', '3': 'RGB_GK', '4': 'RGB_BK'},
     note='Must be COMMON-ANODE (firmware LOW = lit). Part unspecified; pin order R-A-G-B assumed, verify against chosen LED.')
R('R11', '470', 'RGB_R', 'RGB_RK', g(134), g(76), note='Red; ~2-5 mA target per brief, depends on LED Vf (unspecified) - validate')
R('R12', '100', 'RGB_G', 'RGB_GK', g(134), g(80), note='Green; Vf-dependent - validate')
R('R13', '100', 'RGB_B', 'RGB_BK', g(134), g(84), note='Blue on GPIO12 (strap pin); Vf-dependent - validate')
comp('D3', 'Device:LED', 'White LED', 'LED_THT:LED_D5.0mm', g(150), g(92), rot=180, nets={'1': 'GND', '2': 'LED_W_A'},
     note='White LED, HIGH = on. Part unspecified.')
R('R14', '100', 'LED_W', 'LED_W_A', g(134), g(92), note='White series resistor; Vf-dependent - validate')

# ---------------- Buzzer ----------------
comp('BZ1', 'Device:Buzzer', 'Active buzzer (DC)', 'Buzzer_Beeper:Buzzer_12x9.5RM7.6', g(112), g(84),
     nets={'1': 'BUZ_V', '2': 'BUZ_N'}, note='ACTIVE (self-oscillating) buzzer, not passive piezo. Part/voltage unspecified.')
comp('D1', 'Diode:1N4148W', '1N4148W', 'Diode_SMD:D_SOD-123', g(104), g(82), rot=270, nets={'1': 'BUZ_V', '2': 'BUZ_N'},
     mpn='1N4148W (suggested)', note='Flyback across buzzer (HARDWARE_WIRING 7.2: cathode to supply). Needed for magnetic buzzers.')
comp('Q3', 'Transistor_BJT:MMBT3904', 'MMBT3904', 'Package_TO_SOT_SMD:SOT-23', g(108), g(94),
     nets={'1': 'Q3_B', '2': 'GND', '3': 'BUZ_N'}, mpn='MMBT3904 (suggested)', note='Low-side buzzer driver (docs: NPN or N-MOSFET)')
R('R15', '1k', 'BUZ', 'Q3_B', g(94), g(94), note='Base resistor (HARDWARE_WIRING: "e.g. 1 kOhm for NPN")')
R('R16', '10k', 'Q3_B', 'GND', g(94), g(98), note='Base pull-down keeps buzzer off while GPIO26 floats at reset')
R('R17', '0', '+5V', 'BUZ_V', g(94), g(80), note='Buzzer rail = 5V (fit this OR R18, per chosen buzzer rating)')
R('R18', '0', '+3V3', 'BUZ_V', g(94), g(84), dnp=True, note='DNP. Buzzer rail = 3V3 alternative')

POWER_SYMS = {'GND': 'power:GND', '+3V3': 'power:+3V3', '+5V': 'power:+5V'}

# No mounting holes: the case has no bosses/standoffs; the board rests in the cavity (user, 2026-12-03).
