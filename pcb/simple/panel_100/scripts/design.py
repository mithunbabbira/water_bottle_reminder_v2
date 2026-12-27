"""Single source of truth for the simple ESP32 DevKit carrier (nets + pin names)."""
SOCK='Connector_PinSocket_2.54mm:PinSocket_1x15_P2.54mm_Vertical'
# (devkit pin label, net or None) antenna end (pin 1) -> USB end (pin 15)
J1=[('EN',None),('VP / GPIO36',None),('VN / GPIO39',None),('GPIO34',None),('GPIO35',None),
    ('GPIO32  HX711 DT','IO32_HX_DT'),('GPIO33  HX711 SCK','IO33_HX_SCK'),('GPIO25  white LED','IO25_LED_WHT'),
    ('GPIO26  buzzer','IO26_BUZZER'),('GPIO27  RGB R','IO27_RGB_R'),('GPIO14  RGB G','IO14_RGB_G'),
    ('GPIO12  RGB B (strap)','IO12_RGB_B'),('GPIO13  spare','IO13_SPARE'),('GND','GND'),('VIN = 5V','+5V')]
J2=[('GPIO23',None),('GPIO22',None),('TX0 / GPIO1',None),('RX0 / GPIO3',None),('GPIO21',None),('GPIO19',None),
    ('GPIO18',None),('GPIO5 (strap)',None),('GPIO17',None),('GPIO16  spare','IO16_SPARE'),('GPIO4  spare','IO4_SPARE'),
    ('GPIO2 (strap, LED)',None),('GPIO15 (strap)',None),('GND','GND'),('3V3','+3V3')]
J3=[('5V','+5V'),('5V','+5V'),('3V3','+3V3'),('3V3','+3V3'),('GND','GND'),('GND','GND'),
    ('GPIO32 HX711 DT','IO32_HX_DT'),('GPIO33 HX711 SCK','IO33_HX_SCK'),('GPIO25 white LED','IO25_LED_WHT'),
    ('GPIO26 buzzer','IO26_BUZZER'),('GPIO27 RGB R','IO27_RGB_R'),('GPIO14 RGB G','IO14_RGB_G'),('GPIO12 RGB B','IO12_RGB_B')]
J4=[('5V','+5V'),('GND','GND'),('3V3','+3V3'),('GPIO13','IO13_SPARE'),('GPIO4','IO4_SPARE'),('GPIO16','IO16_SPARE')]
PARTS=[  # ref, lib_id, value, footprint, pins, sch x, y, pin side
 ('J1','Connector:Conn_01x15_Socket','DevKit left row (socket)',SOCK,J1,60.96,88.9),
 ('J2','Connector:Conn_01x15_Socket','DevKit right row (socket)',SOCK,J2,152.4,88.9),
 ('J3','Connector:Conn_01x13_Pin','Bottle wiring + power','Connector_PinHeader_2.54mm:PinHeader_1x13_P2.54mm_Vertical',J3,215.9,88.9),
 ('J4','Connector:Conn_01x06_Pin','Spare / addressable RGB','Connector_PinHeader_2.54mm:PinHeader_1x06_P2.54mm_Vertical',J4,215.9,147.32),
]
POWER_SYMS={'+5V':'power:+5V','+3V3':'power:+3V3','GND':'power:GND'}
