/*
  Twinergy air-quality node
  ESP32 + Sensirion SCD40  ->  POST <BACKEND_BASE>/api/sensor-data

  Board     : ESP32 Dev Module (Arduino-ESP32 core 2.x or 3.x)
  Libraries : "Sensirion I2C SCD4x" (1.x, header SensirionI2cScd4x.h)
              "ArduinoJson" (7.x)
  Wiring    : SDA -> GPIO 21, SCL -> GPIO 22 (unchanged)

  What changed from the first sketch
  - Wi-Fi never blocks: the sensor starts reading at once and Wi-Fi retries in the background.
  - Uses the SCD40's data-ready flag instead of a fixed 5 s timer, so no sample is read twice or missed.
  - A failed sensor is re-armed every 10 s instead of being read forever with errors.
  - Payload matches API.md: adds rssi and firmware; timestamp is "+05:30"; uptime never wraps.
  - HTTP has hard timeouts and backoff; 4xx answers are dropped, network errors are retried.
  - A task watchdog reboots the board if anything hangs for 20 s.
*/

#include <Wire.h>
#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <SensirionI2cScd4x.h>
#include <esp_task_wdt.h>
#include <esp_timer.h>
#include <time.h>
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

// "" = automatic "Twinergy_Air_<last 6 MAC hex>". Set "Twinergy_ESP32_01" to keep the old ID.
static const char* DEVICE_ID_OVERRIDE = "";

static const char* FIRMWARE_TAG       = "air-1.1.0";

// Readings taken while offline are kept and sent later only if this is 1.
// Keep it 0 until the backend charts replayed readings by their device timestamp;
// otherwise a 10-minute backlog lands on the chart as one burst at reconnect time.
#define REPLAY_OFFLINE_READINGS 0

// =====================================================
// HARDWARE AND TIMING
// =====================================================

#define SDA_PIN 21
#define SCL_PIN 22

#define WATCHDOG_SECONDS         20
#define WIFI_KICK_MS             15000UL
#define SENSOR_REARM_MS          10000UL
#define READY_POLL_MS            250UL
#define SENSOR_ERRORS_BEFORE_REARM 5
#define HTTP_CONNECT_TIMEOUT_MS  3000
#define HTTP_RESPONSE_TIMEOUT_MS 4000
#define MAX_BACKOFF_MS           30000UL
#define LIVE_SAMPLE_MAX_AGE_MS   15000UL   // older unsent samples are dropped when not replaying
#define SENDS_PER_LOOP           3

#define BACKLOG_CAPACITY (REPLAY_OFFLINE_READINGS ? 120 : 1)   // 120 x 5 s = 10 min

// =====================================================
// STATE
// =====================================================

struct AirSample {
  uint16_t co2Ppm;
  float    temperatureC;
  float    humidityPct;
  uint64_t uptimeMs;       // from esp_timer: does not wrap after 49 days like millis()
  time_t   takenAtEpoch;   // 0 = clock was not synced when taken
  uint32_t takenAtMillis;
};

enum class Delivery { Accepted, Refused, TryLater };

SensirionI2cScd4x airSensor;
WiFiClient        backendSocket;

char deviceId[40];

AirSample backlog[BACKLOG_CAPACITY];
uint8_t   backlogHead  = 0;   // index of the oldest sample
uint8_t   backlogCount = 0;

bool     airSensorArmed          = false;
uint32_t lastArmAttemptAt        = 0;
uint32_t lastReadyPollAt         = 0;
uint8_t  consecutiveSensorErrors = 0;

bool     wasOnline        = false;
bool     clockRequested   = false;
uint32_t lastWifiKickAt   = 0;

uint32_t nextSendAllowedAt = 0;
uint32_t sendBackoffMs     = 0;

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
// IDENTITY AND TIME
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

bool clockLooksSynced() {
  return time(nullptr) > 1700000000;   // any date after Nov 2023
}

// "2026-12-11T15:46:05+05:30" (TZ is set to IST by configTzTime)
void formatIstTimestamp(time_t epoch, char* out, size_t capacity) {
  struct tm istParts;
  localtime_r(&epoch, &istParts);
  strftime(out, capacity, "%Y-%m-%dT%H:%M:%S+05:30", &istParts);
}

// =====================================================
// WI-FI (never blocks)
// =====================================================

void tendWifi(uint32_t now) {
  if (WiFi.status() == WL_CONNECTED) {
    if (!wasOnline) {
      wasOnline = true;
      Serial.printf("Wi-Fi up, IP %s, RSSI %d dBm\n",
                    WiFi.localIP().toString().c_str(), WiFi.RSSI());
      if (!clockRequested) {
        // POSIX "IST-5:30" means UTC+05:30. SNTP keeps resyncing on its own after this.
        configTzTime("IST-5:30", "pool.ntp.org", "time.google.com");
        clockRequested = true;
      }
    }
    return;
  }

  if (wasOnline) {
    wasOnline = false;
    Serial.println("Wi-Fi lost; sensor keeps reading.");
  }

  if (now - lastWifiKickAt >= WIFI_KICK_MS) {
    lastWifiKickAt = now;
    WiFi.disconnect();
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  }
}

// =====================================================
// SCD40
// =====================================================

void logSensorError(int16_t error, const char* during) {
  char reason[64];
  errorToString(error, reason, sizeof(reason));
  Serial.printf("SCD40 %s failed: %s\n", during, reason);
}

bool armAirSensor() {
  airSensor.begin(Wire, SCD41_I2C_ADDR_62);   // SCD40 and SCD41 share address 0x62

  airSensor.stopPeriodicMeasurement();        // harmless if it was not running
  delay(500);                                 // datasheet: wait 500 ms after stop

  const int16_t error = airSensor.startPeriodicMeasurement();
  if (error) {
    logSensorError(error, "start");
    return false;
  }

  consecutiveSensorErrors = 0;
  Serial.println("SCD40 measuring; first reading in about 5 s.");
  return true;
}

void noteSensorError(int16_t error, const char* during) {
  logSensorError(error, during);
  if (++consecutiveSensorErrors >= SENSOR_ERRORS_BEFORE_REARM) {
    Serial.println("SCD40 keeps failing; re-arming it.");
    airSensorArmed = false;
  }
}

void pushSample(const AirSample& sample) {
  if (backlogCount == BACKLOG_CAPACITY) {          // full: overwrite the oldest
    backlogHead = (backlogHead + 1) % BACKLOG_CAPACITY;
    backlogCount--;
  }
  const uint8_t slot = (backlogHead + backlogCount) % BACKLOG_CAPACITY;
  backlog[slot] = sample;
  backlogCount++;
}

void dropOldestSample() {
  backlogHead = (backlogHead + 1) % BACKLOG_CAPACITY;
  backlogCount--;
}

void tendAirSensor(uint32_t now) {
  if (!airSensorArmed) {
    if (now - lastArmAttemptAt >= SENSOR_REARM_MS) {
      lastArmAttemptAt = now;
      airSensorArmed = armAirSensor();
    }
    return;
  }

  if (now - lastReadyPollAt < READY_POLL_MS) return;
  lastReadyPollAt = now;

  bool freshSampleWaiting = false;
  int16_t error = airSensor.getDataReadyStatus(freshSampleWaiting);
  if (error) {
    noteSensorError(error, "data-ready check");
    return;
  }
  if (!freshSampleWaiting) return;

  uint16_t co2Ppm = 0;
  float temperatureC = 0.0f;
  float humidityPct = 0.0f;
  error = airSensor.readMeasurement(co2Ppm, temperatureC, humidityPct);
  if (error) {
    noteSensorError(error, "read");
    return;
  }
  consecutiveSensorErrors = 0;

  if (co2Ppm == 0) return;   // SCD4x reports 0 for an invalid sample right after start

  AirSample sample;
  sample.co2Ppm        = co2Ppm;
  sample.temperatureC  = temperatureC;
  sample.humidityPct   = humidityPct;
  sample.uptimeMs      = uptimeMillis();
  sample.takenAtEpoch  = clockLooksSynced() ? time(nullptr) : 0;
  sample.takenAtMillis = now;
  pushSample(sample);

  Serial.printf("CO2 %u ppm | %.1f C | %.1f %%RH | clock %s\n",
                co2Ppm, temperatureC, humidityPct,
                sample.takenAtEpoch ? "synced" : "not synced");
}

// =====================================================
// BACKEND
// =====================================================

Delivery postToBackend(const char* path, const String& body) {
  if (WiFi.status() != WL_CONNECTED) return Delivery::TryLater;

  HTTPClient courier;
  courier.setReuse(true);                       // keep-alive across readings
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
    else Serial.printf("Backend rejected the reading (%d); dropping it.\n", status);
    return Delivery::Refused;                   // resending the same body cannot succeed
  }

  if (status < 0) Serial.printf("HTTP failed: %s\n", HTTPClient::errorToString(status).c_str());
  else Serial.printf("Backend error %d; will retry.\n", status);
  return Delivery::TryLater;
}

String encodeSample(const AirSample& sample) {
  char timestamp[32];
  if (sample.takenAtEpoch != 0) formatIstTimestamp(sample.takenAtEpoch, timestamp, sizeof(timestamp));
  else strlcpy(timestamp, "time_not_synchronized", sizeof(timestamp));

  JsonDocument payload;
  payload["device_id"]             = deviceId;
  payload["sensor"]                = "SCD40";
  payload["co2_ppm"]               = sample.co2Ppm;
  payload["temperature_c"]         = roundf(sample.temperatureC * 100.0f) / 100.0f;
  payload["relative_humidity_pct"] = roundf(sample.humidityPct * 100.0f) / 100.0f;
  payload["timestamp"]             = timestamp;
  payload["uptime_ms"]             = sample.uptimeMs;
  payload["rssi"]                  = WiFi.RSSI();
  payload["firmware"]              = FIRMWARE_TAG;

  String body;
  serializeJson(payload, body);
  return body;
}

void drainBacklog(uint32_t now) {
  if (backlogCount == 0 || WiFi.status() != WL_CONNECTED) return;
  if ((int32_t)(now - nextSendAllowedAt) < 0) return;

  for (int sent = 0; sent < SENDS_PER_LOOP && backlogCount > 0; sent++) {
    const AirSample& oldest = backlog[backlogHead];

    // Without a device timestamp the backend stamps arrival time, so an old sample would lie.
    const bool tooOldToSendAsLive = (millis() - oldest.takenAtMillis) > LIVE_SAMPLE_MAX_AGE_MS;
    if (tooOldToSendAsLive && (!REPLAY_OFFLINE_READINGS || oldest.takenAtEpoch == 0)) {
      dropOldestSample();
      continue;
    }

    const Delivery outcome = postToBackend("/api/sensor-data", encodeSample(oldest));
    feedLoopWDT();

    if (outcome == Delivery::TryLater) {
      sendBackoffMs = sendBackoffMs ? std::min<uint32_t>(sendBackoffMs * 2, MAX_BACKOFF_MS) : 1000;
      nextSendAllowedAt = millis() + sendBackoffMs;
      return;
    }

    sendBackoffMs = 0;
    dropOldestSample();   // Accepted or Refused: either way this sample is done
  }
}

// =====================================================
// SETUP / LOOP
// =====================================================

void setup() {
  Serial.begin(115200);
  delay(200);

  stretchWatchdog(WATCHDOG_SECONDS);
  enableLoopWDT();      // the core feeds it after every loop(); long steps call feedLoopWDT()

  composeDeviceId(deviceId, sizeof(deviceId), "Twinergy_Air");
  Serial.printf("\nTwinergy air node %s, device %s\n", FIRMWARE_TAG, deviceId);

  Wire.begin(SDA_PIN, SCL_PIN);
  Wire.setClock(100000);   // SCD4x supports up to 400 kHz; 100 kHz is safest on long wires

  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  lastWifiKickAt = millis();

  lastArmAttemptAt = millis();
  airSensorArmed = armAirSensor();
}

void loop() {
  const uint32_t now = millis();
  tendWifi(now);
  tendAirSensor(now);
  drainBacklog(now);
  delay(10);
}
