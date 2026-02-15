//
//  DashboardView.swift
//  AutismBandMVP
//
//  Created by Ruwail Hassan on 03/06/2025.
//

import SwiftUI
import CoreBluetooth

struct DashboardView: View {
    
    // Observe our viewmodel (SensorManager)
    @StateObject var sensorManager = SensorManager()
    
    // Keep and array of logged meltdowns (timestamps) in memory
    @State private var meltdownLog: [Date] = []
    
    var body: some View {
        NavigationView {
            if sensorManager.isConnected {
                dashboardContent
            } else {
                deviceListContent
            }
        }
    }
    
    // MARK: - Device List View (Scan Screen)
    var deviceListContent: some View {
        List {
            Section(header: Text("Status: \(sensorManager.connectionStatus)")) {
                if sensorManager.discoveredPeripherals.isEmpty {
                    HStack {
                        Spacer()
                        Text("Scanning for devices...")
                            .italic()
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else {
                    ForEach(sensorManager.discoveredPeripherals, id: \.identifier) { peripheral in
                        Button(action: {
                            sensorManager.connect(to: peripheral)
                        }) {
                            HStack {
                                Text(peripheral.name ?? "Unknown Device")
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                Spacer()
                                Text("Connect")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Select Band")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Scan") {
                    sensorManager.startScanning()
                }
            }
        }
    }
    
    // MARK: - Dashboard View (Connected Screen)
    var dashboardContent: some View {
        ZStack {
            // Adaptive background color (Light Grey in Light Mode, Black in Dark Mode)
            Color(UIColor.systemGroupedBackground)
                .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 20) {
                    
                    // Connection Status
                    HStack {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 10, height: 10)
                        Text(sensorManager.connectionStatus)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal)
                    
                    // Meltdown Prediction Banner
                    if sensorManager.MeltdownPredictor {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.white)
                            Text("Meltdown Imminent!")
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding()
                        .background(Color.red)
                        .cornerRadius(12)
                        .shadow(radius: 5)
                        .padding(.horizontal)
                    }
                    
                    // Data Cards
                    HStack(spacing: 15) {
                        // Heart Rate Card
                        SensorCard(
                            title: "Heart Rate",
                            value: "\(sensorManager.HeartRate)",
                            unit: "BPM",
                            icon: "heart.fill",
                            color: .red
                        )
                        
                        // GSR Card
                        SensorCard(
                            title: "GSR",
                            value: "\(sensorManager.GSR)",
                            unit: "Ohms", // or relevant unit
                            icon: "drop.fill",
                            color: .blue
                        )
                    }
                    .padding(.horizontal)
                    
                    // Log Meltdown Button
                    Button(action: {
                        let now = Date()
                        meltdownLog.append(now)
                        sensorManager.logMeltdownToBackend(notes: "Parent manual log at \(now)")
                    }) {
                        Text("Log Meltdown Event")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.indigo)
                            .cornerRadius(12)
                            .shadow(radius: 3)
                    }
                    .padding(.horizontal)
                    .padding(.top, 10)
                    
                    // Log History
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Logged Meltdowns")
                            .font(.headline)
                            .foregroundColor(.primary)
                            .padding(.leading, 5)
                        
                        if meltdownLog.isEmpty {
                            Text("No meltdowns logged yet")
                                .italic()
                                .foregroundColor(.secondary)
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .center)
                                // Fix: Adaptive background
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(12)
                        } else {
                            ForEach(meltdownLog.reversed().prefix(5), id: \.self) { date in
                                HStack {
                                    Image(systemName: "clock")
                                        .foregroundColor(.gray)
                                    Text(date, style: .time)
                                        .foregroundColor(.primary)
                                    Text(date, style: .date)
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                    Spacer()
                                }
                                .padding()
                                // Fix: Adaptive background
                                .background(Color(UIColor.secondarySystemGroupedBackground))
                                .cornerRadius(10)
                                .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
                            }
                            
                            if meltdownLog.count > 5 {
                                Text("...and \(meltdownLog.count - 5) more")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                        }
                    }
                    .padding()
                    
                    Spacer()
                }
                .padding(.top)
            }
        }
        .navigationTitle("Dashboard")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Disconnect") {
                    sensorManager.disconnect()
                }
                .foregroundColor(.red)
            }
        }
    }
}

struct SensorCard: View {
    let title: String
    let value: String
    let unit: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title2)
                Spacer()
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            HStack(alignment: .bottom, spacing: 4) {
                Text(value)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(.primary) // Adaptive White/Black
                Text(unit)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 6)
            }
        }
        .padding()
        // Fix: Adaptive background (White in Light Mode, Dark Grey in Dark Mode)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.1), radius: 5, x: 0, y: 2)
    }
}

struct DashboardView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            DashboardView()
                .preferredColorScheme(.light)
            DashboardView()
                .preferredColorScheme(.dark)
        }
    }
}
