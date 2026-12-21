//
//  Untitled.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-07-17.
//

enum PlayerType: CustomStringConvertible, CaseIterable, Identifiable {
    var id: Self { self }

    var description: String {
        switch self {
            case .spotify:
                return "Spotify"
            case .appleMusic:
                return "Apple Music"
        }
    }
    
    var imageName: String {
        switch self {
            case .spotify:
                return "spotify"
            case .appleMusic:
                return "music"
        }
    }
    case spotify
    case appleMusic
}

enum PlayerSelectionMode: Int, CaseIterable, Identifiable, CustomStringConvertible {
    case auto = 0
    case spotify = 1
    case appleMusic = 2

    var id: Self { self }

    var description: String {
        switch self {
            case .auto:
                return "Auto (Spotify & Apple Music)"
            case .spotify:
                return "Spotify"
            case .appleMusic:
                return "Apple Music"
        }
    }
}
