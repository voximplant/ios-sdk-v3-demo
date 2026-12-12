//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import Combine
import CommonUI
import SwiftUI
import UIKit
import VoximplantCalls

struct ActiveCallView: View {
    @EnvironmentObject private var callViewModel: CallViewModel
    @StateObject private var audioDevicesViewModel = AudioDevicesViewModel()
    @State private var presentedLocalStream: VILocalVideoStream?
    @State private var presentedRemoteStream: VIRemoteVideoStream?
    @State private var localIsFullScreen = true
    @State private var localScale: CGFloat = 0
    @State private var remoteScale: CGFloat = 0
    @State private var localHideGeneration = 0
    @State private var remoteHideGeneration = 0
    @State private var localPreviewFrame: CGRect = .zero
    @State private var fullScreenSize: CGSize = .zero
    @State private var cameraButtonVisible = false
    @State private var cameraButtonPending = false
    @State private var remoteCoversScreen = false
    @State private var remoteExitImage: UIImage?
    @State private var previewAnimationStarted = false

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
        static let videoAnimationDuration: TimeInterval = 0.5
        static let localPreviewHideDuration: TimeInterval = 0.2
    }

    var body: some View {
        ZStack {
            backgroundView
            animatedVideo

            VStack(spacing: Constants.spacing) {
                if showsNoVideoStatus {
                    callStatus
                        .padding(.horizontal, Constants.padding)
                } else {
                    LoadingToastView(text: "Reconnecting...", isPresented: $callViewModel.isReconnecting)
                }
                Spacer()
                if showsCallControls {
                    VStack(spacing: Constants.spacing / 2) {
                        if showsPreviewSlot {
                            localPreviewAnchor
                        }
                        remoteVideoControls
                            .padding(.horizontal, Constants.cardInset)
                    }
                    .background {
                        if showsCameraAnchor {
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: LocalPreviewFrameKey.self,
                                    value: cameraAnchorFrame(for: geo.frame(in: .named("callScreen")))
                                )
                            }
                        }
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

            if cameraButtonVisible, localPreviewFrame.width > 1 {
                cameraSwitchButton
                    .scaleEffect(localIsFullScreen ? Constants.cameraSwitchFullscreenScale : 1)
                    .animation(nil, value: localIsFullScreen)
                    .position(cameraButtonCenter)
            }
        }
        .coordinateSpace(name: "callScreen")
        .onPreferenceChange(LocalPreviewFrameKey.self) { frame in
            guard frame.width > 1 else { return }
            guard abs(frame.minX - localPreviewFrame.minX) > 0.5
                || abs(frame.minY - localPreviewFrame.minY) > 0.5
                || abs(frame.width - localPreviewFrame.width) > 0.5 else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                localPreviewFrame = frame
            }
            revealLocalVideoIfNeeded()
            beginPreviewAnimation()
            showCameraButtonIfReady()
        }
        .onPreferenceChange(FullScreenSizeKey.self) { size in
            guard fullScreenSize == .zero else { return }
            guard size.width >= UIScreen.main.bounds.width - 2,
                  size.height >= UIScreen.main.bounds.height - 2 else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                fullScreenSize = size
            }
            revealLocalVideoIfNeeded()
        }
        .onChange(of: callViewModel.data.state) { _ in
            beginPreviewAnimation()
        }
        .onAppear {
            syncRemoteVideo()
            syncLocalVideo()
        }
        .onChange(of: callViewModel.remoteVideoStream?.id) { _ in
            syncRemoteVideo()
        }
        .onChange(of: callViewModel.localVideoStream?.id) { _ in
            syncLocalVideo()
        }
        .onReceive(Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()) { _ in
            guard callViewModel.remoteVideoStream != nil else { return }
            remoteExitImage = snapshotLargestVideoView()
        }
    }

    private var showsNoVideoStatus: Bool {
        if presentedLocalStream != nil {
            return false
        }
        return !remoteCoversScreen
    }

    private var showsPreviewSlot: Bool {
        presentedLocalStream != nil && callViewModel.remoteVideoStream != nil && showsCallControls
    }

    private var showsCameraAnchor: Bool {
        presentedLocalStream != nil && callViewModel.remoteVideoStream == nil && showsCallControls
    }

    private func cameraAnchorFrame(for controlsFrame: CGRect) -> CGRect {
        let width = Constants.localPreviewWidth
        let height = Constants.localPreviewHeight
        let maxX = controlsFrame.maxX - Constants.padding
        let maxY = controlsFrame.minY - Constants.spacing / 2
        return CGRect(x: maxX - width, y: maxY - height, width: width, height: height)
    }

    private var localPreviewAnchor: some View {
        Color.clear
            .frame(width: Constants.localPreviewWidth, height: Constants.localPreviewHeight)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(
                        key: LocalPreviewFrameKey.self,
                        value: geo.frame(in: .named("callScreen"))
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, Constants.padding)
            .allowsHitTesting(false)
    }

    private var showsCallControls: Bool {
        switch callViewModel.data.state {
        case .callConnecting, .callConnected:
            true
        case .incomingCall, .noCall:
            false
        }
    }

    private var animatedVideo: some View {
        GeometryReader { proxy in
            ZStack {
                if let remoteStream = presentedRemoteStream {
                    let remoteSize = fullScreenSize == .zero ? proxy.size : fullScreenSize
                    ZStack {
                        if callViewModel.remoteVideoStream != nil {
                            VIVideoRendererView(videoStream: remoteStream, resizeMode: .fill)
                        }
                        if callViewModel.remoteVideoStream == nil, let remoteExitImage {
                            Image(uiImage: remoteExitImage)
                                .resizable()
                                .scaledToFill()
                        }
                    }
                    .frame(width: remoteSize.width, height: remoteSize.height)
                    .clipped()
                    .scaleEffect(remoteScale, anchor: .topLeading)
                    .animation(.easeInOut(duration: Constants.videoAnimationDuration), value: remoteScale)
                    .allowsHitTesting(false)
                }
                if let localStream = presentedLocalStream {
                    let size = localVideoSize(in: proxy)
                    let origin = localVideoOrigin(in: proxy, size: size)
                    VIVideoRendererView(videoStream: localStream, resizeMode: .fill)
                        .frame(width: size.width, height: size.height)
                        .clipShape(RoundedRectangle(cornerRadius: localCornerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: localCornerRadius)
                                .stroke(Color.white.opacity(localIsFullScreen ? 0 : 0.9), lineWidth: 2)
                        )
                        .scaleEffect(localScale, anchor: .bottomTrailing)
                        .position(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
                        .allowsHitTesting(false)
                }
            }
            .preference(key: FullScreenSizeKey.self, value: proxy.size)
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

    private var localCornerRadius: CGFloat {
        localIsFullScreen ? 0 : Constants.localPreviewRadius
    }

    private func localVideoSize(in proxy: GeometryProxy) -> CGSize {
        if localIsFullScreen {
            return fullScreenSize == .zero ? proxy.size : fullScreenSize
        }
        if localPreviewFrame.width > 1 {
            return localPreviewFrame.size
        }
        return CGSize(width: Constants.localPreviewWidth, height: Constants.localPreviewHeight)
    }

    private func localVideoOrigin(in proxy: GeometryProxy, size: CGSize) -> CGPoint {
        if localIsFullScreen {
            return .zero
        }
        let readerFrame = proxy.frame(in: .named("callScreen"))
        return CGPoint(
            x: localPreviewFrame.minX - readerFrame.minX,
            y: localPreviewFrame.minY - readerFrame.minY
        )
    }

    private func syncRemoteVideo() {
        if let remoteStream = callViewModel.remoteVideoStream {
            let isAppearing = presentedRemoteStream == nil
            remoteHideGeneration += 1
            presentedRemoteStream = remoteStream
            if isAppearing {
                remoteScale = 0
            }
            let generation = remoteHideGeneration
            DispatchQueue.main.async {
                guard generation == self.remoteHideGeneration else { return }
                self.beginPreviewAnimation()
            }
        } else if presentedRemoteStream != nil {
            remoteHideGeneration += 1
            previewAnimationStarted = false
            let generation = remoteHideGeneration
            let hasLocalVideo = callViewModel.localVideoStream != nil
            DispatchQueue.main.async {
                guard generation == self.remoteHideGeneration else { return }
                self.remoteScale = 0
                if hasLocalVideo {
                    withAnimation(.easeInOut(duration: Constants.videoAnimationDuration)) {
                        self.localIsFullScreen = true
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + Constants.videoAnimationDuration) {
                    guard generation == self.remoteHideGeneration else { return }
                    guard self.callViewModel.remoteVideoStream == nil else { return }
                    self.presentedRemoteStream = nil
                    self.remoteExitImage = nil
                    self.remoteCoversScreen = false
                }
            }
        }
    }

    private func syncLocalVideo() {
        if let localStream = callViewModel.localVideoStream {
            let isAppearing = presentedLocalStream == nil
            localHideGeneration += 1
            presentedLocalStream = localStream
            if isAppearing {
                localIsFullScreen = callViewModel.remoteVideoStream == nil
                localScale = 0
                revealLocalVideoIfNeeded()
            }
        } else if presentedLocalStream != nil {
            localHideGeneration += 1
            let generation = localHideGeneration
            let hidingFullScreen = localIsFullScreen
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                cameraButtonVisible = false
                cameraButtonPending = false
            }
            let hideDuration = hidingFullScreen
                ? Constants.videoAnimationDuration
                : Constants.localPreviewHideDuration
            let hideAnimation: Animation = hidingFullScreen
                ? .easeInOut(duration: hideDuration)
                : .linear(duration: hideDuration)
            withAnimation(hideAnimation) {
                localScale = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + hideDuration) {
                guard generation == self.localHideGeneration else { return }
                guard self.callViewModel.localVideoStream == nil else { return }
                self.presentedLocalStream = nil
            }
        }
    }

    private func beginPreviewAnimation() {
        guard !previewAnimationStarted else { return }
        guard presentedRemoteStream != nil, showsCallControls else { return }
        let hasLocalVideo = callViewModel.localVideoStream != nil
        if hasLocalVideo {
            guard localPreviewFrame.width > 1 else { return }
            guard localIsFullScreen || remoteScale < 1 else { return }
        } else {
            guard remoteScale < 1 else { return }
        }
        previewAnimationStarted = true
        withAnimation(.easeInOut(duration: Constants.videoAnimationDuration)) {
            remoteScale = 1
            if hasLocalVideo {
                localIsFullScreen = false
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Constants.videoAnimationDuration) {
            guard self.presentedRemoteStream != nil, self.callViewModel.remoteVideoStream != nil else { return }
            self.remoteCoversScreen = true
            guard hasLocalVideo, self.callViewModel.localVideoStream != nil, !self.localIsFullScreen else { return }
            self.cameraButtonVisible = true
        }
    }

    private func revealLocalVideoIfNeeded() {
        guard presentedLocalStream != nil, localScale == 0 else { return }
        let appearingAsPreview = !localIsFullScreen
        if appearingAsPreview, localPreviewFrame.width < 1 { return }
        if !appearingAsPreview, fullScreenSize == .zero { return }
        let duration = appearingAsPreview
            ? Constants.localPreviewHideDuration
            : Constants.videoAnimationDuration
        let animation: Animation = appearingAsPreview
            ? .linear(duration: duration)
            : .easeInOut(duration: duration)
        DispatchQueue.main.async {
            guard self.presentedLocalStream != nil, self.localScale == 0 else { return }
            withAnimation(animation) {
                self.localScale = 1
            }
            let generation = self.localHideGeneration
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                guard generation == self.localHideGeneration else { return }
                self.cameraButtonPending = true
                self.showCameraButtonIfReady()
            }
        }
    }

    private func showCameraButtonIfReady() {
        guard cameraButtonPending else { return }
        guard presentedLocalStream != nil,
              callViewModel.localVideoStream != nil,
              localPreviewFrame.width > 1 else { return }
        cameraButtonPending = false
        cameraButtonVisible = true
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

private func snapshotLargestVideoView() -> UIImage? {
    let windows = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows)
    guard let window = windows.first(where: \.isKeyWindow) else { return nil }
    let videoViews = window.recursiveSubviews.compactMap { $0 as? VIVideoRendererUIView }
    guard let videoView = videoViews.max(by: {
        $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height
    }), videoView.bounds.width > 1, videoView.bounds.height > 1 else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = window.screen.scale
    let renderer = UIGraphicsImageRenderer(bounds: videoView.bounds, format: format)
    return renderer.image { _ in
        videoView.drawHierarchy(in: videoView.bounds, afterScreenUpdates: false)
    }
}

private extension UIView {
    var recursiveSubviews: [UIView] {
        subviews + subviews.flatMap(\.recursiveSubviews)
    }
}

private struct FullScreenSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next.height > value.height {
            value = next
        }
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
