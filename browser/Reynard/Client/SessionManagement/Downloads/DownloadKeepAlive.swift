//
//  DownloadKeepAlive.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  Downloads run inside the app process (Gecko streams the response, the
//  DownloadManager writes it to disk), so iOS stops them the moment it
//  suspends the app a few seconds after it goes to the background. While at
//  least one download is in progress, a silent audio session is kept running
//  (the app declares the "audio" background mode), which stops iOS from
//  suspending it. It is stopped as soon as nothing is downloading, so the
//  browser costs no battery in the background otherwise.
//
//  The silent-audio engine is the one upstream used for the JIT keepalive
//  (derived from StikDebug's BackgroundAudioManager).
//

import AVFoundation
import UIKit

final class DownloadKeepAlive {
    static let shared = DownloadKeepAlive()
    
    private let audio = SilentAudioKeepAlive()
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
            audio.start()
        } else {
            audio.stop()
        }
    }
}

private final class SilentAudioKeepAlive {
    private var engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()
    private var healthCheckTimer: Timer?
    private var isRunning = false
    
    init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMediaServicesReset),
            name: AVAudioSession.mediaServicesWereResetNotification,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    func start() {
        guard !isRunning else {
            recoverIfNeeded()
            return
        }
        
        isRunning = true
        startEngine()
        startHealthCheck()
    }
    
    func stop() {
        guard isRunning else {
            return
        }
        
        isRunning = false
        healthCheckTimer?.invalidate()
        healthCheckTimer = nil
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )
    }
    
    private func startEngine() {
        do {
            engine.stop()
            player.stop()
            engine = AVAudioEngine()
            player = AVAudioPlayerNode()
            
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: .mixWithOthers)
            try session.setActive(true)
            
            engine.attach(player)
            let format = engine.mainMixerNode.outputFormat(forBus: 0)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            scheduleSilence()
            try engine.start()
            player.play()
        } catch {
            NSLog("DownloadKeepAlive: %@", error.localizedDescription)
        }
    }
    
    private func scheduleSilence() {
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        let frameCount = AVAudioFrameCount(format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: frameCount
        ) else {
            return
        }
        
        buffer.frameLength = frameCount
        player.scheduleBuffer(buffer, at: nil, options: .loops)
    }
    
    private func startHealthCheck() {
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.recoverIfNeeded()
        }
        RunLoop.main.add(timer, forMode: .common)
        healthCheckTimer = timer
    }
    
    private func recoverIfNeeded() {
        guard isRunning,
              !engine.isRunning || !player.isPlaying else {
            return
        }
        
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning {
                try engine.start()
            }
            player.play()
        } catch {
            return
        }
    }
    
    @objc private func handleInterruption(_ notification: Notification) {
        guard isRunning,
              let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: typeValue) == .ended else {
            return
        }
        
        recoverIfNeeded()
    }
    
    @objc private func handleMediaServicesReset() {
        guard isRunning else {
            return
        }
        
        engine = AVAudioEngine()
        player = AVAudioPlayerNode()
        startEngine()
    }
}
