// Temporary WROOM RGB + buzzer check. Does not touch bottle/ product firmware.
// Common-anode RGB: anode -> 3V3; R=GPIO27 G=GPIO14 B=GPIO12 (LOW = lit), with resistors.
// Active buzzer: + -> GPIO26, - -> GND (HIGH = on). Prefer a transistor if loud/heavy.
// Serial 115200. Auto-cycles. Keys: r g b w z o a  (red/green/blue/white/buzzer/off/auto)

#include <Arduino.h>

static const int PIN_R = 27;
static const int PIN_G = 14;
static const int PIN_B = 12;
static const int PIN_WHITE = 25;
static const int PIN_BUZZER = 26;
static const uint32_t STEP_MS = 1200;

bool autoCycle = true;
uint8_t step = 0;
uint32_t stepMs = 0;

void allOff() {
  digitalWrite(PIN_R, HIGH);
  digitalWrite(PIN_G, HIGH);
  digitalWrite(PIN_B, HIGH);
  digitalWrite(PIN_WHITE, LOW);
  digitalWrite(PIN_BUZZER, LOW);
}

void onlyRgb(int pin, const char *name) {
  allOff();
  digitalWrite(pin, LOW);
  Serial.printf("RGB %s on (GPIO%d LOW)\n", name, pin);
}

void whiteOn() {
  allOff();
  digitalWrite(PIN_WHITE, HIGH);
  Serial.println("White LED on (GPIO25 HIGH)");
}

void buzzerOn() {
  allOff();
  digitalWrite(PIN_BUZZER, HIGH);
  Serial.println("Buzzer on (GPIO26 HIGH) — listen");
}

void help() {
  Serial.println("rgb_buzzer_test WROOM: R27 G14 B12 white25 buzzer26");
  Serial.println("auto cycle, or keys: r g b w z o a");
}

void runStep(uint8_t s) {
  switch (s % 5) {
    case 0: onlyRgb(PIN_R, "RED"); break;
    case 1: onlyRgb(PIN_G, "GREEN"); break;
    case 2: onlyRgb(PIN_B, "BLUE"); break;
    case 3: whiteOn(); break;
    default: buzzerOn(); break;
  }
}

void setup() {
  pinMode(PIN_R, OUTPUT);
  pinMode(PIN_G, OUTPUT);
  pinMode(PIN_B, OUTPUT);
  pinMode(PIN_WHITE, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  allOff();
  Serial.begin(115200);
  delay(300);
  help();
  stepMs = millis();
  runStep(0);
}

void loop() {
  while (Serial.available()) {
    const char c = Serial.read();
    if (c == 'r') { autoCycle = false; onlyRgb(PIN_R, "RED"); }
    else if (c == 'g') { autoCycle = false; onlyRgb(PIN_G, "GREEN"); }
    else if (c == 'b') { autoCycle = false; onlyRgb(PIN_B, "BLUE"); }
    else if (c == 'w') { autoCycle = false; whiteOn(); }
    else if (c == 'z') { autoCycle = false; buzzerOn(); }
    else if (c == 'o') { autoCycle = false; allOff(); Serial.println("all off"); }
    else if (c == 'a') { autoCycle = true; step = 0; stepMs = millis(); runStep(0); Serial.println("auto"); }
    else if (c == 'h' || c == '?') help();
  }

  if (!autoCycle) return;
  if (millis() - stepMs < STEP_MS) return;
  stepMs = millis();
  step = (step + 1) % 5;
  runStep(step);
}
