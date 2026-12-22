//
//  LocationDataManager.swift
//  DreamTeam
//
//  Created by Alexander Washington on 5/11/24.
//

import Foundation
import CoreLocation

class LocationDataManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    /// Shared, because a new manager has no location until its first fix arrives.
    static let shared = LocationDataManager()
    
    private var waiting: [UUID: CheckedContinuation<CLLocation, Error>] = [:]
    
    @Published var authorizationStatus: CLAuthorizationStatus?
    
    var locationManager: CLLocationManager?
    
    override init() {
        super.init()
        locationManager = CLLocationManager()
        locationManager?.delegate = self
        locationManager?.requestWhenInUseAuthorization()
        requestLocationUpdate()
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways:
            print("Authorized always")
            authorizationStatus = .authorizedAlways
            requestLocationUpdate()
        case .authorizedWhenInUse:
            print("Authorized when in use")
            authorizationStatus = .authorizedWhenInUse
            locationManager?.requestAlwaysAuthorization()
            requestLocationUpdate()
            break
        case .restricted:
            print("Restricted")
            authorizationStatus = .restricted
            finishWaiting(with: .failure(SearchError.locationDenied))
            break
        case .denied:
            print("Denied")
            authorizationStatus = .denied
            finishWaiting(with: .failure(SearchError.locationDenied))
            break
        case .notDetermined:
            print("Not determined")
            break
        default:
            print("Default")
            break
        }
    }
    
    /// Waits for a fix instead of failing when there isn't one yet. Call on the main thread.
    @MainActor
    func currentLocation(timeout: TimeInterval = 15) async throws -> CLLocation {
        if isDenied { throw SearchError.locationDenied }
        if let location = locationManager?.location { return location }
        
        let id = UUID()
        requestLocationUpdate()
        return try await withCheckedThrowingContinuation { continuation in
            waiting[id] = continuation
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                self.waiting.removeValue(forKey: id)?.resume(throwing: SearchError.locationUnavailable)
            }
        }
    }
    
    private var isDenied: Bool {
        [.denied, .restricted].contains(locationManager?.authorizationStatus)
    }
    
    private func finishWaiting(with result: Result<CLLocation, Error>) {
        let continuations = waiting.values
        waiting = [:]
        continuations.forEach { $0.resume(with: result) }
    }
    
    func requestLocationUpdate() {
        locationManager?.startUpdatingLocation()
    }
    
    func stopLocationUpdate() {
        locationManager?.stopUpdatingLocation()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {return}
        finishWaiting(with: .success(location))
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        
        // Not having a fix yet is temporary: Core Location keeps trying.
        if (error as? CLError)?.code == .locationUnknown { return }
        
        stopLocationUpdate()
        finishWaiting(with: .failure(isDenied ? SearchError.locationDenied : SearchError.locationUnavailable))
        
        if let clError = error as? CLError {
            switch clError.code {
            case .locationUnknown, .denied, .network:
                print("Location request error: \(clError.localizedDescription)")
            case .headingFailure:
                print("Heading request error: \(clError.localizedDescription)")
            case .rangingUnavailable, .rangingFailure:
                print("Ranging request error: \(clError.localizedDescription)")
            case .regionMonitoringDenied, .regionMonitoringFailure, .regionMonitoringSetupDelayed, .regionMonitoringResponseDelayed:
                print("Region monitoring request error: \(clError.localizedDescription)")
            default:
                print("Unkown manager request error: \(clError.localizedDescription)")
            }
        } else {
            print("Unknown error: \(error.localizedDescription)")
        }
    }
}
