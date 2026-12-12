/*
  Twinergy doorway counter
  ESP32 + ST VL53L8CX (8x8 time-of-flight)  ->  POST <BACKEND_BASE>/api/counter-data

  Board     : ESP32 Dev Module (Arduino-ESP32 core 2.x or 3.x)
  Libraries : "STM32duino VL53L8CX" (vl53l8cx.h), "ArduinoJson" (7.x)
  Wiring    : SDA -> GPIO 21, SCL -> GPIO 22, LPn -> GPIO 5, PWREN -> GPIO 4 (unchanged)

  What changed from the dashboard + OTA sketch
  - No web page on the ESP32. It pushes its counts to the backend on every crossing and every 5 s.
  - Counting runs on core 1, Wi-Fi/HTTP/OTA on core 0, so the network never costs a frame.
  - Every message carries uptime_ms and restart_number, so the backend detects restarts reliably.
  - The empty-doorway baseline is saved in flash and reused after a restart, so a restart with
    someone in the doorway no longer ruins calibration. If the mounting moved, it recaptures.
  - Hold the BOOT button (GPIO 0) for 3 s while running to recapture the baseline.
    (Do not hold it while powering on: that puts the ESP32 into flashing mode.)
  - A sensor that fails or stalls is power-cycled and retried every 30 s instead of hanging the board.
  - OTA stays, but only with a real password (8+ characters).
  - A task watchdog reboots the board if anything hangs for 20 s.
  The detection and tracking code is unchanged apart from how a crossing is recorded.
*/

#include <Wire.h>
#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoOTA.h>
#include <Preferences.h>
#include <ArduinoJson.h>
#include <esp_task_wdt.h>
#include <esp_timer.h>
#include <vl53l8cx.h>
#include <math.h>
#include <algorithm>

// =====================================================
// DEPLOYMENT SETTINGS  (edit these)
// =====================================================

static const char* WIFI_SSID          = "YOUR_WIFI_NAME";
static const char* WIFI_PASSWORD      = "YOUR_WIFI_PASSWORD";

// Base URL of the backend, no trailing slash.
// The backend listens on port 3000 (PORT in backend/.env): "http://<vm-ip>:3000".
// Behind Caddy on port 80 instead: "http://<vm-ip>".
static const char* BACKEND_BASE       = "http://203.0.113.10:3000";

// Must equal DEVICE_API_KEY on the backend. Leave "" while that is unset.
static const char* DEVICE_KEY         = "";

// "" = automatic "Twinergy_Counter_<last 6 MAC hex>".
static const char* DEVICE_ID_OVERRIDE = "";

// OTA is enabled only when this is at least 8 characters.
static const char* OTA_PASSWORD       = "";

static const char* FIRMWARE_TAG       = "counter-1.1.0";

// =====================================================
// HARDWARE
// =====================================================

#define SDA_PIN 21
#define SCL_PIN 22
#define LPN_PIN 5
#define PWREN_PIN 4
#define BOOT_BUTTON_PIN 0

#define GRID_SIZE 8
#define NUM_ZONES 64

#define VL53L8CX_RESOLUTION_SETTING VL53L8CX_RESOLUTION_8X8
#define I2C_CLOCK_HZ 1000000UL
#define RANGING_FREQUENCY_HZ 15
#define INTEGRATION_TIME_MS 10

// =====================================================
// TIMING
// =====================================================

#define WATCHDOG_SECONDS          20
#define HEARTBEAT_MS              5000UL
#define WIFI_KICK_MS              15000UL
#define HTTP_CONNECT_TIMEOUT_MS   3000
#define HTTP_RESPONSE_TIMEOUT_MS  4000
#define MAX_BACKOFF_MS            10000UL
#define SENSOR_RETRY_MS           30000UL
#define RANGING_STALL_MS          2000UL
#define RECAL_HOLD_MS             3000UL
#define RECAL_CLEAR_DOORWAY_MS    3000UL

// =====================================================
// BASELINE STORAGE
// =====================================================

#define BASELINE_LAYOUT_VERSION 1     // bump to discard every stored baseline
#define PROBE_FRAMES            15    // frames used to check a stored baseline at boot
#define MOUNT_SHIFT_MM          250   // a zone this far from its stored floor distance has "moved"

// =====================================================
// ORIENTATION  (unchanged)
// =====================================================

// true: rows 0..7 are along the walking direction.
// false: columns 0..7 are along the walking direction.
//
// true: low-index end of travel axis is outside.
// false: high-index end of travel axis is outside.
const bool ROWS_ARE_TRAVEL_AXIS = true;
const bool OUTSIDE_IS_LOW_ROWS = true;

// =====================================================
// DETECTION / TRACKING  (unchanged)
// =====================================================

#define BASELINE_FRAMES 60
#define MIN_BASELINE_VALID_SAMPLES 30
#define MIN_USABLE_BASELINE_ZONES 16

#define DETECTION_DELTA_MM 120
#define MAX_VALID_DISTANCE_MM 4000

#define MIN_COMPONENT_ZONES 2

#define MAX_TRACKS 8
#define TRACK_MAX_MISSED_FRAMES 6
#define TRACK_ASSOCIATION_MAX_CELLS 2.5f

#define OUTSIDE_ROW_LIMIT 2.5f
#define INSIDE_ROW_LIMIT 4.5f
#define CROSSING_TIMEOUT_MS 5000UL

#define SPLIT_PEAK_MIN_DELTA_MM 260
#define SPLIT_PEAK_MIN_SEPARATION_CELLS 2.0f
#define MAX_SPLIT_PEAKS 4

#define DEBUG_GRID 0
#define DEBUG_TRACKS 0   // per-frame prints at 15 fps slow the loop; turn on only while tuning

#define MAX_CAPACITY 100

// =====================================================
// GLOBAL DATA
// =====================================================

VL53L8CX sensor(&Wire, LPN_PIN);

float baseline_mm[NUM_ZONES];
bool baseline_valid[NUM_ZONES];
bool occupied[NUM_ZONES];
int16_t delta_mm[NUM_ZONES];

// Shared between the counting core (writes) and the uplink core (reads).
portMUX_TYPE tallyLock = portMUX_INITIALIZER_UNLOCKED;
uint32_t entryCount = 0;
uint32_t exitCount = 0;
volatile bool sensorReady = false;
volatile bool baselineReady = false;
volatile bool tallyDirty = true;      // something changed that the backend has not seen
volatile bool bootSettled = false;    // first sensor bring-up finished; avoids a "faulty" blip at boot

uint32_t restartNumber = 0;
char deviceId[40];
char otaHostname[40];
Preferences vault;

uint32_t lastFrameAt = 0;
uint32_t lastSensorAttemptAt = 0;

enum class Delivery { Accepted, Refused, TryLater };

struct Component {
  bool valid;
  uint8_t zoneCount;
  float row;
  float col;
  uint8_t minRow;
  uint8_t maxRow;
  uint8_t minCol;
  uint8_t maxCol;
  int16_t peakDelta;
};

struct Track {
  bool active;
  float row;
  float col;
  float previousTravel;
  uint8_t missed;
  bool sawOutside;
  bool sawInside;
  bool counted;
  unsigned long createdAt;
};

Component components[NUM_ZONES];
Track tracks[MAX_TRACKS];

void initializeTrack(Track &t, const Component &cp);
void updateTracks(int nComponents);
int findComponents();
int splitLargeComponents(int nComponents);
void buildOccupancyMask(VL53L8CX_ResultsData &r);
bool captureBaseline();
void printGrid();
void recordCrossing(bool entry);
bool readZoneDistance(VL53L8CX_ResultsData &r, int zone, int16_t &distance);
float distanceCells(float r1, float c1, float r2, float c2);
void zoneToRowCol(int zone, int &row, int &col);
float travelCoordinate(float row, float col);
float lateralCoordinate(float row, float col);

// =====================================================
// WATCHDOG
// =====================================================

// The core starts the task watchdog at 5 s; HTTP timeouts alone can reach 7 s.
void stretchWatchdog(uint32_t seconds) {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
  esp_task_wdt_config_t watchdogConfig;
  watchdogConfig.timeout_ms     = seconds * 1000;
  watchdogConfig.idle_core_mask = 0;
  watchdogConfig.trigger_panic  = true;
  if (esp_task_wdt_reconfigure(&watchdogConfig) != ESP_OK) {
    esp_task_wdt_init(&watchdogConfig);
  }
#else
  esp_task_wdt_init(seconds, true);
#endif
}

// =====================================================
// IDENTITY
// =====================================================

void composeDeviceId(char* out, size_t capacity, const char* prefix) {
  if (DEVICE_ID_OVERRIDE[0] != '\0') {
    strlcpy(out, DEVICE_ID_OVERRIDE, capacity);
    return;
  }
  const uint64_t burnedMac = ESP.getEfuseMac();
  snprintf(out, capacity, "%s_%02X%02X%02X", prefix,
           (uint8_t)(burnedMac >> 24), (uint8_t)(burnedMac >> 32), (uint8_t)(burnedMac >> 40));
}

uint64_t uptimeMillis() {
  return (uint64_t)(esp_timer_get_time() / 1000LL);
}

// =====================================================
// UPLINK (core 0): Wi-Fi, OTA, POST /api/counter-data
// =====================================================

WiFiClient backendSocket;

Delivery postToBackend(const char* path, const String& body) {
  if (WiFi.status() != WL_CONNECTED) return Delivery::TryLater;

  HTTPClient courier;
  courier.setReuse(true);
  courier.setConnectTimeout(HTTP_CONNECT_TIMEOUT_MS);
  courier.setTimeout(HTTP_RESPONSE_TIMEOUT_MS);

  const String url = String(BACKEND_BASE) + path;
  if (!courier.begin(backendSocket, url)) {
    Serial.printf("Bad backend URL: %s\n", url.c_str());
    return Delivery::TryLater;
  }
  courier.addHeader("Content-Type", "application/json");
  if (DEVICE_KEY[0] != '\0') courier.addHeader("x-device-key", DEVICE_KEY);

  const int status = courier.POST(body);
  courier.end();

  if (status >= 200 && status < 300) return Delivery::Accepted;

  if (status >= 400 && status < 500) {
    if (status == 401) Serial.println("Backend refused the device key (401). Check DEVICE_KEY.");
    else if (status == 404) Serial.println("Backend path not found (404). Check BACKEND_BASE.");
    else if (status == 409) Serial.printf("Backend says another board already sends as %s (409).\n", deviceId);
    else Serial.printf("Backend rejected the counts (%d).\n", status);
    return Delivery::Refused;
  }

  if (status < 0) Serial.printf("HTTP failed: %s\n", HTTPClient::errorToString(status).c_str());
  else Serial.printf("Backend error %d; will retry.\n", status);
  return Delivery::TryLater;
}

// Counts are totals since this boot, so a lost message loses nothing: the next one carries them.
String encodeTally() {
  uint32_t entriesNow, exitsNow;
  portENTER_CRITICAL(&tallyLock);
  entriesNow = entryCount;
  exitsNow = exitCount;
  portEXIT_CRITICAL(&tallyLock);

  const long net = (long)entriesNow - (long)exitsNow;

  JsonDocument payload;
  payload["device_id"]      = deviceId;
  payload["entries"]        = entriesNow;
  payload["exits"]          = exitsNow;
  payload["occupancy"]      = net < 0 ? 0 : net;   // informational; the backend uses entries/exits
  payload["capacity"]       = MAX_CAPACITY;
  payload["sensor_ready"]   = (bool)sensorReady;
  payload["baseline_ready"] = (bool)baselineReady;
  payload["uptime_ms"]      = uptimeMillis();
  payload["restart_number"] = restartNumber;
  payload["rssi"]           = WiFi.RSSI();
  payload["firmware"]       = FIRMWARE_TAG;

  String body;
  serializeJson(payload, body);
  return body;
}

bool armOta() {
  if (strlen(OTA_PASSWORD) < 8) {
    Serial.println("OTA disabled: set OTA_PASSWORD (8+ characters) to enable it.");
    return false;
  }
  ArduinoOTA.setHostname(otaHostname);
  ArduinoOTA.setPassword(OTA_PASSWORD);
  ArduinoOTA.onStart([]() {
    esp_task_wdt_delete(NULL);   // an upload blocks this task far longer than the watchdog allows
    Serial.println("OTA upload started.");
  });
  ArduinoOTA.onEnd([]() { Serial.println("OTA upload finished; rebooting."); });
  ArduinoOTA.onError([](ota_error_t error) {
    Serial.printf("OTA error %u\n", (unsigned)error);
    esp_task_wdt_add(NULL);
  });
  ArduinoOTA.begin();
  Serial.printf("OTA ready at %s.local\n", otaHostname);
  return true;
}

void uplinkTask(void*) {
  esp_task_wdt_add(NULL);

  WiFi.mode(WIFI_STA);
  WiFi.setSleep(false);            // modem sleep adds latency to every send
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  uint32_t lastKickAt = millis();
  uint32_t lastDeliveredAt = 0;
  uint32_t nextAttemptAt = 0;
  uint32_t backoffMs = 0;
  bool wasOnline = false;
  bool otaConsidered = false;
  bool otaLive = false;

  for (;;) {
    esp_task_wdt_reset();
    const uint32_t now = millis();

    if (WiFi.status() != WL_CONNECTED) {
      if (wasOnline) {
        wasOnline = false;
        Serial.println("Wi-Fi lost; counting continues and totals are sent on reconnect.");
      }
      if (now - lastKickAt >= WIFI_KICK_MS) {
        lastKickAt = now;
        WiFi.disconnect();
        WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
      }
      vTaskDelay(pdMS_TO_TICKS(100));
      continue;
    }

    if (!wasOnline) {
      wasOnline = true;
      tallyDirty = true;           // send the current totals right away
      Serial.printf("Wi-Fi up, IP %s, RSSI %d dBm\n",
                    WiFi.localIP().toString().c_str(), WiFi.RSSI());
    }

    if (!otaConsidered) {
      otaConsidered = true;
      otaLive = armOta();
    }
    if (otaLive) ArduinoOTA.handle();

    const bool due = tallyDirty || (now - lastDeliveredAt >= HEARTBEAT_MS);
    if (due && bootSettled && (int32_t)(now - nextAttemptAt) >= 0) {
      tallyDirty = false;          // cleared before the snapshot, so a crossing during the send re-marks it
      const Delivery outcome = postToBackend("/api/counter-data", encodeTally());

      if (outcome == Delivery::TryLater) {
        tallyDirty = true;
        backoffMs = backoffMs ? std::min<uint32_t>(backoffMs * 2, MAX_BACKOFF_MS) : 1000;
        nextAttemptAt = millis() + backoffMs;
      } else {
        lastDeliveredAt = millis();  // Refused also waits for the next heartbeat instead of hammering
        backoffMs = 0;
        nextAttemptAt = lastDeliveredAt;
      }
    }

    vTaskDelay(pdMS_TO_TICKS(20));
  }
}

// =====================================================
// SENSOR STATUS / COORDINATES  (unchanged)
// =====================================================

// These are status codes used by the ST VL53L8CX ULD in common versions.
// If your library version defines status constants, use its documented
// valid-target status values instead.
bool isGoodStatus(uint8_t s) {
  return s == 5 || s == 6 || s == 9;
}

void zoneToRowCol(int zone, int &row, int &col) {
  row = zone / GRID_SIZE;
  col = zone % GRID_SIZE;
}

float travelCoordinate(float row, float col) {
  float v = ROWS_ARE_TRAVEL_AXIS ? row : col;
  return OUTSIDE_IS_LOW_ROWS ? v : (7.0f - v);
}

float lateralCoordinate(float row, float col) {
  return ROWS_ARE_TRAVEL_AXIS ? col : row;
}

bool readZoneDistance(VL53L8CX_ResultsData &r, int zone, int16_t &distance) {
  if (r.nb_target_detected[zone] == 0) return false;

  int idx = zone * VL53L8CX_NB_TARGET_PER_ZONE;
  if (!isGoodStatus(r.target_status[idx])) return false;

  int16_t d = r.distance_mm[idx];
  if (d <= 0 || d > MAX_VALID_DISTANCE_MM) return false;

  distance = d;
  return true;
}

// =====================================================
// SENSOR BRING-UP
// =====================================================

// 1 = frame read, 0 = read error (try again), -1 = deadline passed
int awaitFrame(VL53L8CX_ResultsData &frame, uint32_t deadlineMs) {
  for (;;) {
    feedLoopWDT();
    uint8_t ready = 0;
    sensor.check_data_ready(&ready);
    if (ready) {
      if (sensor.get_ranging_data(&frame) != 0) return 0;
      lastFrameAt = millis();     // keeps the stall detector quiet during calibration
      return 1;
    }
    if ((int32_t)(millis() - deadlineMs) >= 0) return -1;
    delay(1);
  }
}

// Power-cycles the sensor, so a hung VL53L8CX recovers without rebooting the ESP32.
bool bringUpSensor() {
  digitalWrite(PWREN_PIN, LOW);
  delay(20);
  digitalWrite(PWREN_PIN, HIGH);
  delay(20);

  sensor.begin();
  feedLoopWDT();
  const uint8_t status = sensor.init();   // uploads the sensor firmware over I2C
  feedLoopWDT();
  if (status != 0) {
    Serial.printf("ERROR: VL53L8CX init failed, status=%u\n", status);
    return false;
  }

  sensor.set_resolution(VL53L8CX_RESOLUTION_SETTING);
  sensor.set_ranging_mode(VL53L8CX_RANGING_MODE_AUTONOMOUS);
  sensor.set_integration_time_ms(INTEGRATION_TIME_MS);
  sensor.set_ranging_frequency_hz(RANGING_FREQUENCY_HZ);
  sensor.start_ranging();
  lastFrameAt = millis();
  return true;
}

// =====================================================
// BASELINE: capture, store, reuse
// =====================================================

float medianInPlace(int16_t *values, uint8_t n) {
  for (int i = 1; i < n; i++) {
    int16_t key = values[i];
    int j = i - 1;
    while (j >= 0 && values[j] > key) {
      values[j + 1] = values[j];
      j--;
    }
    values[j + 1] = key;
  }
  return (n % 2) ? values[n / 2] : (values[n / 2 - 1] + values[n / 2]) / 2.0f;
}

void persistBaseline() {
  vault.putBytes("base", baseline_mm, sizeof(baseline_mm));
  vault.putBytes("bmask", baseline_valid, sizeof(baseline_valid));
  vault.putUChar("bver", BASELINE_LAYOUT_VERSION);
}

bool loadStoredBaseline() {
  if (vault.getUChar("bver", 0) != BASELINE_LAYOUT_VERSION) return false;
  if (vault.getBytesLength("base") != sizeof(baseline_mm)) return false;
  if (vault.getBytesLength("bmask") != sizeof(baseline_valid)) return false;
  vault.getBytes("base", baseline_mm, sizeof(baseline_mm));
  vault.getBytes("bmask", baseline_valid, sizeof(baseline_valid));
  return true;
}

// A person in the doorway changes a minority of zones; a moved or re-aimed sensor changes most.
bool storedBaselineStillFits() {
  static int16_t probe[NUM_ZONES][PROBE_FRAMES];
  uint8_t counts[NUM_ZONES] = {0};
  const uint32_t deadline = millis() + 10000UL;
  int frames = 0;

  while (frames < PROBE_FRAMES) {
    VL53L8CX_ResultsData r;
    const int got = awaitFrame(r, deadline);
    if (got < 0) return false;
    if (got == 0) continue;

    for (int z = 0; z < NUM_ZONES; z++) {
      int16_t d;
      if (readZoneDistance(r, z, d) && counts[z] < PROBE_FRAMES) probe[z][counts[z]++] = d;
    }
    frames++;
  }

  int compared = 0;
  int moved = 0;
  for (int z = 0; z < NUM_ZONES; z++) {
    if (!baseline_valid[z] || counts[z] < PROBE_FRAMES / 2) continue;
    compared++;
    if (fabsf(medianInPlace(probe[z], counts[z]) - baseline_mm[z]) > MOUNT_SHIFT_MM) moved++;
  }

  Serial.printf("Stored baseline check: %d of %d zones moved.\n", moved, compared);
  return compared >= 24 && moved * 2 <= compared;
}

bool captureBaseline() {
  static int16_t samples[NUM_ZONES][BASELINE_FRAMES];
  uint8_t counts[NUM_ZONES] = {0};

  baselineReady = false;
  tallyDirty = true;
  Serial.println("\nCapturing empty-doorway baseline. Keep the doorway clear.");

  const uint32_t deadline = millis() + 30000UL;
  int frames = 0;

  while (frames < BASELINE_FRAMES) {
    VL53L8CX_ResultsData r;
    const int got = awaitFrame(r, deadline);
    if (got < 0) {
      Serial.println("ERROR: baseline capture timed out.");
      return false;
    }
    if (got == 0) continue;

    for (int z = 0; z < NUM_ZONES; z++) {
      int16_t d;
      if (readZoneDistance(r, z, d) && counts[z] < BASELINE_FRAMES) samples[z][counts[z]++] = d;
    }
    frames++;
  }

  int valid = 0;
  for (int z = 0; z < NUM_ZONES; z++) {
    if (counts[z] < MIN_BASELINE_VALID_SAMPLES) {
      baseline_valid[z] = false;
      baseline_mm[z] = 0;
      continue;
    }
    baseline_mm[z] = medianInPlace(samples[z], counts[z]);
    baseline_valid[z] = true;
    valid++;
  }

  Serial.printf("Baseline valid zones: %d/64\n", valid);
  if (valid < MIN_USABLE_BASELINE_ZONES) {
    Serial.println("ERROR: too few zones see the floor; check mounting. Baseline not saved.");
    return false;
  }
  if (valid < 48) {
    Serial.println("WARNING: many zones lack valid floor readings; check mounting and sensor status.");
  }

  persistBaseline();
  for (int i = 0; i < MAX_TRACKS; i++) tracks[i].active = false;

  baselineReady = true;
  tallyDirty = true;
  Serial.println("Baseline captured and saved.");
  return true;
}

// Brings the sensor up and gets a baseline: stored one if it still fits, else a fresh capture.
bool establishCounting() {
  sensorReady = false;
  baselineReady = false;
  tallyDirty = true;

  if (!bringUpSensor()) return false;
  sensorReady = true;
  tallyDirty = true;

  bool reused = false;
  if (loadStoredBaseline()) {
    if (storedBaselineStillFits()) {
      reused = true;
      Serial.println("Reusing stored baseline.");
    } else {
      Serial.println("Stored baseline no longer matches the floor; recapturing.");
    }
  }

  if (!reused && !captureBaseline()) {
    sensorReady = false;
    return false;
  }

  for (int i = 0; i < MAX_TRACKS; i++) tracks[i].active = false;
  baselineReady = true;
  tallyDirty = true;
  lastFrameAt = millis();
  Serial.println("Counting tracked crossings.");
  return true;
}

// True once per 3-second hold of BOOT; must be released before it can fire again.
bool recalibrationRequested(uint32_t now) {
  static uint32_t pressedSince = 0;
  static bool latched = false;

  if (digitalRead(BOOT_BUTTON_PIN) == HIGH) {
    pressedSince = 0;
    latched = false;
    return false;
  }
  if (latched) return false;
  if (pressedSince == 0) {
    pressedSince = now | 1;   // never 0 while pressed
    return false;
  }
  if (now - pressedSince < RECAL_HOLD_MS) return false;

  latched = true;
  return true;
}

void waitForClearDoorway() {
  Serial.println("BOOT held: recapturing baseline in 3 s. Step out of the doorway.");
  const uint32_t until = millis() + RECAL_CLEAR_DOORWAY_MS;
  while ((int32_t)(millis() - until) < 0) {
    feedLoopWDT();
    delay(50);
  }
}

// =====================================================
// FOREGROUND MASK  (unchanged)
// =====================================================

void buildOccupancyMask(VL53L8CX_ResultsData &r) {
  for (int z = 0; z < NUM_ZONES; z++) {
    occupied[z] = false;
    delta_mm[z] = 0;

    if (!baseline_valid[z]) continue;

    int16_t d;
    if (!readZoneDistance(r, z, d)) continue;

    int32_t delta = (int32_t)baseline_mm[z] - d;
    if (delta < -32768) delta = -32768;
    if (delta > 32767) delta = 32767;
    delta_mm[z] = (int16_t)delta;

    occupied[z] = delta >= DETECTION_DELTA_MM;
  }
}

// =====================================================
// CONNECTED COMPONENTS (4-CONNECTIVITY)  (unchanged)
// =====================================================

int findComponents() {
  bool visited[NUM_ZONES] = {false};
  int count = 0;
  int queue[NUM_ZONES];

  for (int start = 0; start < NUM_ZONES; start++) {
    if (!occupied[start] || visited[start]) continue;

    int head = 0, tail = 0;
    queue[tail++] = start;
    visited[start] = true;

    int n = 0, sumR = 0, sumC = 0;
    uint8_t minR = 7, maxR = 0, minC = 7, maxC = 0;
    int16_t peak = 0;

    while (head < tail) {
      int z = queue[head++];
      int r, c;
      zoneToRowCol(z, r, c);

      n++;
      sumR += r;
      sumC += c;
      if (r < minR) minR = r;
      if (r > maxR) maxR = r;
      if (c < minC) minC = c;
      if (c > maxC) maxC = c;
      if (delta_mm[z] > peak) peak = delta_mm[z];

      const int dr4[4] = {-1, 1, 0, 0};
      const int dc4[4] = {0, 0, -1, 1};

      for (int k = 0; k < 4; k++) {
        int nr = r + dr4[k];
        int nc = c + dc4[k];
        if (nr < 0 || nr >= GRID_SIZE || nc < 0 || nc >= GRID_SIZE) continue;

        int nz = nr * GRID_SIZE + nc;
        if (occupied[nz] && !visited[nz]) {
          visited[nz] = true;
          queue[tail++] = nz;
        }
      }
    }

    if (n < MIN_COMPONENT_ZONES) continue;

    Component &cp = components[count++];
    cp.valid = true;
    cp.zoneCount = (uint8_t)n;
    cp.row = (float)sumR / n;
    cp.col = (float)sumC / n;
    cp.minRow = minR;
    cp.maxRow = maxR;
    cp.minCol = minC;
    cp.maxCol = maxC;
    cp.peakDelta = peak;
  }

  for (int i = count; i < NUM_ZONES; i++) components[i].valid = false;
  return count;
}

// =====================================================
// SPLIT MERGED COMPONENTS USING STRONG DEPTH PEAKS  (unchanged)
// =====================================================

int splitLargeComponents(int nComponents) {
  Component output[NUM_ZONES];
  int outCount = 0;

  for (int ci = 0; ci < nComponents; ci++) {
    const Component &cp = components[ci];

    int peakZones[MAX_SPLIT_PEAKS];
    int peakCount = 0;

    for (int r = cp.minRow; r <= cp.maxRow; r++) {
      for (int c = cp.minCol; c <= cp.maxCol; c++) {
        int z = r * GRID_SIZE + c;
        if (!occupied[z] || delta_mm[z] < SPLIT_PEAK_MIN_DELTA_MM) continue;

        bool localMax = true;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            int nr = r + dr, nc = c + dc;
            if (nr < cp.minRow || nr > cp.maxRow ||
                nc < cp.minCol || nc > cp.maxCol) continue;
            int nz = nr * GRID_SIZE + nc;
            if (occupied[nz] && delta_mm[nz] > delta_mm[z]) localMax = false;
          }
        }
        if (!localMax) continue;

        bool separated = true;
        for (int p = 0; p < peakCount; p++) {
          int pr, pc;
          zoneToRowCol(peakZones[p], pr, pc);
          if (distanceCells((float)r, (float)c, (float)pr, (float)pc) <
              SPLIT_PEAK_MIN_SEPARATION_CELLS) {
            separated = false;
            break;
          }
        }

        if (separated && peakCount < MAX_SPLIT_PEAKS) {
          peakZones[peakCount++] = z;
        }
      }
    }

    if (peakCount < 2 || outCount + peakCount > NUM_ZONES) {
      output[outCount++] = cp;
      continue;
    }

    int sumR[MAX_SPLIT_PEAKS] = {0};
    int sumC[MAX_SPLIT_PEAKS] = {0};
    int zoneN[MAX_SPLIT_PEAKS] = {0};
    uint8_t minR[MAX_SPLIT_PEAKS], maxR[MAX_SPLIT_PEAKS];
    uint8_t minC[MAX_SPLIT_PEAKS], maxC[MAX_SPLIT_PEAKS];
    int16_t peakDelta[MAX_SPLIT_PEAKS] = {0};

    for (int p = 0; p < peakCount; p++) {
      minR[p] = minC[p] = 7;
      maxR[p] = maxC[p] = 0;
    }

    for (int r = cp.minRow; r <= cp.maxRow; r++) {
      for (int c = cp.minCol; c <= cp.maxCol; c++) {
        int z = r * GRID_SIZE + c;
        if (!occupied[z]) continue;

        int bestP = 0;
        float bestD = 999.0f;
        for (int p = 0; p < peakCount; p++) {
          int pr, pc;
          zoneToRowCol(peakZones[p], pr, pc);
          float d = distanceCells((float)r, (float)c, (float)pr, (float)pc);
          if (d < bestD) {
            bestD = d;
            bestP = p;
          }
        }

        sumR[bestP] += r;
        sumC[bestP] += c;
        zoneN[bestP]++;
        if (r < minR[bestP]) minR[bestP] = r;
        if (r > maxR[bestP]) maxR[bestP] = r;
        if (c < minC[bestP]) minC[bestP] = c;
        if (c > maxC[bestP]) maxC[bestP] = c;
        if (delta_mm[z] > peakDelta[bestP]) peakDelta[bestP] = delta_mm[z];
      }
    }

    int added = 0;
    for (int p = 0; p < peakCount; p++) {
      if (zoneN[p] < 1) continue;
      Component &o = output[outCount++];
      o.valid = true;
      o.zoneCount = (uint8_t)min(zoneN[p], 255);
      o.row = (float)sumR[p] / zoneN[p];
      o.col = (float)sumC[p] / zoneN[p];
      o.minRow = minR[p];
      o.maxRow = maxR[p];
      o.minCol = minC[p];
      o.maxCol = maxC[p];
      o.peakDelta = peakDelta[p];
      added++;
    }

    if (added < 2) {
      outCount -= added;
      output[outCount++] = cp;
    }
  }

  for (int i = 0; i < outCount; i++) components[i] = output[i];
  for (int i = outCount; i < NUM_ZONES; i++) components[i].valid = false;
  return outCount;
}

// =====================================================
// TRACKING
// =====================================================

float distanceCells(float r1, float c1, float r2, float c2) {
  float dr = r1 - r2;
  float dc = c1 - c2;
  return sqrtf(dr * dr + dc * dc);
}

// Replaces the old reportCount(): updates the shared totals and asks the uplink to send now.
void recordCrossing(bool entry) {
  uint32_t entriesNow, exitsNow;
  portENTER_CRITICAL(&tallyLock);
  if (entry) entryCount++;
  else exitCount++;
  entriesNow = entryCount;
  exitsNow = exitCount;
  portEXIT_CRITICAL(&tallyLock);

  tallyDirty = true;
  Serial.printf("%s  entries=%lu exits=%lu net=%ld\n",
                entry ? "ENTRY" : "EXIT ",
                (unsigned long)entriesNow, (unsigned long)exitsNow,
                (long)entriesNow - (long)exitsNow);
}

void initializeTrack(Track &t, const Component &cp) {
  t.active = true;
  t.row = cp.row;
  t.col = cp.col;
  t.previousTravel = travelCoordinate(cp.row, cp.col);

  float tr = travelCoordinate(cp.row, cp.col);
  t.sawOutside = tr <= OUTSIDE_ROW_LIMIT;
  t.sawInside = tr >= INSIDE_ROW_LIMIT;
  t.counted = false;
  t.missed = 0;
  t.createdAt = millis();
}

void updateTracks(int nComponents) {
  bool compUsed[NUM_ZONES] = {false};

  for (int ti = 0; ti < MAX_TRACKS; ti++) {
    if (!tracks[ti].active) continue;

    int best = -1;
    float bestDist = TRACK_ASSOCIATION_MAX_CELLS;

    for (int ci = 0; ci < nComponents; ci++) {
      if (compUsed[ci]) continue;
      float d = distanceCells(tracks[ti].row, tracks[ti].col,
                              components[ci].row, components[ci].col);
      if (d < bestDist) {
        bestDist = d;
        best = ci;
      }
    }

    if (best < 0) {
      if (tracks[ti].missed < 255) tracks[ti].missed++;
      if (tracks[ti].missed > TRACK_MAX_MISSED_FRAMES ||
          millis() - tracks[ti].createdAt > CROSSING_TIMEOUT_MS) {
        tracks[ti].active = false;
      }
      continue;
    }

    compUsed[best] = true;
    Track &t = tracks[ti];
    t.missed = 0;
    t.previousTravel = travelCoordinate(t.row, t.col);
    t.row = components[best].row;
    t.col = components[best].col;

    float tr = travelCoordinate(t.row, t.col);
    if (tr <= OUTSIDE_ROW_LIMIT) t.sawOutside = true;
    if (tr >= INSIDE_ROW_LIMIT) t.sawInside = true;

    if (!t.counted) {
      if (t.sawOutside && tr >= INSIDE_ROW_LIMIT) {
        recordCrossing(true);
        t.counted = true;
      } else if (t.sawInside && tr <= OUTSIDE_ROW_LIMIT) {
        recordCrossing(false);
        t.counted = true;
      }
    }

#if DEBUG_TRACKS
    Serial.printf("track %d row=%.2f col=%.2f outside=%d inside=%d counted=%d\n",
      ti, tr, lateralCoordinate(t.row, t.col),
      t.sawOutside, t.sawInside, t.counted);
#endif
  }

  for (int ci = 0; ci < nComponents; ci++) {
    if (compUsed[ci]) continue;

    int freeSlot = -1;
    for (int ti = 0; ti < MAX_TRACKS; ti++) {
      if (!tracks[ti].active) {
        freeSlot = ti;
        break;
      }
    }

    if (freeSlot >= 0) initializeTrack(tracks[freeSlot], components[ci]);
  }
}

// =====================================================
// DEBUG  (unchanged)
// =====================================================

void printGrid() {
#if DEBUG_GRID
  Serial.println("Foreground mask (# = nearer than baseline):");
  for (int r = 0; r < GRID_SIZE; r++) {
    for (int c = 0; c < GRID_SIZE; c++) {
      Serial.print(occupied[r * GRID_SIZE + c] ? '#' : '.');
    }
    Serial.println();
  }
#endif
}

// =====================================================
// SETUP / LOOP (core 1)
// =====================================================

void setup() {
  Serial.begin(115200);
  delay(200);

  stretchWatchdog(WATCHDOG_SECONDS);
  enableLoopWDT();      // the core feeds it after every loop(); long steps call feedLoopWDT()

  vault.begin("twin-ctr", false);
  restartNumber = vault.getUInt("restarts", 0) + 1;
  vault.putUInt("restarts", restartNumber);

  composeDeviceId(deviceId, sizeof(deviceId), "Twinergy_Counter");
  composeDeviceId(otaHostname, sizeof(otaHostname), "twinergy-counter");
  Serial.printf("\nTwinergy counter %s, device %s, restart #%lu\n",
                FIRMWARE_TAG, deviceId, (unsigned long)restartNumber);

  pinMode(BOOT_BUTTON_PIN, INPUT_PULLUP);
  pinMode(PWREN_PIN, OUTPUT);
  digitalWrite(PWREN_PIN, HIGH);

  Wire.begin(SDA_PIN, SCL_PIN);
  Wire.setClock(I2C_CLOCK_HZ);

  for (int z = 0; z < NUM_ZONES; z++) {
    baseline_mm[z] = 0;
    baseline_valid[z] = false;
    occupied[z] = false;
    delta_mm[z] = 0;
  }
  for (int i = 0; i < MAX_TRACKS; i++) tracks[i].active = false;

  // Wi-Fi and uploads live on core 0 from here on; counting never waits for them.
  xTaskCreatePinnedToCore(uplinkTask, "uplink", 8192, nullptr, 1, nullptr, 0);

  lastSensorAttemptAt = millis();
  if (!establishCounting()) {
    Serial.println("Counting not started; retrying every 30 s.");
  }
  bootSettled = true;
}

void loop() {
  const uint32_t now = millis();

  if (!sensorReady) {
    if (now - lastSensorAttemptAt >= SENSOR_RETRY_MS) {
      lastSensorAttemptAt = now;
      establishCounting();
    }
    delay(20);
    return;
  }

  if (recalibrationRequested(now)) {
    waitForClearDoorway();
    if (!captureBaseline()) {
      sensorReady = false;
      lastSensorAttemptAt = millis();
    }
    return;
  }

  uint8_t ready = 0;
  sensor.check_data_ready(&ready);
  if (!ready) {
    if (now - lastFrameAt > RANGING_STALL_MS) {
      Serial.println("Sensor stalled; power-cycling it.");
      sensorReady = false;
      baselineReady = false;
      tallyDirty = true;
      lastSensorAttemptAt = now - SENSOR_RETRY_MS;   // retry on the next pass
    }
    delay(1);
    return;
  }

  VL53L8CX_ResultsData results;
  if (sensor.get_ranging_data(&results) != 0) return;
  lastFrameAt = now;

  buildOccupancyMask(results);

  int n = findComponents();
  n = splitLargeComponents(n);

  printGrid();
  updateTracks(n);
}
