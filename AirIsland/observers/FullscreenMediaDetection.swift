//
//  FullscreenMediaDetection.swift
//  AirIsland
//
//  Created by Richard Kunkli on 06/09/2024.
//

import Foundation
import Combine
import Defaults
import MacroVisionKit

@MainActor
final class FullscreenMediaDetector: ObservableObject {
    static let shared = FullscreenMediaDetector()
    
    @Published var fullscreenStatus: [String: Bool] = [:]
    
    private var monitorTask: Task<Void, Never>?
    private var lastSpaces: [MacroVisionKit.FullScreenMonitor.SpaceInfo] = []
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        Defaults.publisher(.hideNotchOption, options: [])
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.updateStatus(with: self.lastSpaces)
                }
            }
            .store(in: &cancellables)
        MusicManager.shared.$bundleIdentifier
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                guard let self else { return }
                self.updateStatus(with: self.lastSpaces)
            }
            .store(in: &cancellables)
        startMonitoring()
    }
    
    deinit {
        monitorTask?.cancel()
    }
    
    private func startMonitoring() {
        monitorTask = Task { @MainActor in
            let stream = await FullScreenMonitor.shared.spaceChanges()
            for await spaces in stream {
                updateStatus(with: spaces)
            }
        }
    }
    
    private func updateStatus(with spaces: [MacroVisionKit.FullScreenMonitor.SpaceInfo]) {
        lastSpaces = spaces
        let option = Defaults[.hideNotchOption]
        let musicSourceBundle = MusicManager.shared.bundleIdentifier
        var newStatus: [String: Bool] = [:]
        
        for space in spaces {
            if let uuid = space.screenUUID {
                let shouldDetect: Bool
                switch option {
                case .never:
                    shouldDetect = false
                case .always:
                    shouldDetect = true
                case .nowPlayingOnly:
                    if let musicSourceBundle {
                        shouldDetect = space.runningApps.contains(musicSourceBundle)
                    } else {
                        shouldDetect = false
                    }
                }
                newStatus[uuid] = shouldDetect
            }
        }
        
        if self.fullscreenStatus != newStatus {
            self.fullscreenStatus = newStatus
        }
    }
}

