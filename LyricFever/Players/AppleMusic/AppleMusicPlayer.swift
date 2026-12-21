//
//  AppleMusicPlayer.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-07-18.
//

import ScriptingBridge
import MusicKit
import AppKit
import MediaRemoteAdapter

@MainActor
class AppleMusicPlayer: @MainActor Player {
    var appleMusicScript: MusicApplication? = SBApplication(bundleIdentifier: "com.apple.Music")
    var cachedDurationMS: Int?
    var lastMediaRemotePayload: TrackInfo.Payload?

    var persistentID: String? {
        guard isRunning, let pid = appleMusicScript?.currentTrack?.persistentID, !pid.isEmpty else {
            return nil
        }
        return pid
    }
    var alternativeID: String? {
        guard isRunning else {
            return nil
        }
        return makeAlternativeID(artist: artistName, name: trackName ?? "")
    }

    func makeAlternativeID(artist: String?, name: String) -> String {
        let baseID = "\(artist ?? "")\(name)".trimmingCharacters(in: .whitespacesAndNewlines)
        if baseID.isEmpty {
            return "am_unknown"
        }
        return baseID.count == 22 ? baseID + "_" : baseID
    }

    func isSyntheticTrackKey(_ key: String) -> Bool {
        key.hasPrefix("am:")
    }

    func resolvedTrackKey(name: String, artist: String?, album: String?, notificationPersistentID: Any?) -> String {
        if let persistentID = self.persistentID, !persistentID.isEmpty {
            return persistentID
        }
        if let idString = notificationPersistentID as? String {
            let trimmed = idString.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, trimmed != "0" {
                return trimmed
            }
        } else if let idNumber = notificationPersistentID as? NSNumber {
            let value = idNumber.uint64Value
            if value != 0 {
                return String(format: "%016llX", value)
            }
        }
        return "am:\(artist ?? "")|\(name)|\(album ?? "")"
    }
    
    var albumName: String? {
        guard isRunning else { return nil }
        return appleMusicScript?.currentTrack?.album
    }
    var artistName: String? {
        guard isRunning else { return nil }
        return appleMusicScript?.currentTrack?.artist
    }
    var trackName: String? {
        guard isRunning else { return nil }
        return appleMusicScript?.currentTrack?.name
    }
    
    @MainActor
    var currentTime: TimeInterval? {
        guard isRunning else {
            return nil
        }
        let positionSeconds: TimeInterval?
        if let playerPosition = appleMusicScript?.playerPosition {
            positionSeconds = playerPosition
        } else if let elapsed = lastMediaRemotePayload?.currentElapsedTime {
            positionSeconds = elapsed
        } else {
            positionSeconds = nil
        }
        guard let positionSeconds else {
            return nil
        }
        let viewmodel = ViewModel.shared
        return positionSeconds * 1000 + 400 + (viewmodel.animatedDisplay ? 400 : 0) + (viewmodel.airplayDelay ? -2000 : 0)
    }
    var duration: Int? {
        guard isRunning else {
            return nil
        }
        if let seconds = appleMusicScript?.currentTrack?.duration, seconds > 0 {
            return Int(seconds * 1000)
        }
        if let cachedDurationMS, cachedDurationMS > 0 {
            return cachedDurationMS
        }
        if let durationMicros = lastMediaRemotePayload?.durationMicros, durationMicros > 0 {
            return Int(durationMicros / 1000.0)
        }
        print("Apple Music Player: Couldn't fetch duration")
        return nil
    }
    
    var isAuthorized: Bool {
        guard isRunning else {
            return false
        }
        guard let raw = appleMusicScript?.playerState?.rawValue, raw != 0 else {
            return false
        }
        return true
    }
    var isPlaying: Bool {
        guard isRunning else {
            return false
        }
        return appleMusicScript?.playerState == .playing
    }
    var isRunning: Bool {
        if NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").first != nil {
            return true
        } else {
            return false
        }
    }
    
    var volume: Int {
        guard isRunning else { return 0 }
        return appleMusicScript?.soundVolume ?? 0
    }
    
    func decreaseVolume() {
        guard isRunning, let soundVolume = appleMusicScript?.soundVolume else {
            return
        }
        appleMusicScript?.setSoundVolume?(soundVolume - 5)
    }
    func increaseVolume() {
        guard isRunning, let soundVolume = appleMusicScript?.soundVolume else {
            return
        }
        appleMusicScript?.setSoundVolume?(soundVolume + 5)
    }
    func setVolume(to newVolume: Double) {
        guard isRunning else { return }
        appleMusicScript?.setSoundVolume?(Int(newVolume))
    }
    func togglePlayback() {
        guard isRunning else { return }
        appleMusicScript?.playpause?()
    }
    func rewind() {
        guard isRunning else { return }
        appleMusicScript?.previousTrack?()
    }
    func forward() {
        guard isRunning else { return }
        appleMusicScript?.nextTrack?()
    }
    
    @MainActor
    var artworkImage: NSImage? {
        get async {
            guard isRunning else {
                return nil
            }
            if let mediaRemoteArtwork = lastMediaRemotePayload?.artwork {
                let payloadTitle = lastMediaRemotePayload?.title
                let currentTitle = self.trackName
                if payloadTitle == nil || currentTitle == nil || payloadTitle == currentTitle {
                    return mediaRemoteArtwork
                }
            }
            if let artwork = appleMusicScript?.currentTrack?.artworks?().firstObject as? MusicArtwork {
                if let image = artwork.data {
                    return image
                }
                if let rawData = artwork.rawData as? Data, let image = NSImage(data: rawData) {
                    return image
                }
            }
            print("AppleMusicPlayer artworkImage: nil data")
            return nil
        }
    }
    
    func activate() {
        appleMusicScript?.activate()
    }
    var currentHoverItem: MenubarButtonHighlight = .activateAppleMusic
}
