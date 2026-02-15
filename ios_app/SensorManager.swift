//
//  SensorManager.swift
//  AutismBandMVP
//
//  Created by Ruwail Hassan on 03/06/2025.
//

import Foundation
import Combine
import CoreBluetooth

struct SensorPacket {
    var gsr: Int16
    var ax: Float
    var ay: Float
    var az: Float
    var hr: UInt8
    var spo2: UInt8
}

class SensorManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    
    // Published properties for UI
    @Published var HeartRate: Int = 0
    @Published var GSR: Int = 0
    @Published var AccelX: Float = 0.0
    @Published var AccelY: Float = 0.0
    @Published var AccelZ: Float = 0.0
    @Published var MeltdownPredictor: Bool = false
    @Published var isConnected: Bool = false
    @Published var connectionStatus: String = "Disconnected"
    
    // List of discovered devices for Manual Connection
    @Published var discoveredPeripherals: [CBPeripheral] = []
    
    // CoreBluetooth variables
    private var centralManager: CBCentralManager!
    private var peripheral: CBPeripheral?
    
    // Backend Configuration
    private let backendURL = "http://localhost:8000" // Change to your server IP for physical device testing
    
    override init() {
        super.init()
        self.centralManager = CBCentralManager(delegate: self, queue: nil)
    }
    
    func startScanning() {
        if centralManager.state == .poweredOn {
            DispatchQueue.main.async {
                self.discoveredPeripherals.removeAll()
                self.connectionStatus = "Scanning..."
            }
            centralManager.scanForPeripherals(withServices: nil, options: nil)
        }
    }
    
    func connect(to peripheral: CBPeripheral) {
        self.peripheral = peripheral
        self.peripheral?.delegate = self
        self.centralManager.stopScan()
        self.centralManager.connect(peripheral, options: nil)
        DispatchQueue.main.async {
            self.connectionStatus = "Connecting to \(peripheral.name ?? "Device")..."
        }
    }
    
    func disconnect() {
        if let peripheral = self.peripheral {
            centralManager.cancelPeripheralConnection(peripheral)
        }
    }
    
    // MARK: - Backend Integration
    
    func sendSensorData(gsr: Int, hr: Int, ax: Float, ay: Float, az: Float) {
        guard let url = URL(string: "\(backendURL)/data/ingest") else { return }
        
        let body: [String: Any] = [
            "gsr": gsr,
            "heart_rate": hr,
            "accel_x": ax,
            "accel_y": ay,
            "accel_z": az
        ]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Backend Error: \(error.localizedDescription)")
            }
        }.resume()
    }
    
    func logMeltdownToBackend(notes: String? = nil) {
        guard let url = URL(string: "\(backendURL)/events/meltdown") else { return }
        
        let body: [String: Any] = [
            "confirmed_by_parent": true,
            "notes": notes ?? ""
        ]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Backend Logging Error: \(error.localizedDescription)")
            } else {
                print("Meltdown event logged successfully")
            }
        }.resume()
    }
    
    // MARK: - CBCentralManagerDelegate
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            startScanning()
        case .poweredOff:
            connectionStatus = "Bluetooth Powered Off"
        case .unsupported:
            connectionStatus = "Bluetooth Unsupported"
        case .unauthorized:
            connectionStatus = "Bluetooth Unauthorized"
        default:
            connectionStatus = "Bluetooth Error"
        }
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        guard peripheral.name != nil else { return }
        if !discoveredPeripherals.contains(where: { $0.identifier == peripheral.identifier }) {
            DispatchQueue.main.async {
                self.discoveredPeripherals.append(peripheral)
            }
        }
    }
    
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        DispatchQueue.main.async {
            self.isConnected = true
            self.connectionStatus = "Connected"
        }
        peripheral.discoverServices(nil)
    }
    
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        DispatchQueue.main.async {
            self.connectionStatus = "Failed to connect"
            self.isConnected = false
        }
    }
    
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        DispatchQueue.main.async {
            self.isConnected = false
            self.connectionStatus = "Disconnected"
            self.startScanning()
        }
    }
    
    // MARK: - CBPeripheralDelegate
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
            if characteristic.properties.contains(.read) {
                peripheral.readValue(for: characteristic)
            }
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        
        if data.count == MemoryLayout<SensorPacket>.size {
            let packet = data.withUnsafeBytes { $0.load(as: SensorPacket.self) }
            DispatchQueue.main.async {
                self.GSR = Int(packet.gsr)
                self.AccelX = packet.ax
                self.AccelY = packet.ay
                self.AccelZ = packet.az
                self.HeartRate = Int(packet.hr)
                
                // Real-time stream to backend
                self.sendSensorData(gsr: self.GSR, hr: self.HeartRate, ax: self.AccelX, ay: self.AccelY, az: self.AccelZ)
                
                self.updateMeltdownPrediction()
            }
        }
    }
    
    private func updateMeltdownPrediction() {
        if HeartRate > 100 && GSR > 500 {
            MeltdownPredictor = true
        } else {
            MeltdownPredictor = false
        }
    }
}
