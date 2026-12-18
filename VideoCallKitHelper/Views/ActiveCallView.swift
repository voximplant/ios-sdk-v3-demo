//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import CommonUI
import SwiftUI
import VoximplantCalls

struct ActiveCallView: View {
    @EnvironmentObject private var callViewModel: CallViewModel
    @StateObject private var audioDevicesViewModel = AudioDevicesViewModel()
    @State private var localPreviewFrame: CGRect = .zero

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
    }

    private var showsVideo: Bool {
        callViewModel.localVideoStream != nil || callViewModel.remoteVideoStream != nil
    }

    var body: some View {
        ZStack {
            backgroundView
            fullScreenVideo

            VStack(spacing: Constants.spacing) {
                if showsVideo {
                    LoadingToastView(text: "Reconnecting...", isPresented: $callViewModel.isReconnecting)
                } else {
                    callStatus
                        .padding(.horizontal, Constants.padding)
                }
                Spacer()
                if showsVideo {
                    VStack(spacing: Constants.spacing / 2) {
                        if callViewModel.remoteVideoStream != nil {
                            localPreview
                        }
                        remoteVideoControls
                            .padding(.horizontal, Constants.cardInset)
                    }
                } else {
                    CallSettingsView()
                        .environmentObject(audioDevicesViewModel)
                        .padding(.horizontal, Constants.padding)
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
        .onPreferenceChange(LocalPreviewFrameKey.self) { frame in
            guard frame.width > 1 else { return }
            localPreviewFrame = frame
        }
    }

    private var localIsFullScreen: Bool {
        callViewModel.localVideoStream != nil && callViewModel.remoteVideoStream == nil
    }

    private var showsNoVideoStatus: Bool {
        callViewModel.localVideoStream == nil && callViewModel.remoteVideoStream == nil
    }

    private var showsPreviewSlot: Bool {
        callViewModel.localVideoStream != nil && callViewModel.remoteVideoStream != nil && showsCallControls
    }

    private var showsCameraAnchor: Bool {
        localIsFullScreen && showsCallControls
    }

    private func cameraAnchorFrame(for controlsFrame: CGRect) -> CGRect {
        let width = Constants.localPreviewWidth
        let height = Constants.localPreviewHeight
        let maxX = controlsFrame.maxX - Constants.padding
        let maxY = controlsFrame.minY - Constants.spacing / 2
        return CGRect(x: maxX - width, y: maxY - height, width: width, height: height)
    }

    @ViewBuilder
    private var localPreview: some View {
        if let localVideoStream = callViewModel.localVideoStream {
            VIVideoRendererView(videoStream: localVideoStream, resizeMode: .fill)
                .frame(width: Constants.localPreviewWidth, height: Constants.localPreviewHeight)
                .clipShape(RoundedRectangle(cornerRadius: Constants.localPreviewRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: Constants.localPreviewRadius)
                        .stroke(Color.white.opacity(0.9), lineWidth: 2)
                )
                .overlay(alignment: .bottomTrailing) {
                    cameraSwitchButton
                        .padding(8)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, Constants.padding)
        }
    }

    private var showsCallControls: Bool {
        switch callViewModel.data.state {
        case .callConnecting, .callConnected:
            true
        case .incomingCall, .noCall:
            false
        }
    }

    private var videoLayer: some View {
        GeometryReader { proxy in
            ZStack {
                if let remoteStream = callViewModel.remoteVideoStream {
                    VIVideoRendererView(videoStream: remoteStream, resizeMode: .fill)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .allowsHitTesting(false)
                } else if let localStream = callViewModel.localVideoStream {
                    VIVideoRendererView(videoStream: localStream, resizeMode: .fill)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .allowsHitTesting(false)
                }
            }
        }
        .ignoresSafeArea()
    }

    private var cameraButtonCenter: CGPoint {
        let inset: CGFloat = 8
        return CGPoint(
            x: localPreviewFrame.maxX - inset - Constants.cameraSwitchButtonSize / 2,
            y: localPreviewFrame.maxY - inset - Constants.cameraSwitchButtonSize / 2
        )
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
                participantAvatar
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

    private var participantAvatar: some View {
        Image(uiImage: UIImage(systemName: "person.circle.fill") ?? UIImage())
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color.gray100)
            .frame(width: Constants.avatarIconSize, height: Constants.avatarIconSize)
            .background(Color.white.opacity(0.16))
            .clipShape(Circle())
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
            Image(systemName: isSendingVideo ? "video" : "video.slash")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isSendingVideo ? Color.white : Color.black)
                .frame(width: Constants.cardButtonSize, height: Constants.cardButtonSize)
                .background(isSendingVideo ? AnyShapeStyle(Color.black.opacity(0.35)) : AnyShapeStyle(Color.white))
                .clipShape(Circle())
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

    @ViewBuilder
    private var fullScreenVideo: some View {
        if let remoteVideoStream = callViewModel.remoteVideoStream {
            VIVideoRendererView(videoStream: remoteVideoStream, resizeMode: .fill)
                .ignoresSafeArea()
        } else if let localVideoStream = callViewModel.localVideoStream {
            VIVideoRendererView(videoStream: localVideoStream, resizeMode: .fill)
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var localPreview: some View {
        if let localVideoStream = callViewModel.localVideoStream {
            VIVideoRendererView(videoStream: localVideoStream, resizeMode: .fill)
                .frame(width: Constants.localPreviewWidth, height: Constants.localPreviewHeight)
                .clipShape(RoundedRectangle(cornerRadius: Constants.localPreviewRadius))
                .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, Constants.cardInset)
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
                VStack {
                    Text(displayName)
                        .font(FontSet.largeTitle)
                        .foregroundStyle(Color.gray100)
                    Text(formatDuration(callViewModel.data.duration))
                        .font(FontSet.bodyLarge)
                        .foregroundStyle(Constants.secondaryTextColor)
                }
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

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

private struct LocalPreviewFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero

    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next.width > 1 {
            value = next
        }
    }
}

struct CallAcceptView: View {
    @EnvironmentObject private var callViewModel: CallViewModel

    private enum Constants {
        static let buttonSize: CGFloat = 40
    }

    var body: some View {
        HStack(spacing: .zero) {
            switch callViewModel.data.state {
            case .incomingCall:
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
            default:
                Button {
                    callViewModel.endCall()
                } label: {
                    Image(systemName: "phone.down.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: Constants.buttonSize, height: Constants.buttonSize)
                        .foregroundStyle(.white)
                        .padding()
                        .background(Color.red)
                        .clipShape(Circle())
                }
            }
        }
        .background(Color.clear)
    }
}

struct CallSettingsView: View {
    @EnvironmentObject private var callViewModel: CallViewModel
    @EnvironmentObject private var audioDevicesViewModel: AudioDevicesViewModel

    private enum Constants {
        static let buttonSize: CGFloat = 40
        static let buttonBackroundColor: Color = .black.opacity(0.4)
    }

    var body: some View {
        switch callViewModel.data.state {
        case .incomingCall, .noCall:
            EmptyView()
        case .callConnected, .callConnecting:
            HStack(spacing: .zero) {
                Button {
                    callViewModel.toggleMute()
                } label: {
                    Image(systemName: callViewModel.data.isMuted ? "mic.slash.fill" : "mic.fill")
                        .resizable()
                        .transaction { $0.animation = nil }
                        .scaledToFit()
                        .frame(width: Constants.buttonSize, height: Constants.buttonSize)
                        .foregroundStyle(callViewModel.data.isMuted ? .black : .white)
                        .padding()
                        .background(callViewModel.data.isMuted ? .clear : Constants.buttonBackroundColor)
                        .background(callViewModel.data.isMuted ? AnyShapeStyle(Color.white) : AnyShapeStyle(.ultraThinMaterial))
                        .clipShape(Circle())
                }

                Spacer()

                Menu {
                    Picker("Select device", selection: $audioDevicesViewModel.selectedAudioDevice) {
                        ForEach(audioDevicesViewModel.audioDevices) { device in
                            Text(device.name)
                                .tag(device)
                        }
                    }
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: Constants.buttonSize, height: Constants.buttonSize)
                        .foregroundStyle(.white)
                        .padding()
                        .background(Constants.buttonBackroundColor)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal)
            .background(Color.clear)
        }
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
