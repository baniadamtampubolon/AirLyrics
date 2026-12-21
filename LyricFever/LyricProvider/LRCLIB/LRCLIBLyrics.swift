//
//  LRCLIBLyrics.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-08-05.
//

import Foundation


struct LRCLIBLyrics: Codable {
    let id: Int
    let name, trackName, artistName, albumName: String
    let duration: Double
    let instrumental: Bool
    let plainLyrics, syncedLyrics: String
    let lyrics: [LyricLine]
    
    enum CodingKeys: CodingKey {
        case id
        case name
        case trackName
        case artistName
        case albumName
        case duration
        case instrumental
        case plainLyrics
        case syncedLyrics
//        case lyrics
    }
    
    private static let lrcRegex = try! NSRegularExpression(pattern: #"\[(\d{1,2}:\d{2}\.\d{2,3})\]\s*(.*)"#)

    static func decodeLyrics(input: String) -> [LyricLine] {
        var lyricsArray: [LyricLine] = []
        let lines = input.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
        
        for line in lines {
            let matches = lrcRegex.matches(in: line, range: NSRange(line.startIndex..<line.endIndex, in: line))
            
            for match in matches {
                if let timestampRange = Range(match.range(at: 1), in: line),
                   let lyricsRange = Range(match.range(at: 2), in: line) {
                    let timestamp = String(line[timestampRange])
                    let lyrics = String(line[lyricsRange])
                    lyricsArray.append(LyricLine(startTime: timestamp.convertToTimeInterval(), words: lyrics))
                }
            }
        }
        
        return lyricsArray
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(Int.self, forKey: .id)
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.trackName = (try? container.decodeIfPresent(String.self, forKey: .trackName)) ?? ""
        self.artistName = (try? container.decodeIfPresent(String.self, forKey: .artistName)) ?? ""
        self.albumName = (try? container.decodeIfPresent(String.self, forKey: .albumName)) ?? ""
        self.duration = (try? container.decodeIfPresent(Double.self, forKey: .duration)) ?? 0
        self.instrumental = (try? container.decodeIfPresent(Bool.self, forKey: .instrumental)) ?? false
        if instrumental {
            self.plainLyrics = ""
            self.syncedLyrics = ""
            self.lyrics = []
        } else {
            self.plainLyrics = (try? container.decodeIfPresent(String.self, forKey: .plainLyrics)) ?? ""
            self.syncedLyrics = (try? container.decodeIfPresent(String.self, forKey: .syncedLyrics)) ?? ""
            self.lyrics = LRCLIBLyrics.decodeLyrics(input: syncedLyrics)
        }
//        self.lyrics = try container.decode([LyricLine].self, forKey: .lyrics)
    }
}
