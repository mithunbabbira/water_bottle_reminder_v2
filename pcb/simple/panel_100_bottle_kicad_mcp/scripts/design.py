"""Single source of truth for one bottle-base copy (copy A coordinates; copy B = same, +50 mm in x).
Nets here are base names; the schematic/PCB add _A / _B."""
PH='Connector_PinHeader_2.54mm:PinHeader_1x%02d_P2.54mm_Vertical'
RAX='Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P7.62mm_Horizontal'
# DevKit V1 30-pin, rows 25.4 mm apart, pin 1 at the antenna end (top of the board)
XL,XR,Y1=103.6,129.0,111.0
def yk(k): return Y1+(k-1)*2.54
DEVKIT_BODY=(XL-1.3,Y1-8.1,XR+1.3,Y1+35.56+7.84)       # ~28 x 51.5 mm
ANT=(101.5,101.5,131.0,Y1+1.9)                         # copper keep-out under + beside the DevKit antenna
USBZ=(110.8,DEVKIT_BODY[3],121.8,170.0)                # keep clear for the micro-USB plug (no parts)
J1=[('EN',None),('VP/36',None),('VN/39',None),('34',None),('35',None),('32 DT','IO32_HX_DT'),('33 SCK','IO33_HX_SCK'),
    ('25 WHT','IO25_LED_W'),('26 BUZ','IO26_BUZ'),('27 R','IO27_RGB_R'),('14 G','IO14_RGB_G'),('12 B','IO12_RGB_B'),
    ('13','IO13_SPARE'),('GND','GND'),('VIN 5V','5V')]
J2=[('23',None),('22',None),('TX0',None),('RX0',None),('21',None),('19',None),('18',None),('5',None),('17',None),
    ('16','IO16_SPARE'),('4','IO4_SPARE'),('2',None),('15',None),('GND','GND'),('3V3','3V3')]
HXE=[('GND','GND'),('DT','IO32_HX_DT'),('SCK','IO33_HX_SCK'),('VCC','3V3')]          # common green HX711 module, ESP side
HXL=[('E+','LC_EP'),('E-','LC_EN'),('A-','LC_AN'),('A+','LC_AP'),('B-',None),('B+',None)]  # load-cell side
CELL=[('E+','LC_EP'),('E-','LC_EN'),('A-','LC_AN'),('A+','LC_AP')]
SPARE=[('5V','5V'),('GND','GND'),('3V3','3V3'),('13','IO13_SPARE'),('4','IO4_SPARE'),('16','IO16_SPARE')]
def conn(lst): return {str(i+1):n for i,(_,n) in enumerate(lst)}
HX_X0=XL; HX_X1=XL+30.48; HX_YC=187.5
# ref, lib_id, value, footprint, {pad: net}, (x, y, rot) of pad 1 on the PCB, (sch x, sch y), dnp
PARTS=[
 ('J1','Connector_Generic:Conn_01x15','DevKit left row (solder)',PH%15,conn(J1),(XL,Y1,0),(50.8,76.2),False),
 ('J2','Connector_Generic:Conn_01x15','DevKit right row (solder)',PH%15,conn(J2),(XR,Y1,0),(101.6,76.2),False),
 ('D1','Device:LED_RAGB','RGB LED 5mm common-anode','LED_THT:LED_D5.0mm-4_RGB_Wide_Pins',
     {'1':'RGB_RK','2':'3V3','3':'RGB_GK','4':'RGB_BK'},(140.6,105.0,0),(215.9,63.5),False),
 ('R1','Device:R','470',RAX,{'1':'IO27_RGB_R','2':'RGB_RK'},(132.4,117.5,0),(165.1,55.88),False),
 ('R2','Device:R','100',RAX,{'1':'IO14_RGB_G','2':'RGB_GK'},(132.4,120.7,0),(175.26,55.88),False),
 ('R3','Device:R','100',RAX,{'1':'IO12_RGB_B','2':'RGB_BK'},(132.4,123.9,0),(185.42,55.88),False),
 ('R5','Device:R','10k DNP',RAX,{'1':'IO12_RGB_B','2':'GND'},(132.4,130.3,0),(195.58,55.88),True),
 ('D2','Device:LED','White LED 5mm','LED_THT:LED_D5.0mm',{'1':'GND','2':'LED_W_A'},(142.93,112.5,0),(215.9,88.9),False),
 ('R4','Device:R','100',RAX,{'1':'IO25_LED_W','2':'LED_W_A'},(132.4,127.1,0),(165.1,88.9),False),
 ('BZ1','Device:Buzzer','Active buzzer 5V 12mm','Buzzer_Beeper:Buzzer_12x9.5RM7.6',{'1':'5V','2':'BUZ_N'},(136.5,144.0,0),(165.1,124.46),False),
 ('D3','Diode:1N4148','1N4148','Diode_THT:D_DO-35_SOD27_P7.62mm_Horizontal',{'1':'5V','2':'BUZ_N'},(133.0,153.0,0),(185.42,124.46),False),
 ('Q1','Transistor_BJT:2N3904','2N3904 / S8050 (E-B-C)','Package_TO_SOT_THT:TO-92_Inline_Wide',{'1':'GND','2':'Q_B','3':'BUZ_N'},(134.0,160.5,0),(165.1,147.32),False),
 ('R6','Device:R','1k',RAX,{'1':'IO26_BUZ','2':'Q_B'},(132.4,165.5,0),(144.78,139.7),False),
 ('R7','Device:R','10k',RAX,{'1':'Q_B','2':'GND'},(132.4,169.0,0),(152.4,152.4),False),
 ('J3','Connector_Generic:Conn_01x04','HX711 module: ESP side',PH%4,conn(HXE),(HX_X1,HX_YC-3.81,0),(101.6,152.4),False),
 ('J4','Connector_Generic:Conn_01x06','HX711 module: load-cell side',PH%6,conn(HXL),(HX_X0,HX_YC-6.35,0),(50.8,152.4),False),
 ('J5','Connector_Generic:Conn_01x04','LOAD CELL (JST-XH 4)','Connector_JST:JST_XH_B4B-XH-A_1x04_P2.50mm_Vertical',conn(CELL),(105.5,158.5,270),(25.4,152.4),False),
 ('J6','Connector_Generic:Conn_01x06','Spare / addressable RGB',PH%6,conn(SPARE),(145.6,HX_YC-6.35,0),(241.3,152.4),False),
]
PINNAMES={'J1':[n for n,_ in J1],'J2':[n for n,_ in J2],'J3':[n for n,_ in HXE],'J4':[n for n,_ in HXL],'J5':[n for n,_ in CELL],'J6':[n for n,_ in SPARE]}
POWER={'5V','3V3','GND'}
