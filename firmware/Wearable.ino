#include <bluefruit.h>
#include <LSM6DS3.h>
#include <Wire.h>
#include "DFRobot_BloodOxygen_S.h"

/* -------------------------------------------------------------------------- */
/*                                    UUIDs                                   */
/* -------------------------------------------------------------------------- */

// Service UUID
const uint8_t service_uuid128[] = 
{
    0x4b, 0x91, 0x31, 0xc3, 0xc9, 0xc5, 0xcc, 0x8f,
    0x9e, 0x45, 0xb5, 0x1f, 0x01, 0xc2, 0xaf, 0x4f
};

// Unified Sensor Stream Characteristic
const uint8_t sensor_uuid128[] = 
{
    0xa8, 0x26, 0x1b, 0x36, 0x07, 0xea, 0xf5, 0xb7,
    0x88, 0x46, 0xe1, 0x36, 0x3e, 0x48, 0xb5, 0xbe
};

/* -------------------------------------------------------------------------- */
/*                                   Objects                                  */
/* -------------------------------------------------------------------------- */

// Unified Data Struct for efficiency
struct __attribute__((packed)) {
  int16_t gsr;
  float ax, ay, az;
  uint8_t hr;
  uint8_t spo2;
} sensorPacket;

BLEService        wearableService(service_uuid128);
BLECharacteristic sensorCharacteristic(sensor_uuid128);

// Internal IMU (LSM6DS3)
LSM6DS3 myIMU(I2C_MODE, 0x6A);

// DFRobot MAX30102 Smart Sensor (SEN0344)
#define I2C_ADDRESS    0x57
DFRobot_BloodOxygen_S_I2C max30102(&Wire, I2C_ADDRESS);

const int gsrPin = A0;

void setup() 
{
  Serial.begin(115200);
  
  pinMode(gsrPin, INPUT);

  // Initialize Bluefruit
  Bluefruit.begin();
  Bluefruit.setName("XIAO Wearable");

  // ---------------- SETUP SENSORS ---------------- //
  
  if (myIMU.begin() != 0) {
      Serial.println("IMU error");
  }

  if (max30102.begin() == false) {
    Serial.println("MAX30102 error");
  } else {
    max30102.sensorStartCollect();
  }

  // ---------------- SETUP BLE ---------------- //

  wearableService.begin();

  // Unified Sensor Characteristic
  sensorCharacteristic.setProperties(CHR_PROPS_READ | CHR_PROPS_NOTIFY);
  sensorCharacteristic.setPermission(SECMODE_OPEN, SECMODE_OPEN);
  sensorCharacteristic.setFixedLen(sizeof(sensorPacket));
  sensorCharacteristic.begin();

  startAdv();
  
  Serial.println("BLE Active. Streaming Binary Packets...");
}

void startAdv(void)
{
  Bluefruit.Advertising.addFlags(BLE_GAP_ADV_FLAGS_LE_ONLY_GENERAL_DISC_MODE);
  Bluefruit.Advertising.addTxPower();
  Bluefruit.Advertising.addService(wearableService);
  Bluefruit.Advertising.addName();
  Bluefruit.Advertising.restartOnDisconnect(true);
  Bluefruit.Advertising.setInterval(32, 244); 
  Bluefruit.Advertising.setFastTimeout(30); 
  Bluefruit.Advertising.start(0); 
}

void loop() 
{
  if ( Bluefruit.connected() )
  {
    // 1. Read GSR
    sensorPacket.gsr = (int16_t)analogRead(gsrPin);

    // 2. Read IMU
    sensorPacket.ax = myIMU.readFloatAccelX();
    sensorPacket.ay = myIMU.readFloatAccelY();
    sensorPacket.az = myIMU.readFloatAccelZ();

    // 3. Read Vitals
    max30102.getHeartbeatSPO2();
    sensorPacket.hr = (uint8_t)max30102._sHeartbeatSPO2.Heartbeat;
    sensorPacket.spo2 = (uint8_t)max30102._sHeartbeatSPO2.SPO2;

    // 4. Notify
    sensorCharacteristic.notify(&sensorPacket, sizeof(sensorPacket));

    // Debug print
    Serial.print("HR: "); Serial.print(sensorPacket.hr);
    Serial.print(" GSR: "); Serial.println(sensorPacket.gsr);

    delay(200); // 5Hz
  }
}
