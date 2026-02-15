# Autism Meltdown Prediction Wearable (Prototype)

> **Note:** This project is currently a functional prototype.

An end-to-end system for monitoring biosignals and predicting meltdowns in autistic children.

## How it Works (Prototype Workflow)
1. **Wearable**: The child wears the band equipped with GSR (Galvanic Skin Response), Heart Rate, and IMU sensors.
2. **Connection**: The parent opens the iOS app, which connects to the band via Bluetooth Low Energy (BLE).
3. **Monitoring**: The app displays real-time biosignals on a dashboard. A simple threshold-based algorithm provides early warnings of potential meltdowns.
4. **Data Collection**: Sensor data is streamed to a FastAPI backend and stored in Supabase.
5. **Labeling**: When a meltdown occurs, the parent presses "Log Meltdown" in the app. This creates a "labeled" event in the database, which is crucial for training future AI models.

## Future Vision: Machine Learning
The primary goal of this prototype is to collect high-quality, labeled biosignal data. Once a sufficient dataset of confirmed meltdown events and their preceding biosignals have been collected, we will implement an ML model to get better meltdown prediction.

## Architecture
- **Firmware**: Arduino/C++ for XIAO nRF52 Sense. Streams GSR, IMU, and Vitals via BLE binary packets.
- **iOS App**: SwiftUI app that monitors real-time data and allows parents to log meltdown events.
- **Backend**: FastAPI service providing data ingestion and persistence to Supabase (PostgreSQL).

## Setup
### Backend
1. `cd backend`
2. `pip install -r requirements.txt`
3. `export DATABASE_URL="your_postgresql_uri"`
4. `python main.py`

### Firmware
1. Open `firmware/Wearable.ino` in Arduino IDE.
2. Install `Seeed nRF52 Boards` and required libraries (`Bluefruit52`, `LSM6DS3`, `DFRobot_BloodOxygen_S`).
3. Upload to XIAO nRF52 Sense.

### iOS App
1. Open `ios_app/` in Xcode.
2. Update `backendURL` in `SensorManager.swift` to your server's IP.
3. Build and Run.
