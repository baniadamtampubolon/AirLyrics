//
//  SpotifyPlayer.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-07-18.
//

import ScriptingBridge
import AppKit

class SpotifyPlayer: @MainActor Player {
    var spotifyScript: SpotifyApplication? = SBApplication(bundleIdentifier: "com.spotify.client")
    var trackID: String? {
        guard isRunning else { return nil }
        return spotifyScript?.currentTrack?.spotifyUrl?.spotifyProcessedUrl()
    }
    
    var albumName: String? {
        guard isRunning else { return nil }
        return spotifyScript?.currentTrack?.album
    }
    var artistName: String? {
        guard isRunning else { return nil }
        return spotifyScript?.currentTrack?.artist
    }
    var trackName: String? {
        guard isRunning else { return nil }
        return spotifyScript?.currentTrack?.name
    }
    
    @MainActor
    var currentTime: TimeInterval? {
        guard isRunning, let playerPosition = spotifyScript?.playerPosition else {
            return nil
        }
        let viewmodel = ViewModel.shared
        return playerPosition * 1000 + (viewmodel.spotifyConnectDelay ? Double(viewmodel.userDefaultStorage.spotifyConnectDelayCount) : 0) + (viewmodel.animatedDisplay ? 400 : 0) + (viewmodel.airplayDelay ?  -2000 : 0)
    }
    
    var duration: Int? {
        guard isRunning else { return nil }
        return spotifyScript?.currentTrack?.duration
    }
    var isRunning: Bool {
        if NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").first != nil {
            return true
        } else {
            return false
        }
    }
    var isPlaying: Bool {
        guard isRunning else { return false }
        return spotifyScript?.playerState == .playing
    }
    var isAuthorized: Bool {
        guard isRunning else {
            return false
        }
//        print("Raw value player state \(String(describing: spotifyScript?.playerState?.rawValue))")
        guard let raw = spotifyScript?.playerState?.rawValue, raw != 0 else {
            return false
        }
        return true
    }
    
    
    @MainActor
    func fixSpotifyLyricDrift() async throws {
        try await Task.sleep(nanoseconds: 2000000000)
        if isPlaying {
            print("LYRIC UPDATER'S LYRIC DRIFT FIX CALLED")
            spotifyScript?.play?()
        }
    }
    
    var volume: Int {
        guard isRunning else { return 0 }
        return spotifyScript?.soundVolume ?? 0
    }
    
    func decreaseVolume() {
        guard isRunning, let soundVolume = spotifyScript?.soundVolume else {
            return
        }
        spotifyScript?.setSoundVolume?(soundVolume-5)
    }
    func increaseVolume() {
        guard isRunning, let soundVolume = spotifyScript?.soundVolume else {
            return
        }
        spotifyScript?.setSoundVolume?(soundVolume+5)
    }
    func setVolume(to newVolume: Double) {
        guard isRunning else { return }
        spotifyScript?.setSoundVolume?(Int(newVolume))
    }
    func togglePlayback() {
        guard isRunning else { return }
        spotifyScript?.playpause?()
    }
    func rewind() {
        guard isRunning else { return }
        spotifyScript?.previousTrack?()
    }
    func forward() {
        guard isRunning else { return }
        spotifyScript?.nextTrack?()
    }
    
    var artworkImage: NSImage? {
        get async {
            guard isRunning else { return nil }
            guard let artworkUrlString = spotifyScript?.currentTrack?.artworkUrl, let artworkUrl = URL(string: artworkUrlString) else {
                print("\(#function) missing artworlUrl")
                return nil
            }
            do {
                let artwork = try await URLSession.shared.data(for: URLRequest(url: artworkUrl))
                return NSImage(data: artwork.0)
            } catch {
                print("\(#function) failed to download artwork \(error)")
                return nil
            }
        }
    }
    
    func activate() {
        spotifyScript?.activate()
    }
    var currentHoverItem: MenubarButtonHighlight = .activateSpotify
}
