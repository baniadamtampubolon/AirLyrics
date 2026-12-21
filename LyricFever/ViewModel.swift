//
//  viewModel.swift
//  SpotifyLyricsInMenubar
//
//  Created by Avi Wadhwa on 14/08/23.
//

import Foundation
#if os(macOS)
#endif
import CoreData
import AmplitudeSwift
import SwiftUI
import MediaPlayer
#if os(macOS)
import WebKit
import Translation
import KeyboardShortcuts
import MediaRemoteAdapter
#endif

@MainActor
@Observable class ViewModel {
    static let shared = ViewModel()
    
    // Apple Music Tahoe broken AppleScript workaround
    let musicController = MediaController()
//    var appleMusicUniqueIdentifier: String?

    var currentlyPlaying: String?
    
    var currentVolume: Int = 0
    var isStopped = false
    
    var artworkImage: NSImage?
    var currentArtworkURL: URL?

    var duration: Int = 0
    var currentTime = CurrentTimeWithStoredDate(currentTime: 0)
    
    var formattedCurrentTime: String {
        let baseTime = currentTime.currentTime
        let totalSeconds = Int(baseTime) / 1000
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.zeroFormattingBehavior = [.pad]
        return formatter.string(from: TimeInterval(totalSeconds)) ?? "0:00"
    }
    private func initAppleMusicWorkaround() {
        musicController.onTrackInfoReceived = { (data: TrackInfo?) in
            print("Track info received")
            Task { @MainActor in
                guard let payload = data?.payload else {
                    return
                }
                let isAppleMusicPayload = payload.bundleIdentifier == "com.apple.Music" || payload.applicationName == "Music"
                guard isAppleMusicPayload else {
                    return
                }

                self.appleMusicPlayer.lastMediaRemotePayload = payload

                guard self.currentPlayer == .appleMusic else {
                    return
                }
                if let durationMicros = payload.durationMicros, durationMicros > 0, self.duration <= 0 {
                    self.duration = Int(durationMicros / 1000.0)
                }

                let activeAppleMusicTitle = self.appleMusicPlayer.trackName ?? self.currentlyPlayingName
                let matchesCurrentTrack = payload.title == nil || activeAppleMusicTitle == nil || payload.title == activeAppleMusicTitle

                if let artwork = payload.artwork, matchesCurrentTrack {
                    self.artworkImage = artwork
                    self.applyAppleMusicArtworkBackground(artwork)
                } else if self.currentlyPlaying == nil {
                    self.artworkImage = nil
                    print("Apple Music Artwork Workaround: Ignoring No Artwork")
                }
            }
        }
        musicController.startListening()
    }
    
    func formattedCurrentTime(for date: Date) -> String {
        let baseTime = currentTime.currentTime
        let delta = date.timeIntervalSince(currentTime.storedDate)
//        print("Formatted Current Time: delta is \(delta)")
        let totalSeconds = Int((baseTime + delta) / 1000)
//        print("total seconds should be \(totalSeconds)")
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.zeroFormattingBehavior = [.pad]
        return formatter.string(from: TimeInterval(totalSeconds)) ?? "0:00"
    }
    
    var formattedDuration: String {
        let totalSeconds = duration / 1000
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.zeroFormattingBehavior = [.pad]
        return formatter.string(from: TimeInterval(totalSeconds)) ?? "0:00"
    }
    
    #if os(macOS)
    var updaterService = UpdaterService()
    var appleMusicPlayer = AppleMusicPlayer()
    var spotifyPlayer = SpotifyPlayer()
    #else
    var currentTab = TabType.nowPlaying
    var spotifyPlayer = TVSpotifyPlayer()
    var hasWebApiOnboarded = false
    #endif
    
    var currentPlayerInstance: Player {
        #if os(macOS)
        switch currentPlayer {
            case .appleMusic:
                return appleMusicPlayer
            case .spotify:
                return spotifyPlayer
        }
        #else
        return spotifyPlayer
        #endif
    }
    
    #if os(macOS)
    var translationSessionConfig: TranslationSession.Configuration?
    #endif
    var userDefaultStorage = UserDefaultStorage()
    
    #if os(macOS)
    // Karaoke Font
    var karaokeFont: NSFont
    
    // nil to deal with previously saved songs that don't have lang saved with them
    // or for LRCLIB
    var currentBackground: Color? = nil
    
    var animatedDisplay: Bool {
        get {
            displayKaraoke || fullscreen
        }
        set {
            
        }
    }
    
    var canDisplayLyrics: Bool {
        showLyrics && !lyricsIsEmptyPostLoad
    }

    var displayKaraoke: Bool {
        get {
            showLyrics && isPlaying && userDefaultStorage.karaoke && !karaokeModeHovering && (currentlyPlayingLyricsIndex != nil)
        }
        set {
            
        }
    }
    var displayFullscreen: Bool {
        get {
            fullscreen
        }
        set {
            if fullscreen {
                NSApp.windows.first {$0.identifier?.rawValue == "fullscreen"}?.makeKeyAndOrderFront(self)
                NSApplication.shared.activate(ignoringOtherApps: true)
            } else {
                fullscreen = true
                NSApp.setActivationPolicy(.regular)
            }
        }
    }
    var currentlyPlayingAppleMusicPersistentID: String? = nil
    #endif
    
    var currentlyPlayingName: String? {
        didSet { updateTouchBar() }
    }
    var currentlyPlayingArtist: String?
    var currentAlbumName: String?
    var currentlyPlayingLyrics: [LyricLine] = []
    var currentlyPlayingLyricsIndex: Int? {
        didSet { updateTouchBar() }
    }
    var isPlaying: Bool = false {
        didSet { updateTouchBar() }
    }
    var romanizedLyrics: [String] = [] {
        didSet { updateTouchBar() }
    }
    var chineseConversionLyrics: [String] = [] {
        didSet { updateTouchBar() }
    }
    var translatedLyric: [String] = [] {
        didSet { updateTouchBar() }
    }
    var showLyrics = true {
        didSet { updateTouchBar() }
    }

    private func updateTouchBar() {
        #if os(macOS)
        TouchBarController.shared.updateLyric(text: currentLyricText)
        #endif
    }
    
    var currentLyricText: String? {
        if userDefaultStorage.hasOnboarded {
            if isPlaying, showLyrics, let index = currentlyPlayingLyricsIndex, index >= 0 {
                if translationExists, index < translatedLyric.count {
                    return translatedLyric[index]
                } else if index < romanizedLyrics.count {
                    return romanizedLyrics[index]
                } else if index < chineseConversionLyrics.count {
                    return chineseConversionLyrics[index]
                } else if index < currentlyPlayingLyrics.count {
                    return currentlyPlayingLyrics[index].words
                }
            } else if let currentlyPlayingName = currentlyPlayingName, let currentlyPlayingArtist = currentlyPlayingArtist {
                return "\(currentlyPlayingName) - \(currentlyPlayingArtist)"
            }
        }
        return nil
    }
    #if os(macOS)
    var fullscreen = false
    var spotifyConnectDelay: Bool = false
    var airplayDelay: Bool = false
    #endif
    var isFetchingTranslation = false
    var translationExists: Bool { !translatedLyric.isEmpty}
    
    // CoreData container (for saved lyrics)
    let coreDataContainer: NSPersistentContainer
    
    // Logging / Analytics
    let amplitude = Amplitude(configuration: .init(apiKey: amplitudeKey))
    
    var isHearted = false
    
    // Async Tasks (Lyrics fetch, Apple Music -> Spotify ID fetch, Lyrics Updater)
    private var currentFetchTask: Task<[LyricLine], Error>?
    private var currentLyricsUpdaterTask: Task<Void,Error>?
    private var currentLyricsDriftFix: Task<Void,Error>?
    var isFetching = false
    private var currentAppleMusicFetchTask: Task<Void,Error>?
    
    // Songs are translated to user locale
    let systemLocale: Locale
    let systemLocaleString: String
    var translationSourceLanguage: Locale.Language?
//    var translationTargetLanguage: Locale.Language?
    var userLocaleLanguage: Locale.Language {
        if let translationTargetLanguage = userDefaultStorage.translationTargetLanguage {
            return translationTargetLanguage
        } else {
            return systemLocale.language
        }
    }
    var userLocaleLanguageString: String {
        if let translationTargetLanguage = userDefaultStorage.translationTargetLanguage, let translationTargetLanguageString = Locale.current.localizedString(forIdentifier: translationTargetLanguage.minimalIdentifier) {
            return translationTargetLanguageString
        } else {
            return systemLocaleString
        }
    }

    // Override menubar with an update message
    var mustUpdateUrgent: Bool = false

    // Delayed variable to hook onto for fullscreen (whether to display lyrics or not)
    // Prevents flickering that occurs when we directly bind to currentlyPlayingLyrics.isEmpty()
    var lyricsIsEmptyPostLoad: Bool = true
    
    #if os(macOS)
    // UI element used to hide if karaokeModeHoveringSetting is true
    var karaokeModeHovering: Bool = false
    
    #endif
    
    #if os(macOS)
    var activePlayer: PlayerType = .spotify

    var playerSelectionMode: PlayerSelectionMode {
        get {
            PlayerSelectionMode(rawValue: userDefaultStorage.playerSelectionMode) ?? .auto
        }
        set {
            userDefaultStorage.playerSelectionMode = newValue.rawValue
        }
    }

    var currentPlayer: PlayerType {
        get {
            switch playerSelectionMode {
                case .auto:
                    return activePlayer
                case .spotify:
                    return .spotify
                case .appleMusic:
                    return .appleMusic
            }
        } set {
            activePlayer = newValue
            userDefaultStorage.spotifyOrAppleMusic = (newValue == .appleMusic)
            switch newValue {
                case .spotify:
                    if playerSelectionMode == .appleMusic {
                        playerSelectionMode = .spotify
                    }
                case .appleMusic:
                    if playerSelectionMode == .spotify {
                        playerSelectionMode = .appleMusic
                    }
            }
        }
    }

    private func detectPreferredAutoPlayer() -> PlayerType {
        if appleMusicPlayer.isRunning && appleMusicPlayer.isPlaying {
            return .appleMusic
        } else if spotifyPlayer.isRunning && spotifyPlayer.isPlaying {
            return .spotify
        } else if appleMusicPlayer.isRunning && appleMusicPlayer.isAuthorized && !(spotifyPlayer.isRunning && spotifyPlayer.isAuthorized) {
            return .appleMusic
        } else if spotifyPlayer.isRunning && spotifyPlayer.isAuthorized && !(appleMusicPlayer.isRunning && appleMusicPlayer.isAuthorized) {
            return .spotify
        } else {
            return userDefaultStorage.spotifyOrAppleMusic ? .appleMusic : .spotify
        }
    }

    func switchActivePlayerIfAllowed(to target: PlayerType, isIncomingPlaying: Bool) -> Bool {
        switch playerSelectionMode {
            case .spotify:
                return target == .spotify
            case .appleMusic:
                return target == .appleMusic
            case .auto:
                if activePlayer == target {
                    return true
                }
                let shouldSwitch = isIncomingPlaying || !currentPlayerInstance.isRunning || !currentPlayerInstance.isPlaying
                guard shouldSwitch else {
                    return false
                }
                print("Auto-switching active player from \(activePlayer) to \(target)")
                resetTrackStateForPlayerSwitch()
                activePlayer = target
                userDefaultStorage.spotifyOrAppleMusic = (target == .appleMusic)
                return true
        }
    }

    private func clearPlaybackMetadataAndLyrics() {
        currentlyPlayingAppleMusicPersistentID = nil
        currentlyPlaying = nil
        currentlyPlayingName = nil
        currentlyPlayingArtist = nil
        currentAlbumName = nil
        currentlyPlayingLyricsIndex = nil
        currentlyPlayingLyrics = []
        translatedLyric = []
        romanizedLyrics = []
        chineseConversionLyrics = []
        artworkImage = nil
        currentBackground = nil
        lyricsIsEmptyPostLoad = true
        duration = 0
        currentTime = CurrentTimeWithStoredDate(currentTime: 0)
    }

    func resetTrackStateForPlayerSwitch() {
        currentFetchTask?.cancel()
        currentLyricsUpdaterTask?.cancel()
        currentLyricsDriftFix?.cancel()
        currentAppleMusicFetchTask?.cancel()
        isFetching = false
        isPlaying = false
        isStopped = false
        clearPlaybackMetadataAndLyrics()
    }

    func handlePlayerModeChange() {
        let resolvedTarget: PlayerType
        switch playerSelectionMode {
            case .spotify:
                resolvedTarget = .spotify
            case .appleMusic:
                resolvedTarget = .appleMusic
            case .auto:
                resolvedTarget = detectPreferredAutoPlayer()
        }

        let currentTrackMismatch = currentPlayerInstance.isRunning && (currentlyPlayingName != currentPlayerInstance.trackName)
        if activePlayer != resolvedTarget || currentTrackMismatch {
            resetTrackStateForPlayerSwitch()
        }
        activePlayer = resolvedTarget
        userDefaultStorage.spotifyOrAppleMusic = (resolvedTarget == .appleMusic)

        guard userDefaultStorage.hasOnboarded else { return }
        if isPlayerRunning {
            isPlaying = currentPlayerInstance.isPlaying
            setCurrentProperties()
        } else {
            isPlaying = false
        }
    }
    #else
    @ObservationIgnored var currentPlayer: Player {
        return spotifyPlayer
    }
    #endif
    
    var currentDuration: Int? {
        currentPlayerInstance.duration
    }
    var isPlayerRunning: Bool {
        currentPlayerInstance.isRunning
    }
    
    var spotifyLyricProvider = SpotifyLyricProvider()
    var lRCLyricProvider = LRCLIBLyricProvider()
    var netEaseLyricProvider = NetEaseLyricProvider()
    #if os(macOS)
    var localFileUploadProvider = LocalFileUploadProvider()
    #endif
    @ObservationIgnored lazy var allNetworkLyricProviders: [LyricProvider] = [spotifyLyricProvider, lRCLyricProvider, netEaseLyricProvider]
    
    // custom order because LRCLIB is tweaking for the time being
    @ObservationIgnored lazy var allNetworkLyricProvidersForSearch: [LyricProvider] = [spotifyLyricProvider, netEaseLyricProvider, lRCLyricProvider]
    
    var isFirstFetch = true
    
    init() {
        // Set our user locale for translation language
        systemLocale = Locale.preferredLocale()
        systemLocaleString = Locale.preferredLocaleString() ?? ""
        
        #if os(macOS)
        // Generate user-saved font and load it
        let karaokeFontSize: Double = UserDefaults.standard.double(forKey: "karaokeFontSize")
        let karaokeFontName: String? = UserDefaults.standard.string(forKey: "karaokeFontName")
        if let karaokeFontName, karaokeFontSize != 0, let ourKaraokeFont = NSFont(name: karaokeFontName, size: karaokeFontSize) {
            karaokeFont = ourKaraokeFont
        } else {
            karaokeFont = NSFont.boldSystemFont(ofSize: 30)
        }
        #endif
        
        
        // Load our CoreData container for Lyrics
        coreDataContainer = NSPersistentContainer(name: "Lyrics")
        
        initAppleMusicWorkaround()
        
        coreDataContainer.loadPersistentStores { description, error in
            if let error = error {
                fatalError("Error: \(error.localizedDescription)")
            }
            self.coreDataContainer.viewContext.mergePolicy = NSMergePolicy.overwrite
        }
        #if os(macOS)
        migrateTimestampsIfNeeded(context: coreDataContainer.viewContext)

        KeyboardShortcuts.onKeyUp(for: .init("karaoke")) { [self] in
            userDefaultStorage.karaoke.toggle()
        }
        KeyboardShortcuts.onKeyUp(for: .init("lyrics")) { [self] in
            showLyrics.toggle()
        }
        KeyboardShortcuts.onKeyUp(for: .init("translate")) { [self] in
            userDefaultStorage.translate.toggle()
        }
        KeyboardShortcuts.onKeyUp(for: .init("romanize")) { [self] in
            userDefaultStorage.romanize.toggle()
        }
        KeyboardShortcuts.onKeyUp(for: .init("fullscreen")) { [self] in
            displayFullscreen.toggle()
        }

        switch playerSelectionMode {
            case .spotify:
                activePlayer = .spotify
            case .appleMusic:
                activePlayer = .appleMusic
            case .auto:
                activePlayer = detectPreferredAutoPlayer()
        }
        userDefaultStorage.spotifyOrAppleMusic = (activePlayer == .appleMusic)
        
        // Check if user must urgently update (overrides menubar)
        Task {
            mustUpdateUrgent = await updaterService.urgentUpdateExists
        }
        
        // onAppear()
        print("on appear running")
        if userDefaultStorage.latestUpdateWindowShown < 23 {
            return
        }
        #endif
        guard userDefaultStorage.hasOnboarded else {
            return
        }
        guard isPlayerRunning else {
            return
        }
        print("Application just started. lets check whats playing")
        
        isPlaying = currentPlayerInstance.isPlaying
        if !currentPlayerInstance.isAuthorized {
            #if os(macOS)
            if playerSelectionMode == .auto {
                let alternatePlayer: Player = (currentPlayer == .appleMusic) ? spotifyPlayer : appleMusicPlayer
                if !(alternatePlayer.isRunning && alternatePlayer.isAuthorized) {
                    userDefaultStorage.hasOnboarded = false
                }
            } else {
                userDefaultStorage.hasOnboarded = false
            }
            #else
            userDefaultStorage.hasOnboarded = false
            #endif
        }
        guard userDefaultStorage.hasOnboarded else {
            return
        }
        
    }
    
    @MainActor
    func fetchAllNetworkLyrics() async -> NetworkFetchReturn {
        guard let currentlyPlaying, let currentlyPlayingName else {
            return NetworkFetchReturn(lyrics: [], colorData: nil)
        }
        for networkLyricProvider in allNetworkLyricProviders {
            do {
                print("FetchAllNetworkLyrics: fetching from \(networkLyricProvider.providerName)")
                let lyrics = try await networkLyricProvider.fetchNetworkLyrics(trackName: currentlyPlayingName, trackID: currentlyPlaying, currentlyPlayingArtist: currentlyPlayingArtist, currentAlbumName: currentAlbumName)
                if !lyrics.lyrics.isEmpty {
                    amplitude.track(eventType: "\(networkLyricProvider.providerName) Fetch")
                    print("FetchAllNetworkLyrics: returning lyrics from \(networkLyricProvider.providerName)")
                    // thats how i save to coredata
                    let _ = SongObject(from: lyrics.lyrics, with: coreDataContainer.viewContext, trackID: currentlyPlaying, trackName: currentlyPlayingName)
                    saveCoreData()
                    return lyrics
                } else if networkLyricProvider is SpotifyLyricProvider {
                    print("FetchAllNetworkLyrics: no lyrics from \(networkLyricProvider.providerName)")
                    handleSpotifyNoLyricsFallback()
                } else {
                    print("FetchAllNetworkLyrics: no lyrics from \(networkLyricProvider.providerName)")
                }
            } catch {
                print("Caught exception on \(networkLyricProvider.providerName): \(error)")
            }
        }
        return NetworkFetchReturn(lyrics: [], colorData: nil)
    }
    
    #if os(macOS)
    func refreshLyrics() async throws {
        if currentPlayer == .appleMusic {
            print("Refresh Lyrics: Checking Apple Music track ID")
            if currentlyPlayingAppleMusicPersistentID == nil, let trackName = currentlyPlayingName, !trackName.isEmpty {
                currentlyPlayingAppleMusicPersistentID = appleMusicPlayer.resolvedTrackKey(
                    name: trackName,
                    artist: currentlyPlayingArtist,
                    album: currentAlbumName,
                    notificationPersistentID: nil
                )
            }
            if currentlyPlaying == nil {
                await appleMusicStarter()
                return
            }
            if let currentID = currentlyPlaying, currentID.count != 22,
               !userDefaultStorage.cookie.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let artist = currentlyPlayingArtist, let name = currentlyPlayingName,
               let spotifyResult = try? await spotifyLyricProvider.searchForTrackForAppleMusic(artist: artist, track: name) {
                self.currentlyPlayingName = spotifyResult.SpotifyName
                self.currentlyPlayingArtist = spotifyResult.SpotifyArtist
                self.currentAlbumName = spotifyResult.SpotifyAlbum
                if let persistentID = currentlyPlayingAppleMusicPersistentID, !appleMusicPlayer.isSyntheticTrackKey(persistentID) {
                    let mapping = PersistentIDToSpotify(context: coreDataContainer.viewContext)
                    mapping.persistentID = persistentID
                    mapping.spotifyID = spotifyResult.SpotifyID
                    saveCoreData()
                }
                self.currentlyPlaying = spotifyResult.SpotifyID
                return
            }
        }
        guard let currentlyPlaying, let currentlyPlayingName else {
            return
        }
        print("Calling refresh lyrics")
        guard let finalLyrics = await self.fetch(for: currentlyPlaying, currentlyPlayingName, checkCoreDataFirst: false) else {
            print("Refresh Lyrics: Failed to run network fetch")
            return
        }
        if finalLyrics.isEmpty {
            currentlyPlayingLyricsIndex = nil
        }
        setNewLyricsColorTranslationRomanizationAndStartUpdater(with: finalLyrics)
    }

    func applyAppleMusicArtworkBackground(_ image: NSImage) {
        let colorInt = image.findWhiteTextLegibleMostSaturatedDominantColor()
        self.currentBackground = intToRGB(colorInt)
        if let currentlyPlaying {
            ColorDataService.saveColorToCoreData(trackID: currentlyPlaying, songColor: colorInt)
        }
    }
    
    func callColorDataServiceOnLyricColorOrArtwork(colorData: Int32?) {
        if currentPlayer == .appleMusic {
            if let currentlyPlaying, let backgroundColor = artworkImage?.findWhiteTextLegibleMostSaturatedDominantColor() {
                ColorDataService.saveColorToCoreData(trackID: currentlyPlaying, songColor: backgroundColor)
                self.currentBackground = intToRGB(backgroundColor)
                print("ViewModel Refresh Lyrics: New color \(backgroundColor) saved for track \(currentlyPlaying)")
            }
        } else {
            if let currentlyPlaying, let backgroundColor = colorData {
                ColorDataService.saveColorToCoreData(trackID: currentlyPlaying, songColor: backgroundColor)
                print("ViewModel Refresh Lyrics: New color \(backgroundColor) saved for track \(currentlyPlaying)")
            }
        }
    }
    
    // Run only on first 2.1 run. Strips whitespace from saved lyrics, and extends final timestamp to prevent karaoke mode racecondition (as well as song on loop race condition)
    func migrateTimestampsIfNeeded(context: NSManagedObjectContext) {
        if !userDefaultStorage.hasMigrated {
            let fetchRequest: NSFetchRequest<SongObject> = SongObject.fetchRequest()
            do {
                let objects = try context.fetch(fetchRequest)
                for object in objects {
                    var timestamps = object.lyricsTimestamps
                    if let lastIndex = timestamps.indices.last {
                        timestamps[lastIndex] = timestamps[lastIndex] + 5000
                        object.lyricsTimestamps = timestamps
                    }
                    var strings = object.lyricsWords
                    let indicesToRemove = strings.indices.filter { strings[$0].isEmpty }
                    strings.removeAll { $0.isEmpty }
                    for index in indicesToRemove.reversed() {
                        timestamps.remove(at: index)
                    }

                    // Update the object properties
                    object.lyricsWords = strings
                    object.lyricsTimestamps = timestamps
                }
                try context.save()
                
                // Mark migration as done
                userDefaultStorage.hasMigrated = true
            } catch {
                print("Error migrating data: \(error)")
            }
        }
    }
    
    // Runs once user has completed Spotify log-in. Attempt to extract cookie
    func checkIfLoggedIn() {
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
            if let temporaryCookie = cookies.first(where: {$0.name == "sp_dc"}) {
                print("found the sp_dc cookie")
                self.userDefaultStorage.cookie = temporaryCookie.value
                NotificationCenter.default.post(name: Notification.Name("didLogIn"), object: nil)
            }
        }
    }
    
    func openSettings(_ openWindow: OpenWindowAction) {
        openWindow(id: "onboarding")
        NSApplication.shared.activate(ignoringOtherApps: true)
//        // send notification to check auth
//        NotificationCenter.default.post(name: Notification.Name("didClickSettings"), object: nil)
    }
    #endif
    
    func toggleLyrics() {
        if showLyrics {
            startLyricUpdater()
        } else {
            stopLyricUpdater()
        }
    }
    
    func openTranslationHelpOnFirstRun(_ openURL: OpenURLAction) {
        if !userDefaultStorage.hasTranslated {
            openURL(URL(string: "https://aviwadhwa.com/TranslationHelp")!)
        }
        userDefaultStorage.hasTranslated = true
    }
    
    @MainActor
    func translationTask(_ session: TranslationSession) async {
        isFetchingTranslation = true
        let translationResponse = await TranslationService.translationTask(session, request: currentlyPlayingLyrics.map { TranslationSession.Request(lyric: $0) })
        
        switch translationResponse {
            case .success(let array):
                print("Translation Service: isFetchingTranslation set to false due to success")
                isFetchingTranslation = false
                if currentlyPlayingLyrics.count == array.count {
                    translatedLyric = array.map {
                        $0.targetText
                    }
                }
            case .needsConfigUpdate(let language):
                // TODO: why do i sleep?
//                try? await Task.sleep(for: .seconds(1))
                translationSessionConfig = TranslationSession.Configuration(source: language, target: userLocaleLanguage)
            case .failure:
                print("Translation Service: isFetchingTranslation set to false due to failure")
                isFetchingTranslation = false
                return
        }
    }
    
    func romanizeDidChange() {
        if userDefaultStorage.romanize {
            // Generate romanized lyrics from chinese conversion
            if !chineseConversionLyrics.isEmpty {
                print("Romanized Lyrics generated from romanize value change for song \(String(describing: currentlyPlaying)) with chinese conversion")
                romanizedLyrics = chineseConversionLyrics.compactMap({
                    RomanizerService.generateRomanizedLyric(LyricLine(startTime: 0, words: $0))
                })
            // Generate romanized lyrics from original lyrics
            } else {
                print("Romanized Lyrics generated from romanize value change for song \(String(describing: currentlyPlaying))")
                romanizedLyrics = currentlyPlayingLyrics.compactMap({
                    RomanizerService.generateRomanizedLyric($0)
                })
            }
            
//            romanizeMetadata()
        } else {
            romanizedLyrics = []
        }
    }
    
    // Only called when Romanize is true
//    func romanizeMetadata() {
//        // Generate romanized metadata from name & artist
//        if userDefaultStorage.romanizeMetadata, let currentlyPlayingName, let romanizedName = RomanizerService.generateRomanizedString(currentlyPlayingName), let currentlyPlayingArtist, let romanizedArtist = RomanizerService.generateRomanizedString(currentlyPlayingArtist) {
//            self.currentlyPlayingName = romanizedName
//            self.currentlyPlayingArtist = romanizedArtist
//        }
//    }
    
    func romanizeName(_ currentlyPlayingName: String) -> String? {
        if let romanizedName = RomanizerService.generateRomanizedString(currentlyPlayingName) {
            return romanizedName
        }
        return nil
    }
    
    func romanizeArtist(_ currentlyPlayingArtist: String) -> String? {
        if let romanizedArtist = RomanizerService.generateRomanizedString(currentlyPlayingArtist) {
            return romanizedArtist
        }
        return nil
    }
    
    func chinesePreferenceDidChange() {
        if let chinesePreference = ChineseConversion(rawValue: userDefaultStorage.chinesePreference), chinesePreference != .none {
            print("Generating Chinese conversion for song \(String(describing: currentlyPlaying)) to chinese style \(chinesePreference.description)")
            //TODO: check if Task was cancelled
            let chineseConversionLyrics: [String] = currentlyPlayingLyrics.compactMap({
                switch chinesePreference {
                    case .none:
                        return nil
                    case .simplified:
                        return RomanizerService.generateMainlandTransliteration($0)
                    case .traditionalNeutral:
                        return RomanizerService.generateTraditionalNeutralTransliteration($0)
                    case .traditionalTaiwan:
                        return RomanizerService.generateTaiwanTransliteration($0)
                    case .traditionalHK:
                        return RomanizerService.generateHongKongTransliteration($0)
                }
            })
            //TODO: check if Task was cancelled
            if !Task.isCancelled {
                self.chineseConversionLyrics = chineseConversionLyrics
            }
        } else {
            chineseConversionLyrics = []
        }
    }
    
    #if os(macOS)
    func saveKaraokeFontOnTermination() {
        // This code will be executed just before the app terminates
     UserDefaults.standard.set(karaokeFont.fontName, forKey: "karaokeFontName")
     UserDefaults.standard.set(Double(karaokeFont.pointSize), forKey: "karaokeFontSize")
    }
    
    func appleMusicPlaybackDidChange(_ notification: Notification) {
        let state = notification.userInfo?["Player State"] as? String
        let isIncomingPlaying = (state == "Playing")
        guard switchActivePlayerIfAllowed(to: .appleMusic, isIncomingPlaying: isIncomingPlaying) else {
            return
        }

        if state == "Stopped" {
            currentAppleMusicFetchTask?.cancel()
            currentFetchTask?.cancel()
            stopLyricUpdater()
            isPlaying = false
            isStopped = true
            isFetching = false
            clearPlaybackMetadataAndLyrics()
            appleMusicPlayer.cachedDurationMS = nil
            appleMusicPlayer.lastMediaRemotePayload = nil
            return
        }

        isStopped = false

        let rawName = (notification.userInfo?["Name"] as? String) ?? appleMusicPlayer.trackName
        guard let trackName = rawName, !trackName.isEmpty else {
            stopLyricUpdater()
            isPlaying = false
            clearPlaybackMetadataAndLyrics()
            return
        }

        let artist = (notification.userInfo?["Artist"] as? String) ?? appleMusicPlayer.artistName
        let album = (notification.userInfo?["Album"] as? String) ?? appleMusicPlayer.albumName

        if let totalTimeMS = (notification.userInfo?["Total Time"] as? NSNumber)?.intValue, totalTimeMS > 0 {
            appleMusicPlayer.cachedDurationMS = totalTimeMS
            self.duration = totalTimeMS
        } else if let duration = currentPlayerInstance.duration, duration > 0 {
            self.duration = duration
        }

        let trackKey = appleMusicPlayer.resolvedTrackKey(
            name: trackName,
            artist: artist,
            album: album,
            notificationPersistentID: notification.userInfo?["PersistentID"]
        )

        let isSameTrack = (trackKey == currentlyPlayingAppleMusicPersistentID)
        let wasPlaying = isPlaying

        if !isSameTrack {
            if appleMusicPlayer.lastMediaRemotePayload?.title != trackName {
                appleMusicPlayer.lastMediaRemotePayload = nil
                self.artworkImage = nil
                self.currentBackground = nil
            }
            self.currentlyPlayingName = trackName
            self.currentlyPlayingArtist = artist
            self.currentAlbumName = album
        } else if self.currentlyPlayingName == nil {
            self.currentlyPlayingName = trackName
            self.currentlyPlayingArtist = artist
            self.currentAlbumName = album
        }

        if isIncomingPlaying {
            print("Apple Music is playing")
            isPlaying = true
            if isSameTrack && wasPlaying && !currentlyPlayingLyrics.isEmpty && showLyrics && userDefaultStorage.hasOnboarded {
                currentlyPlayingLyricsIndex = nil
                startLyricUpdater()
            }
        } else {
            print("Apple Music paused. timer canceled")
            isPlaying = false
        }

        if !isSameTrack {
            print("REOPEN: Apple Music trackKey is \(trackKey) for \(trackName)")
            currentlyPlayingAppleMusicPersistentID = trackKey
        }
    }
    
    func spotifyPlaybackDidChange(_ notification: Notification) {
        let state = notification.userInfo?["Player State"] as? String
        let isIncomingPlaying = (state == "Playing")
        guard switchActivePlayerIfAllowed(to: .spotify, isIncomingPlaying: isIncomingPlaying) else {
            return
        }
        if state == "Stopped" {
            currentLyricsDriftFix?.cancel()
            isPlaying = false
            isStopped = true
            return
        }
        isStopped = false
        let wasPlaying = isPlaying
        if isIncomingPlaying {
            print("is playing")
            isPlaying = true
        } else {
            print("paused. timer canceled")
            isPlaying = false
            // manually cancels the lyric-updater task bc media is paused
        }
        print(notification.userInfo?["Track ID"] as? String)
        let incomingTrackID = (notification.userInfo?["Track ID"] as? String)?.spotifyProcessedUrl()
        let incomingName = (notification.userInfo?["Name"] as? String)
        if let incomingTrackID, !incomingTrackID.isEmpty, let incomingName, !incomingName.isEmpty, let duration = currentPlayerInstance.duration {
            let isSameTrack = (incomingTrackID == self.currentlyPlaying)
            self.currentlyPlaying = incomingTrackID
            self.currentlyPlayingName = incomingName
            self.currentlyPlayingArtist = spotifyPlayer.artistName
            self.currentAlbumName = spotifyPlayer.albumName
            self.duration = duration
            if isSameTrack && isIncomingPlaying && wasPlaying && !currentlyPlayingLyrics.isEmpty && showLyrics && userDefaultStorage.hasOnboarded {
                currentlyPlayingLyricsIndex = nil
                startLyricUpdater()
            }
        }
    }
    
    func onAppear(_ openWindow: OpenWindowAction) {
        if playerSelectionMode == .auto {
            activePlayer = detectPreferredAutoPlayer()
            userDefaultStorage.spotifyOrAppleMusic = (activePlayer == .appleMusic)
            isPlaying = currentPlayerInstance.isPlaying
        }
        setCurrentProperties()
    }
    
    func onCurrentlyPlayingIDChange() async {
        currentlyPlayingLyricsIndex = nil
        currentlyPlayingLyrics = []
        translatedLyric = []
        romanizedLyrics = []
        chineseConversionLyrics = []
        
        if userDefaultStorage.hasOnboarded, let currentlyPlaying = currentlyPlaying, let currentlyPlayingName = currentlyPlayingName, let lyrics = await fetch(for: currentlyPlaying, currentlyPlayingName) {
            setNewLyricsColorTranslationRomanizationAndStartUpdater(with: lyrics)
        }
    }
    
    private func setCurrentProperties() {
        switch currentPlayer {
            case .appleMusic:
                guard appleMusicPlayer.isRunning else {
                    return
                }
                if let currentTrackName = appleMusicPlayer.trackName, !currentTrackName.isEmpty {
                    let artist = appleMusicPlayer.artistName
                    let album = appleMusicPlayer.albumName
                    currentlyPlayingName = currentTrackName
                    currentlyPlayingArtist = artist
                    self.currentAlbumName = album
                    self.duration = appleMusicPlayer.duration ?? 0
                    self.currentTime = CurrentTimeWithStoredDate(currentTime: 0)
                    print("ON APPEAR HAS UPDATED APPLE MUSIC SONG ID")
                    let trackKey = appleMusicPlayer.resolvedTrackKey(
                        name: currentTrackName,
                        artist: artist,
                        album: album,
                        notificationPersistentID: nil
                    )
                    if currentlyPlayingAppleMusicPersistentID == trackKey {
                        Task {
                            await self.appleMusicStarter()
                        }
                    } else {
                        currentlyPlayingAppleMusicPersistentID = trackKey
                    }
                } else {
                    currentlyPlayingName = nil
                    currentlyPlayingArtist = nil
                    self.currentAlbumName = nil
                    currentlyPlayingAppleMusicPersistentID = nil
                }
            case .spotify:
                guard spotifyPlayer.isRunning else {
                    return
                }
                if let currentTrack = spotifyPlayer.trackID, let currentTrackName = spotifyPlayer.trackName, let currentArtistName =  spotifyPlayer.artistName, currentTrack != "", currentTrackName != "", let duration = spotifyPlayer.duration, let currentAlbumName = spotifyPlayer.albumName {
                    currentlyPlaying = currentTrack
                    currentlyPlayingName = currentTrackName
                    currentlyPlayingArtist = currentArtistName
                    self.duration = duration
                    self.currentAlbumName = currentAlbumName
                    self.currentTime = CurrentTimeWithStoredDate(currentTime: 0)
                    print(currentTrack)
                }
        }
    }
    
    #else
    func setCurrentProperties() {
        currentlyPlaying = spotifyPlayer.currentTrack?.uri?.spotifyProcessedUrl()
        currentlyPlayingName = spotifyPlayer.trackName
        currentlyPlayingArtist = spotifyPlayer.artistName
    }
    #endif

    func upcomingIndex(_ currentTime: Double) -> Int? {
        if let currentlyPlayingLyricsIndex {
            let newIndex = currentlyPlayingLyricsIndex + 1
            if newIndex >= currentlyPlayingLyrics.count {
                print("REACHED LAST LYRIC!!!!!!!!")
                // if current time is before our current index's start time, the user has scrubbed and rewinded
                // reset into linear search mode
                if currentTime < currentlyPlayingLyrics[currentlyPlayingLyricsIndex].startTimeMS {
                    return currentlyPlayingLyrics.firstIndex(where: {$0.startTimeMS > currentTime})
                }
                // we've reached the end of the song, we're past the last lyric
                //TODO: remove these
                #if os(macOS)
                currentlyPlayingAppleMusicPersistentID = nil
                #endif
                currentlyPlaying = nil
                return nil
            }
            else if  currentTime > currentlyPlayingLyrics[currentlyPlayingLyricsIndex].startTimeMS, currentTime < currentlyPlayingLyrics[newIndex].startTimeMS {
                print("just the next lyric")
                return newIndex
            }
        }
        // linear search through the array to find the first lyric that's right after the current time
        // done on first lyric update for the song, as well as post-scrubbing
        return currentlyPlayingLyrics.firstIndex(where: {$0.startTimeMS > currentTime})
    }
    
    func lyricUpdater() async throws {
        repeat {
            guard let currentTime = currentPlayerInstance.currentTime, let lastIndex: Int = upcomingIndex(currentTime) else {
                stopLyricUpdater()
                return
            }
            // If there is no current index (perhaps lyric updater started late and we're mid-way of the first lyric, or the user scrubbed and our index is expired)
            // Then we set the current index to the one before our anticipated index
            if currentlyPlayingLyricsIndex == nil && lastIndex > 0 {
                currentlyPlayingLyricsIndex = lastIndex-1
            }
            let nextTimestamp = currentlyPlayingLyrics[lastIndex].startTimeMS
            let diff = nextTimestamp - currentTime
            print("current time: \(currentTime)")
            self.currentTime = CurrentTimeWithStoredDate(currentTime: currentTime)
            print("next time: \(nextTimestamp)")
            print("the difference is \(diff)")
            try await Task.sleep(nanoseconds: UInt64(1000000*diff))
            print("lyrics exist: \(!currentlyPlayingLyrics.isEmpty)")
            print("last index: \(lastIndex)")
            print("currently playing lryics index: \(currentlyPlayingLyricsIndex)")
            if currentlyPlayingLyrics.count > lastIndex {
                currentlyPlayingLyricsIndex = lastIndex
            } else {
                currentlyPlayingLyricsIndex = nil
                
            }
            print(currentlyPlayingLyricsIndex ?? "nil")
        } while !Task.isCancelled
    }
    
    func startLyricUpdater() {
        currentLyricsUpdaterTask?.cancel()
        if !isPlaying || currentlyPlayingLyrics.isEmpty || mustUpdateUrgent {
            return
        }
        // If an index exists, we're unpausing: meaning we must instantly find the current lyric
        if currentlyPlayingLyricsIndex != nil {
            guard let currentTime = currentPlayerInstance.currentTime, let lastIndex: Int = upcomingIndex(currentTime) else {
                stopLyricUpdater()
                return
            }
            // If there is no current index (perhaps lyric updater started late and we're mid-way of the first lyric, or the user scrubbed and our index is expired)
            // Then we set the current index to the one before our anticipated index
            if lastIndex > 0 {
                currentlyPlayingLyricsIndex = lastIndex-1
            }
        } else {
            #if os(macOS)
            if currentPlayer == .spotify {
                currentLyricsDriftFix?.cancel()
                currentLyricsDriftFix =             // Only run drift fix for new songs
                Task {
                    try await spotifyPlayer.fixSpotifyLyricDrift()
                }
                Task {
                    try await currentLyricsDriftFix?.value
                }
            }
            #endif
        }
        currentLyricsUpdaterTask = Task {
            do {
                try await lyricUpdater()
            } catch {
                print("lyrics were canceled \(error)")
            }
        }
        Task {
            try await currentLyricsUpdaterTask?.value
        }
        
    }
    
    func stopLyricUpdater() {
        print("stop called")
        currentLyricsUpdaterTask?.cancel()
    }
    
    func saveCoreData() {
        let context = coreDataContainer.viewContext
        if context.hasChanges {
            do {
                try context.save()
                print("Saved CoreData!")
            } catch {
                print("core data error \(error)")
                // Show some error here
            }
        } else {
            print("BAD COREDATA CALL!!")
        }
    }
    
    func fetch(for trackID: String, _ trackName: String, checkCoreDataFirst: Bool = true) async -> [LyricLine]? {
        if isFirstFetch {
            isFirstFetch = false
        }
        print("Fetch Called for trackID \(trackID), trackName \(trackName), checkCoreDataFirst: \(checkCoreDataFirst)")
        currentFetchTask?.cancel()
        // i don't set isFetching to true here to prevent "flashes" for CoreData fetches
        defer {
            isFetching = false
        }
        currentFetchTask = Task { try await self.fetchLyrics(for: trackID, trackName, checkCoreDataFirst: checkCoreDataFirst) }
        do {
            return try await currentFetchTask?.value
        } catch {
            print("error \(error)")
            return nil
        }
    }

    #if os(macOS)
    func intToRGB(_ value: Int32) -> Color {//(red: Int, green: Int, blue: Int) {
        // Convert negative numbers to an unsigned 32-bit representation
        let unsignedValue = UInt32(bitPattern: value)
        
        // Extract RGB components
        let red = Double((unsignedValue >> 16) & 0xFF)
        let green = Double((unsignedValue >> 8) & 0xFF)
        let blue = Double(unsignedValue & 0xFF)
        return Color(red: red/255, green: green/255, blue: blue/255) //(red, green, blue)
    }
    
    func setBackgroundColor() {
        guard let currentlyPlaying else {
            return
        }
        let fetchRequest: NSFetchRequest<IDToColor> = IDToColor.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", currentlyPlaying) // Replace trackID with the desired value

        do {
            let results = try coreDataContainer.viewContext.fetch(fetchRequest)
            if let idToColor = results.first {
                self.currentBackground = intToRGB(idToColor.songColor)
            } else {
                self.currentBackground = nil
            }
        } catch {
            print("Error fetching SongObject:", error)
        }
    }
    
    func handleSpotifyNoLyricsFallback() {
        // We know Spotify won’t give us a color for this track
        guard let currentlyPlaying else { return }
        
        guard let colorInt = artworkImage?.findWhiteTextLegibleMostSaturatedDominantColor() else {
            return
        }
        
        ColorDataService.saveColorToCoreData(trackID: currentlyPlaying, songColor: colorInt)
        currentBackground = intToRGB(colorInt)
    }
    #endif
    
    func fetchLyrics(for trackID: String, _ trackName: String, checkCoreDataFirst: Bool) async throws -> [LyricLine] {
        let initiatingTrackID = trackID
        
        if checkCoreDataFirst, let lyrics = fetchFromCoreData(for: trackID) {
            print("ViewModel FetchLyrics: got lyrics from core data :D \(trackID) \(trackName)")
            try Task.checkCancellation()
            amplitude.track(eventType: "CoreData Fetch")
            // verify non-stale trackID
            if initiatingTrackID != self.currentlyPlaying {
                print("FetchLyrics: CoreData result stale (initiated: \(initiatingTrackID), current: \(self.currentlyPlaying ?? "nil")). Throwing.")
                throw FetchError.staleTrack
            }
            return lyrics
        } else {
            print("ViewModel FetchLyrics: no lyrics from core data, going to download from internet \(trackID) \(trackName)")
            print("ViewModel FetchLyrics: isFetching set to true")
            isFetching = true
            
            var networkLyrics: NetworkFetchReturn = await fetchAllNetworkLyrics()
            
            // verify non-stale trackID
            if initiatingTrackID != self.currentlyPlaying {
                print("FetchLyrics: Network result stale (initiated: \(initiatingTrackID), current: \(self.currentlyPlaying ?? "nil")). Throwing.")
                throw FetchError.staleTrack
            }
            
            let effectiveDuration = currentPlayerInstance.duration ?? self.duration
            networkLyrics = networkLyrics.processed(withSongName: trackName, duration: effectiveDuration)
            
            // verify non-stale trackID
            if initiatingTrackID == self.currentlyPlaying {
                callColorDataServiceOnLyricColorOrArtwork(colorData: networkLyrics.colorData)
            } else {
                print("FetchLyrics: Skipping color save due to stale track (initiated: \(initiatingTrackID), current: \(self.currentlyPlaying ?? "nil")).")
                throw FetchError.staleTrack
            }
            return networkLyrics.lyrics
        }
    }
    
    func deleteSongLocalePairing(trackID: String) {
        do {
            let fetchRequest: NSFetchRequest<SongToLocale> = SongToLocale.fetchRequest()
            fetchRequest.predicate = NSPredicate(format: "id == %@", trackID)
            guard let object = try coreDataContainer.viewContext.fetch(fetchRequest).first else { return print("Translation: No songToLocale object could be deleted, doesn't exist for trackID \(trackID)") }
            coreDataContainer.viewContext.delete(object)
            try coreDataContainer.viewContext.save()
        } catch {
            print("Error deleting data: \(error)")
        }
    }

    func deleteLyric(trackID: String) {
        do {
            let fetchRequest: NSFetchRequest<SongObject> = SongObject.fetchRequest()
            fetchRequest.predicate = NSPredicate(format: "id == %@", trackID)
            let object = try coreDataContainer.viewContext.fetch(fetchRequest).first
            object?.lyricsTimestamps.removeAll()
            object?.lyricsWords.removeAll()
            try coreDataContainer.viewContext.save()
            currentlyPlayingLyricsIndex = nil
            currentlyPlayingLyrics = []
            translatedLyric = []
            romanizedLyrics = []
            chineseConversionLyrics = []
            lyricsIsEmptyPostLoad = true
        } catch {
            print("Error deleting data: \(error)")
        }
    }
    
    func fetchFromCoreData(for trackID: String) -> [LyricLine]? {
        let fetchRequest: NSFetchRequest<SongObject> = SongObject.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", trackID) // Replace trackID with the desired value

        do {
            let results = try coreDataContainer.viewContext.fetch(fetchRequest)
            if let songObject = results.first {
                // Found the SongObject with the matching trackID
                let lyricsArray = zip(songObject.lyricsTimestamps, songObject.lyricsWords).map { LyricLine(startTime: $0, words: $1) }
                print("Found SongObject with ID:", songObject.id)
                return lyricsArray
            } else {
                // No SongObject found with the given trackID
                print("No SongObject found with the provided trackID. \(trackID)")
            }
        } catch {
            print("Error fetching SongObject:", error)
        }
        return nil
    }
    
    #if os(macOS)
    func reloadTranslationConfigIfTranslating() -> Bool {
        if userDefaultStorage.translate {
            if translationSessionConfig == TranslationSession.Configuration(source: translationSourceLanguage, target: userLocaleLanguage) {
                translationSessionConfig?.invalidate()
            } else {
                translationSessionConfig = TranslationSession.Configuration(source: translationSourceLanguage, target: userLocaleLanguage)
            }
            return true
        } else {
            return false
        }
    }
    #endif
    
    func fetchTranslationSourceLanguage() {
        guard let currentlyPlaying else {
            print("Translation: ignoring translationSourceLang fetch due to nil currentlyPlaying")
            return
        }
        let fetchRequest: NSFetchRequest<SongToLocale> = SongToLocale.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", currentlyPlaying) // Replace trackID with the desired value

        do {
            let results = try coreDataContainer.viewContext.fetch(fetchRequest)
            if let songToLocale = results.first?.locale {
                self.translationSourceLanguage = Locale.Language(identifier: songToLocale)
            } else {
                self.translationSourceLanguage = nil
            }
        } catch {
            print("Error fetching translationSourceLanguage:", error)
        }
    }
    
    #if os(macOS)
    func setNewLyricsColorTranslationRomanizationAndStartUpdater(with newLyrics: [LyricLine]) {
        currentlyPlayingLyrics = newLyrics
        setBackgroundColor()
        fetchTranslationSourceLanguage()
        let _ = reloadTranslationConfigIfTranslating()
//        romanizeDidChange()
        chinesePreferenceDidChange()
        // we romanize afterwards, in-case the chinese conversion array was populated
        romanizeDidChange()
        lyricsIsEmptyPostLoad = currentlyPlayingLyrics.isEmpty
        if isPlaying, !currentlyPlayingLyrics.isEmpty, showLyrics, userDefaultStorage.hasOnboarded {
            startLyricUpdater()
        }
    }
    
    @MainActor
    func uploadLocalLRCFile() async throws {
        guard let currentlyPlaying = currentlyPlaying, let currentlyPlayingName = currentlyPlayingName else {
            throw CancellationError()
        }
        let duration = self.duration
        let localLyrics = try await localFileUploadProvider.localFetch(for: currentlyPlaying, currentlyPlayingName)
        let cleanLyrics = NetworkFetchReturn(lyrics: localLyrics, colorData: nil).processed(withSongName: currentlyPlayingName, duration: duration).lyrics
        if self.currentlyPlaying == currentlyPlaying {
            setNewLyricsColorTranslationRomanizationAndStartUpdater(with: cleanLyrics)
        }
        
        // thats how i save to coredata
        let _ = SongObject(from: cleanLyrics, with: coreDataContainer.viewContext, trackID: currentlyPlaying, trackName: currentlyPlayingName)
        saveCoreData()
    }
    #endif
    
    func stepsToTakeAfterSettingsLyrics() async {
        
    }
    
    func didOnboard() {
        #if os(macOS)
        if playerSelectionMode == .auto {
            activePlayer = detectPreferredAutoPlayer()
            userDefaultStorage.spotifyOrAppleMusic = (activePlayer == .appleMusic)
        }
        #endif
        guard isPlayerRunning else {
            isPlaying = false
            currentlyPlaying = nil
            currentlyPlayingName = nil
            currentlyPlayingArtist = nil
            #if os(macOS)
            currentlyPlayingAppleMusicPersistentID = nil
            #endif
            return
        }
        print("Application just started (finished onboarding). lets check whats playing")
        if currentPlayerInstance.isPlaying {
            isPlaying = true
        }
        setCurrentProperties()
        startLyricUpdater()
    }
}

#if os(macOS)
// Apple Music Code
extension ViewModel {
    // Similar structure to my other Async functions. Only 1 appleMusic) can run at any given moment
    func appleMusicStarter() async {
        print("apple music test called again, cancelling previous")
        currentAppleMusicFetchTask?.cancel()
        let newFetchTask = Task {
            try await self.appleMusicFetch()
        }
        currentAppleMusicFetchTask = newFetchTask
        do {
            return try await newFetchTask.value
        } catch {
            if !(error is CancellationError) {
                print("error \(error)")
            }
            return
        }
    }
    
    func appleMusicFetch() async throws {
        guard let initiatingPersistentID = currentlyPlayingAppleMusicPersistentID,
              let initiatingName = currentlyPlayingName, !initiatingName.isEmpty else {
            isFetching = false
            return
        }
        let initiatingArtist = currentlyPlayingArtist
        let initiatingAlbum = currentAlbumName

        // check coredata for apple music persistent id -> spotify id mapping
        if !appleMusicPlayer.isSyntheticTrackKey(initiatingPersistentID),
           let coreDataSpotifyID = fetchSpotifyIDFromPersistentIDCoreData(for: initiatingPersistentID),
           coreDataSpotifyID.count == 22 {
            try Task.checkCancellation()
            guard initiatingPersistentID == self.currentlyPlayingAppleMusicPersistentID else {
                isFetching = false
                return
            }
            print("Apple Music CoreData Fetch: setting currentlyPlaying to \(coreDataSpotifyID)")
            await assignResolvedAppleMusicTrackID(coreDataSpotifyID)
            return
        }
        print("Apple Music Fetch: No CoreData val. Fetching from network")
        try await appleMusicNetworkFetch(
            persistentID: initiatingPersistentID,
            trackName: initiatingName,
            artistName: initiatingArtist,
            albumName: initiatingAlbum
        )
    }

    private func assignResolvedAppleMusicTrackID(_ resolvedID: String) async {
        if self.currentlyPlaying == resolvedID {
            await onCurrentlyPlayingIDChange()
        } else {
            self.currentlyPlaying = resolvedID
        }
    }
    
    func appleMusicNetworkFetch(
        persistentID: String? = nil,
        trackName: String? = nil,
        artistName: String? = nil,
        albumName: String? = nil
    ) async throws {
        let initiatingPersistentID = persistentID ?? currentlyPlayingAppleMusicPersistentID
        let initiatingName = trackName ?? currentlyPlayingName
        let initiatingArtist = artistName ?? currentlyPlayingArtist

        guard let initiatingPersistentID, let initiatingName, !initiatingName.isEmpty else {
            isFetching = false
            lyricsIsEmptyPostLoad = true
            return
        }

        isFetching = true
        print("Apple Music Network Fetch: isFetching set to true")

        var spotifyMatch: AppleMusicHelper?
        if !userDefaultStorage.cookie.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do {
                spotifyMatch = try await musicToSpotifyHelper(artist: initiatingArtist, track: initiatingName)
            } catch is CancellationError {
                isFetching = false
                throw CancellationError()
            } catch {
                print("Apple Music Spotify lookup failed, falling back to alternativeID: \(error)")
            }
        }

        do {
            try Task.checkCancellation()
        } catch {
            isFetching = false
            throw error
        }

        guard initiatingPersistentID == self.currentlyPlayingAppleMusicPersistentID else {
            isFetching = false
            return
        }

        let resolvedID: String
        if let spotifyResult = spotifyMatch, spotifyResult.SpotifyID.count == 22 {
            self.currentlyPlayingName = spotifyResult.SpotifyName
            self.currentlyPlayingArtist = spotifyResult.SpotifyArtist
            self.currentAlbumName = spotifyResult.SpotifyAlbum
            resolvedID = spotifyResult.SpotifyID

            if !appleMusicPlayer.isSyntheticTrackKey(initiatingPersistentID) {
                print("Apple Music Network Fetch: Saving persistent id \(initiatingPersistentID) and spotify ID \(resolvedID)")
                let newPersistentIDToSpotifyIDMapping = PersistentIDToSpotify(context: coreDataContainer.viewContext)
                newPersistentIDToSpotifyIDMapping.persistentID = initiatingPersistentID
                newPersistentIDToSpotifyIDMapping.spotifyID = resolvedID
                saveCoreData()
            }
        } else {
            resolvedID = appleMusicPlayer.makeAlternativeID(artist: initiatingArtist, name: initiatingName)
        }

        await assignResolvedAppleMusicTrackID(resolvedID)
    }
    
    func fetchSpotifyIDFromPersistentIDCoreData(for persistentID: String? = nil) -> String? {
        let fetchRequest: NSFetchRequest<PersistentIDToSpotify> = PersistentIDToSpotify.fetchRequest()
        guard let targetPersistentID = persistentID ?? currentlyPlayingAppleMusicPersistentID else {
            print("No persistent ID available. it's nil! should have never happened")
            return nil
        }
        fetchRequest.predicate = NSPredicate(format: "persistentID == %@", targetPersistentID) // Replace persistentID with the desired value

        do {
            let results = try coreDataContainer.viewContext.fetch(fetchRequest)
            if let persistentIDToSpotify = results.first {
                // Found the persistentIDToSpotify object with the matching persistentID
                print("Apple Music CoreData Fetch: Found SpotifyID \(String(describing: persistentIDToSpotify.spotifyID)) for \(String(describing: persistentIDToSpotify.persistentID))")
                return persistentIDToSpotify.spotifyID
            } else {
                // No SongObject found with the given trackID
                print("No spotifyID found with the provided persistentID. \(targetPersistentID)")
            }
        } catch {
            print("Error fetching persistentIDToSpotify:", error)
        }
        return nil
    }
    
    private func musicToSpotifyHelper(artist: String? = nil, track: String? = nil) async throws -> AppleMusicHelper? {
        // Manually search song name, artist name
        let resolvedArtist = artist ?? currentlyPlayingArtist
        let resolvedTrack = track ?? currentlyPlayingName
        guard let resolvedArtist, let resolvedTrack else {
            print("\(#function) currentlyPlayingName or currentlyPlayingArtist missing")
            return nil
        }
        return try await spotifyLyricProvider.searchForTrackForAppleMusic(artist: resolvedArtist, track: resolvedTrack)
    }
}
#endif

