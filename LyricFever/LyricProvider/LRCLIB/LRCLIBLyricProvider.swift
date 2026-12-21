//
//  LRCLIBLyricProvider.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-06-16.
//

import Foundation

class LRCLIBLyricProvider: LyricProvider {
    var providerName = "LRCLIB Lyric Provider"
    // LRCLIB User Agent
    let LRCLIBUserAgentConfig = URLSessionConfiguration.default
    let LRCLIBUserAgentSession: URLSession
    
    init() {
//        LRCLIBUserAgentConfig.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_6_1) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Safari/605.1.15"]
        LRCLIBUserAgentConfig.httpAdditionalHeaders = ["User-Agent": "Lyric Fever v3.3 (https://github.com/aviwad/LyricFever)"]
        LRCLIBUserAgentSession = URLSession(configuration: LRCLIBUserAgentConfig)
    }
    
    @MainActor
    func fetchNetworkLyrics(trackName: String, trackID: String, currentlyPlayingArtist: String?, currentAlbumName: String?) async throws -> NetworkFetchReturn {
        guard let currentlyPlayingArtist, !currentlyPlayingArtist.isEmpty else {
            print("LRCLIB: artist missing")
            return NetworkFetchReturn(lyrics: [], colorData: nil)
        }

        let durationSeconds = ViewModel.shared.duration / 1000

        // Tier 1: exact /api/get with duration
        try Task.checkCancellation()
        if let exactLyrics = try await fetchExactLyrics(
            artist: currentlyPlayingArtist,
            track: trackName,
            album: currentAlbumName,
            durationSeconds: durationSeconds
        ), !exactLyrics.isEmpty {
            return NetworkFetchReturn(lyrics: exactLyrics, colorData: nil)
        }

        // Tier 2: cleaned track & album metadata with duration
        try Task.checkCancellation()
        let cleanedTrack = LyricMetadataNormalizer.cleanTrackName(trackName)
        let cleanedAlbum = currentAlbumName.map(LyricMetadataNormalizer.cleanAlbumName)
        if cleanedTrack != trackName || cleanedAlbum != currentAlbumName {
            if let cleanedLyrics = try await fetchExactLyrics(
                artist: currentlyPlayingArtist,
                track: cleanedTrack,
                album: cleanedAlbum,
                durationSeconds: durationSeconds
            ), !cleanedLyrics.isEmpty {
                return NetworkFetchReturn(lyrics: cleanedLyrics, colorData: nil)
            }
        }

        // Tier 3: /api/search fallback matching synced lyrics and closest duration
        try Task.checkCancellation()
        if let searchedLyrics = try await searchSyncedMatch(
            artist: currentlyPlayingArtist,
            track: cleanedTrack,
            durationSeconds: durationSeconds
        ), !searchedLyrics.isEmpty {
            return NetworkFetchReturn(lyrics: searchedLyrics, colorData: nil)
        }

        return NetworkFetchReturn(lyrics: [], colorData: nil)
    }

    @MainActor
    private func fetchExactLyrics(artist: String, track: String, album: String?, durationSeconds: Int) async throws -> [LyricLine]? {
        var items = [
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "track_name", value: track)
        ]
        if let album, !album.isEmpty {
            items.append(URLQueryItem(name: "album_name", value: album))
        }
        if durationSeconds > 0 {
            items.append(URLQueryItem(name: "duration", value: String(durationSeconds)))
        }
        guard let url = makeComponents(path: "/api/get", items: items).url else {
            return nil
        }
        print("LRCLIB /api/get: \(url.absoluteString)")
        let req = URLRequest(url: url)
        let (data, response) = try await LRCLIBUserAgentSession.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            return nil
        }
        guard let lrcLyrics = try? JSONDecoder().decode(LRCLIBLyrics.self, from: data) else {
            return nil
        }
        return lrcLyrics.lyrics
    }

    @MainActor
    private func searchSyncedMatch(artist: String, track: String, durationSeconds: Int) async throws -> [LyricLine]? {
        guard let url = makeComponents(path: "/api/search", items: [
            URLQueryItem(name: "track_name", value: track),
            URLQueryItem(name: "artist_name", value: artist)
        ]).url else {
            return nil
        }
        print("LRCLIB /api/search fallback: \(url.absoluteString)")
        let (data, response) = try await LRCLIBUserAgentSession.data(for: URLRequest(url: url))
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            return nil
        }
        guard let decoded = try? JSONDecoder().decode(PluralLRCLIBLyrics.self, from: data) else {
            return nil
        }
        let syncedEntries = decoded.lyrics.filter { !$0.lyrics.isEmpty }
        guard !syncedEntries.isEmpty else {
            return nil
        }
        if durationSeconds > 0 {
            let targetDuration = Double(durationSeconds)
            if let bestDurationMatch = syncedEntries
                .filter({ abs($0.duration - targetDuration) <= 8 })
                .min(by: { abs($0.duration - targetDuration) < abs($1.duration - targetDuration) }) {
                return bestDurationMatch.lyrics
            }
        }
        return syncedEntries.first?.lyrics
    }
    
    func fetchNetworkLyrics2(trackName: String, trackID: String, currentlyPlayingArtist: String?, currentAlbumName: String?) async throws -> NetworkFetchReturn {
        let artist = currentlyPlayingArtist?.replacingOccurrences(of: "&", with: "")
        let album = currentAlbumName?.replacingOccurrences(of: "&", with: "")
        let trackName = trackName.replacingOccurrences(of: "&", with: "")
        if let artist = artist, let album = album, let url = URL(string: "https://lrclib.net/api/get?artist_name=\(artist)&track_name=\(trackName)&album_name=\(album)") {
            print("the lrclib call is \(url.absoluteString)")
            let request = URLRequest(url: url)
            let urlResponseAndData = try await LRCLIBUserAgentSession.data(for: request)
            print(String(describing: urlResponseAndData.0))
            let lrcLyrics = try JSONDecoder().decode(LRCLIBLyrics.self, from: urlResponseAndData.0)
            return NetworkFetchReturn(lyrics: lrcLyrics.lyrics, colorData: nil)
        }
        return NetworkFetchReturn(lyrics: [], colorData: nil)
    }
    
    func search(trackName: String, artistName: String) async throws -> [SongResult] {
        guard let url = makeComponents(path: "/api/search", items: [
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "artist_name", value: artistName)
        ]).url else {
            print("MassSearch: LRCLIB: failed to generate URl")
            return []
        }
        print("LRCLIB /api/search: \(url.absoluteString)")
        let req = URLRequest(url: url)
        print("The request is \(req)")
        let urlResponseAndData = try await LRCLIBUserAgentSession.data(for: req)
        let lrcLyrics = try JSONDecoder().decode(PluralLRCLIBLyrics.self, from: urlResponseAndData.0)
        print("lrc downloaded")
        var results: [SongResult] = []
        for lyric in lrcLyrics.lyrics {
            print("lrc lyric: \(lyric.name)")
            results.append(SongResult(lyricType: "LRCLIB", songName: lyric.trackName, albumName: lyric.albumName, artistName: lyric.artistName, lyrics: lyric.lyrics))
        }
        return results
    }
    
    func makeComponents(path: String, items: [URLQueryItem]) -> URLComponents {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = "lrclib.net"
        comps.path = path
        comps.queryItems = items
        return comps
    }
}
