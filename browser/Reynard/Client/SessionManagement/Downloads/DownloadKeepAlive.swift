//
//  DownloadKeepAlive.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  Downloads run inside the app process (Gecko streams the response, the
//  DownloadManager writes it to disk), so iOS stops them the moment it
//  suspends the app a few seconds after it goes to the background. While at
//  least one download is in progress, low-power background location updates
//  are kept running (the app declares the "location" background mode); iOS
//  does not suspend an app that is receiving them. They stop as soon as
//  nothing is downloading, so the browser costs no battery in the background
//  otherwise. The location values themselves are never read.
//

import CoreLocation
import UIKit

final class DownloadKeepAlive {
    static let shared = DownloadKeepAlive()
    
    private let location = BackgroundLocationKeepAlive()
    private var isStarted = false
    
    private init() {}
    
    func start() {
        guard !isStarted else {
            return
        }
        isStarted = true
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(downloadsDidChange),
            name: .downloadStoreDidChange,
            object: nil
        )
        // No initial check: DownloadManager.shared resumes unfinished downloads
        // when it is created, and that must keep happening when the app
        // decides, not at launch. Its first change notification arrives
        // through the observer above.
    }
    
    @objc private func downloadsDidChange() {
        // The notification may be posted from the download queues.
        DispatchQueue.main.async { [weak self] in
            self?.evaluate()
        }
    }
    
    private func evaluate() {
        let isDownloading = DownloadManager.shared.currentSnapshot().items.contains { $0.state == .downloading }
        if isDownloading {
            location.start()
        } else {
            location.stop()
        }
    }
}

private final class BackgroundLocationKeepAlive: NSObject, CLLocationManagerDelegate {
    private lazy var manager: CLLocationManager = {
        let manager = CLLocationManager()
        manager.delegate = self
        // As cheap as location gets: coarse accuracy, no distance-driven
        // updates, and never paused by the system.
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.distanceFilter = CLLocationDistanceMax
        manager.pausesLocationUpdatesAutomatically = false
        manager.activityType = .other
        return manager
    }()
    private var isRunning = false
    
    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        beginIfAuthorized()
    }
    
    func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
    }
    
    private func beginIfAuthorized() {
        guard isRunning else {
            return
        }
        
        switch CLLocationManager.authorizationStatus() {
        case .notDetermined:
            // Asked once, with the location usage text the browser already has;
            // updates begin when the answer arrives.
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.allowsBackgroundLocationUpdates = true
            manager.startUpdatingLocation()
        default:
            NSLog("DownloadKeepAlive: location access is off, downloads will pause in the background")
        }
    }
    
    // MARK: - CLLocationManagerDelegate
    
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        beginIfAuthorized()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        NSLog("DownloadKeepAlive: %@", error.localizedDescription)
    }
}
