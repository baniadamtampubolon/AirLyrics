//
//  MainSettingsView.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-07-26.
//

//
//  MainSettingsView.swift
//  Lyric Fever
//
//  Created by Avi Wadhwa on 2025-07-19.
//

import SwiftUI
import SDWebImageSwiftUI

enum MainSettingsError: Error, Identifiable, CaseIterable {
    case openSpotify
    case openAppleMusic
    case missingAuthorization
    case authorized
    
    var id: Self { self }
    
    var description: LocalizedStringKey {
        switch self {
        case .openSpotify:
            return LocalizedStringKey("Please open Spotify!")
        case .openAppleMusic:
            return LocalizedStringKey("Please open Apple Music!")
        case .missingAuthorization:
            return LocalizedStringKey("Please give required permissions!")
        case .authorized:
            return " "
        }
    }
}

private enum PlayerAuthStatus {
    case authorized
    case notRunning
    case permissionDenied

    var label: String {
        switch self {
        case .authorized:
            return "Authorized"
        case .notRunning:
            return "Not Running"
        case .permissionDenied:
            return "Permission Needed"
        }
    }

    var color: Color {
        switch self {
        case .authorized:
            return .green
        case .notRunning:
            return .secondary
        case .permissionDenied:
            return .orange
        }
    }
}

struct MainSettingsView: View {
    @Environment(ViewModel.self) var viewModel
    @State var permissionDenied: Bool = false
    @State var error: MainSettingsError = .authorized
    @State private var spotifyStatus: PlayerAuthStatus = .notRunning
    @State private var appleMusicStatus: PlayerAuthStatus = .notRunning
    
    @ViewBuilder
    var permissionDeniedView: some View {
        AnimatedImage(name: "newPermissionMac.gif")
            .resizable()
            .frame(width: 397, height: 340)
        HStack {
            Button("Open Automation Panel", action: {
                let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!
                NSWorkspace.shared.open(url)
            })
        }
    }
    
    @ViewBuilder
    var onboardView: some View {
        Image("hi")
            .resizable()
            .frame(width: 130, height: 130, alignment: .center)
                    
        Text("Welcome to Air Lyrics! 🎉")
            .font(.largeTitle)
                    
        Text("Use Spotify, Apple Music, or switch automatically")
            .font(.title3)
            .foregroundStyle(.secondary)
    }

    private var canProceed: Bool {
        switch viewModel.playerSelectionMode {
        case .auto:
            return spotifyStatus == .authorized || appleMusicStatus == .authorized
        case .spotify:
            return spotifyStatus == .authorized
        case .appleMusic:
            return appleMusicStatus == .authorized
        }
    }

    @ViewBuilder
    private func permissionRow(
        title: String,
        imageName: String,
        status: PlayerAuthStatus,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(imageName)
                .resizable()
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(status.label)
                    .font(.caption)
                    .foregroundStyle(status.color)
            }
            Spacer()
            Button(status == .authorized ? "Granted" : "Grant Permission") {
                action()
            }
            .buttonStyle(.bordered)
            .disabled(status == .authorized)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func refreshStatuses() {
        if !viewModel.spotifyPlayer.isRunning {
            spotifyStatus = .notRunning
        } else if !viewModel.spotifyPlayer.isAuthorized {
            spotifyStatus = .permissionDenied
        } else {
            spotifyStatus = .authorized
        }

        if !viewModel.appleMusicPlayer.isRunning {
            appleMusicStatus = .notRunning
        } else if !viewModel.appleMusicPlayer.isAuthorized {
            appleMusicStatus = .permissionDenied
        } else {
            appleMusicStatus = .authorized
        }

        if canProceed {
            permissionDenied = false
            error = .authorized
        }
    }

    private func requestSpotifyPermission() {
        if !viewModel.spotifyPlayer.isRunning {
            spotifyStatus = .notRunning
            permissionDenied = false
            error = .openSpotify
        } else if !viewModel.spotifyPlayer.isAuthorized {
            spotifyStatus = .permissionDenied
            permissionDenied = true
            error = .missingAuthorization
        } else {
            spotifyStatus = .authorized
            permissionDenied = false
            error = .authorized
        }
    }

    private func requestAppleMusicPermission() {
        if !viewModel.appleMusicPlayer.isRunning {
            appleMusicStatus = .notRunning
            permissionDenied = false
            error = .openAppleMusic
        } else if !viewModel.appleMusicPlayer.isAuthorized {
            appleMusicStatus = .permissionDenied
            permissionDenied = true
            error = .missingAuthorization
        } else {
            appleMusicStatus = .authorized
            permissionDenied = false
            error = .authorized
        }
    }
    
    var body: some View {
        @Bindable var viewmodel = viewModel
        NavigationStack {
            VStack(alignment: .center, spacing: 14) {
                Group {
                    if permissionDenied {
                        permissionDeniedView
                    } else {
                        onboardView
                    }
                }
                .transition(.fade)

                Picker("Player Mode", selection: $viewmodel.playerSelectionMode) {
                    ForEach(PlayerSelectionMode.allCases) { mode in
                        Text(mode.description).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 500)

                VStack(spacing: 8) {
                    permissionRow(
                        title: "Spotify",
                        imageName: "spotify",
                        status: spotifyStatus,
                        action: requestSpotifyPermission
                    )
                    permissionRow(
                        title: "Apple Music",
                        imageName: "music",
                        status: appleMusicStatus,
                        action: requestAppleMusicPermission
                    )
                }
                .frame(width: 500)
                            
                Text(error.description)
                    .transition(.opacity)

                NavigationLink("Next", destination: ApiView())
                    .font(.headline)
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canProceed)
                    .frame(height: 40)
                
                VStack {
                    Text("Email me at [aviwad@gmail.com](mailto:aviwad@gmail.com) for any support")
                    Text(verbatim: "⚠️ Disclaimer: I do not own the rights to Spotify or the lyric content presented.\nMusixmatch and Spotify own all rights to the lyrics.\nTranslations by InTheManXG and ARui-tw")
                    Text("[Lyric Fever GitHub](https://github.com/aviwad/LyricFever)\nVersion 3.3")
                }
                    .multilineTextAlignment(.center)
                    .font(.callout)
                    .padding(.top, 4)
                    .frame(alignment: .bottom)
            }
            .padding(.vertical, 10)
            .animation(.bouncy, value: permissionDenied)
            .animation(.bouncy, value: error)
            .onAppear {
                refreshStatuses()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                refreshStatuses()
            }
            .onChange(of: viewModel.playerSelectionMode) {
                refreshStatuses()
            }
        }
    }
}

