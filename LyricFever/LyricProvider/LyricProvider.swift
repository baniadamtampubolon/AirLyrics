//
//  LyricProvider.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-07-25.
//

import Foundation

protocol LyricProvider {
    var providerName: String { get }
    
    @MainActor
    func fetchNetworkLyrics(trackName: String, trackID: String, currentlyPlayingArtist: String?, currentAlbumName: String? ) async throws -> NetworkFetchReturn

    @MainActor
    func search(trackName: String, artistName: String) async throws -> [SongResult]
}

enum LyricMetadataNormalizer {
    private static let trackSuffixPatterns = [
        #"\s*[\(\[]\s*(?:feat\.?|ft\.?|featuring|with)\s+[^\)\]]+[\)\]]"#,
        #"\s*-\s*remaster(?:ed)?(?:\s*\d{4})?.*$"#,
        #"\s*[\(\[]\s*remaster(?:ed)?(?:\s*\d{4})?\s*[\)\]]"#
    ]

    private static let albumSuffixPatterns = [
        #"\s*-\s*(?:single|ep)\s*$"#,
        #"\s*[\(\[]\s*deluxe(?:\s+(?:edition|version))?\s*[\)\]]"#
    ]

    static func cleanTrackName(_ name: String) -> String {
        stripPatterns(trackSuffixPatterns, from: name)
    }

    static func cleanAlbumName(_ name: String) -> String {
        stripPatterns(albumSuffixPatterns, from: name)
    }

    private static func stripPatterns(_ patterns: [String], from input: String) -> String {
        var result = input
        for pattern in patterns {
            result = result.replacingOccurrences(
                of: pattern,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

