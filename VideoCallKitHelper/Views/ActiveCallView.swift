//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import CommonUI
import SwiftUI
import VoximplantCalls

struct ActiveCallView: View {
    @EnvironmentObject private var callViewModel: CallViewModel
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var audioDevicesViewModel = AudioDevicesViewModel()
    @State private var localPreviewFrame: CGRect = .zero
    @State private var isAppActive = false
    @State private var keepRenderer = false

    private enum Constants {
        static let padding: CGFloat = 32
        static let topPadding: CGFloat = 64
        static let spacing: CGFloat = 40
        static let secondaryTextColor: Color = .gray100.opacity(0.6)
        static let avatarSize: CGFloat = 100
        static let localPreviewWidth: CGFloat = 108
        static let localPreviewHeight: CGFloat = 144
        static let localPreviewRadius: CGFloat = 12
        static let cardInset: CGFloat = 16
        static let cardRadius: CGFloat = 28
        static let avatarIconSize: CGFloat = 56
        static let cardButtonSize: CGFloat = 48
        static let cameraSwitchButtonSize: CGFloat = 28
        static let cameraSwitchFullscreenScale: CGFloat = 1.3
    }

    private var showsVideo: Bool {
        callViewModel.localVideoStream != nil || callViewModel.remoteVideoStream != nil
    }

    private var shouldShowLocalRenderer: Bool {
        callViewModel.localVideoStream != nil && (isAppActive || keepRenderer)
    }

    private var showsCallControls: Bool {
        switch callViewModel.data.state {
        case .callConnecting, .callConnected:
            true
        case .incomingCall, .noCall:
            false
        }
    }

    private var localIsFullScreen: Bool {
        callViewModel.localVideoStream != nil && callViewModel.remoteVideoStream == nil
    }

    private var showsPreviewSlot: Bool {
        callViewModel.localVideoStream != nil && callViewModel.remoteVideoStream != nil && showsCallControls
    }

    private var showsCameraAnchor: Bool {
        localIsFullScreen && showsCallControls
    }

    private var cameraButtonCenter: CGPoint {
        let inset: CGFloat = 8
        return CGPoint(
            x: localPreviewFrame.maxX - inset - Constants.cameraSwitchButtonSize / 2,
            y: localPreviewFrame.maxY - inset - Constants.cameraSwitchButtonSize / 2
        )
    }

    private var participantName: String {
        switch callViewModel.data.state {
        case .callConnected(let displayName), .incomingCall(let displayName):
            displayName
        case .callConnecting:
            "Connecting..."
        case .noCall:
            ""
        }
    }

    var body: some View {
        ZStack {
            backgroundView
            fullScreenVideo

            VStack(spacing: Constants.spacing) {
                if !showsVideo {
                    callStatus
                        .padding(.horizontal, Constants.padding)
                } else {
                    LoadingToastView(text: "Reconnecting...", isPresented: $callViewModel.isReconnecting)
                }
                Spacer()
                if showsCallControls {
                    VStack(spacing: Constants.spacing / 2) {
                        if showsPreviewSlot {
                            localPreview
                        } else if showsCameraAnchor {
                            Color.clear
                                .frame(width: Constants.localPreviewWidth, height: Constants.localPreviewHeight)
                                .onGeometryChange(for: CGRect.self) { proxy in
                                    proxy.frame(in: .named("callScreen"))
                                } action: { frame in
                                    localPreviewFrame = frame
                                }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .padding(.trailing, Constants.cardInset)
                                .allowsHitTesting(false)
                        }
                        remoteVideoControls
                            .padding(.horizontal, Constants.cardInset)
                    }
                } else if case .incomingCall = callViewModel.data.state {
                    CallAcceptView()
                        .padding(.horizontal, Constants.padding)
                }
            }
            .padding(.top, Constants.topPadding)
            .padding(.bottom, Constants.padding)
            .toast(error: $audioDevicesViewModel.error)

            if localIsFullScreen, localPreviewFrame.width > 1 {
                cameraSwitchButton
                    .scaleEffect(Constants.cameraSwitchFullscreenScale)
                    .position(cameraButtonCenter)
            }
        }
        .coordinateSpace(name: "callScreen")
        .toast(error: $callViewModel.callError)
        .onAppear {
            setAppActive(scenePhase == .active)
        }
        .onChange(of: scenePhase) { phase in
            setAppActive(phase == .active)
        }
        .onChange(of: callViewModel.localVideoStream?.id) { _ in
            keepRenderer = isAppActive && callViewModel.localVideoStream != nil
        }
    }

    @ViewBuilder
    private var localPreview: some View {
        if let localVideoStream = callViewModel.localVideoStream {
            Group {
                if shouldShowLocalRenderer {
                    VIVideoRendererView(videoStream: localVideoStream, resizeMode: .fill)
                } else {
                    Color.black
                }
            }
            .frame(width: Constants.localPreviewWidth, height: Constants.localPreviewHeight)
            .clipShape(RoundedRectangle(cornerRadius: Constants.localPreviewRadius))
            .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
            .overlay(alignment: .bottomTrailing) {
                cameraSwitchButton
                    .padding(8)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, Constants.cardInset)
        }
    }

    @ViewBuilder
    private var fullScreenVideo: some View {
        if let remoteVideoStream = callViewModel.remoteVideoStream {
            VIVideoRendererView(videoStream: remoteVideoStream, resizeMode: .fill)
                .ignoresSafeArea()
        } else if let localVideoStream = callViewModel.localVideoStream, shouldShowLocalRenderer {
            VIVideoRendererView(videoStream: localVideoStream, resizeMode: .fill)
                .ignoresSafeArea()
        }
    }

    private var callStatus: some View {
        VStack {
            AvatarPlaceholder(size: Constants.avatarSize)

            switch callViewModel.data.state {
            case .incomingCall(let displayName):
                VStack {
                    Text(displayName)
                        .font(FontSet.largeTitle)
                        .foregroundStyle(Color.gray100)
                    Text("is calling")
                        .font(FontSet.bodyLarge)
                        .foregroundStyle(Constants.secondaryTextColor)
                }
            case .callConnected(let displayName):
                Text(displayName)
                    .font(FontSet.largeTitle)
                    .foregroundStyle(Color.gray100)
            case .callConnecting:
                Text("Connecting...")
                    .font(FontSet.largeTitle)
                    .foregroundStyle(Color.gray100)
            case .noCall:
                EmptyView()
            }

            LoadingToastView(text: "Reconnecting...", isPresented: $callViewModel.isReconnecting)
        }
    }

    private var remoteVideoControls: some View {
        VStack(spacing: 20) {
            HStack(spacing: 12) {
                AvatarPlaceholder(size: Constants.avatarIconSize)
                VStack(alignment: .leading, spacing: 2) {
                    Text(participantName)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.gray100)
                    if case .callConnected = callViewModel.data.state {
                        Text(formatDuration(callViewModel.data.duration))
                            .font(FontSet.body)
                            .foregroundStyle(Color.gray100.opacity(0.85))
                    }
                }
                Spacer(minLength: 8)
                Button {
                    callViewModel.endCall()
                } label: {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: Constants.cardButtonSize, height: Constants.cardButtonSize)
                        .background(Color.red)
                        .clipShape(Circle())
                }
            }

            HStack(spacing: 28) {
                muteButton
                videoButton
                videoEffectButton
                audioRouteButton
            }
            .frame(maxWidth: .infinity)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: Constants.cardRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: Constants.cardRadius, style: .continuous)
                        .fill(Color.black.opacity(0.45))
                )
        }
    }

    private var muteButton: some View {
        Button {
            callViewModel.toggleMute()
        } label: {
            Image(systemName: callViewModel.data.isMuted ? "mic.slash.fill" : "mic.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(callViewModel.data.isMuted ? .black : .white)
                .frame(width: Constants.cardButtonSize, height: Constants.cardButtonSize)
                .background(callViewModel.data.isMuted ? AnyShapeStyle(Color.white) : AnyShapeStyle(Color.black.opacity(0.35)))
                .clipShape(Circle())
        }
    }

    private var cameraSwitchButton: some View {
        Button {
            callViewModel.switchCamera()
        } label: {
            Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Constants.cameraSwitchButtonSize, height: Constants.cameraSwitchButtonSize)
                .background(Color.black.opacity(0.45))
                .clipShape(Circle())
        }
    }

    private var videoButton: some View {
        let isSendingVideo = callViewModel.localVideoStream != nil
        return Button {
            callViewModel.toggleVideo()
        } label: {
            Image(systemName: isSendingVideo ? "video.fill" : "video.slash.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isSendingVideo ? Color.white : Color.black)
                .frame(width: Constants.cardButtonSize, height: Constants.cardButtonSize)
                .background(isSendingVideo ? AnyShapeStyle(Color.black.opacity(0.35)) : AnyShapeStyle(Color.white))
                .clipShape(Circle())
        }
    }

    @ViewBuilder
    private var videoEffectButton: some View {
        if #available(iOS 18, *), callViewModel.localVideoStream != nil {
            Menu {
                Picker("Video effect", selection: $callViewModel.selectedVideoEffect) {
                    ForEach(VideoEffect.allCases) { effect in
                        Text(effect.title)
                            .tag(effect)
                    }
                }
            } label: {
                Image(systemName: "wand.and.rays")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: Constants.cardButtonSize, height: Constants.cardButtonSize)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Circle())
            }
        }
    }

    private var audioRouteButton: some View {
        Menu {
            Picker("Select device", selection: $audioDevicesViewModel.selectedAudioDevice) {
                ForEach(audioDevicesViewModel.audioDevices) { device in
                    Text(device.name)
                        .tag(device)
                }
            }
        } label: {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Constants.cardButtonSize, height: Constants.cardButtonSize)
                .background(Color.black.opacity(0.35))
                .clipShape(Circle())
        }
    }

    private var backgroundView: some View {
        ZStack {
            Color.black.opacity(0.7)
            Color.clear.background(.ultraThinMaterial)
        }
        .ignoresSafeArea()
    }

    private func setAppActive(_ active: Bool) {
        isAppActive = active
        if active {
            keepRenderer = callViewModel.localVideoStream != nil
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

struct CallAcceptView: View {
    @EnvironmentObject private var callViewModel: CallViewModel

    private enum Constants {
        static let buttonSize: CGFloat = 40
    }

    var body: some View {
        HStack(spacing: .zero) {
            Button {
                callViewModel.endCall()
            } label: {
                Image(systemName: "phone.down.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.buttonSize, height: Constants.buttonSize)
                    .foregroundStyle(Color.gray100)
                    .padding()
                    .background(Color.red)
                    .clipShape(Circle())
            }

            Spacer()

            Button {
                callViewModel.answerCall()
            } label: {
                Image(systemName: "phone.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.buttonSize, height: Constants.buttonSize)
                    .foregroundStyle(Color.gray100)
                    .padding()
                    .background(Color.green)
                    .clipShape(Circle())
            }
        }
        .background(Color.clear)
    }
}

#Preview {
    ZStack {
        StartCallView()
            .environmentObject(CallViewModel())
            .environmentObject(LoginViewModel())
        ActiveCallView()
            .environmentObject(CallViewModel())
    }
}
