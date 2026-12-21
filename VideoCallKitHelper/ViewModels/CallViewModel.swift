//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import AVFoundation
import CallKit
import CallKitShared
import Combine
import CommonUI
import SwiftUI
import VoximplantCallKitHelper
import VoximplantCalls
import VoximplantCore

final class CallViewModel: NSObject, ObservableObject {
    @AppStorage("destination") var destination = ""
    @Published var isInCall = false
    @Published var isReconnecting = false
    @Published var callError: CallError?
    @Published var selectedVideoEffect = VideoEffect.off {
        didSet { applyVideoEffectChange(from: oldValue) }
    }
    @Published private(set) var data = CallData()
    @Published private(set) var localVideoStream: VILocalVideoStream?
    @Published private(set) var remoteVideoStream: VIRemoteVideoStream?
    var isRestoringVideoEffect = false
    let videoEffectController = VideoEffectController()

    private var currentCall: CallWrapper? {
        willSet {
            currentCall?.delegate = nil
        }
        didSet {
            currentCall?.delegate = self
        }
    }
    private let callManager = VICallManager.shared
    private let callKitHelper = VICallKitHelper.shared
    private let cameraSource = VICameraVideoSource.shared
    private let callSettings = VICallSettings(receiveVideo: true, callKitSupport: true)
    private var durationTimer: Timer?
    private let queue = DispatchQueue(label: "callkitserv")
    private let loginService = LoginService.shared
    private var isChangingVideo = false
    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()
        callManager.delegate = self
        callKitHelper.delegate = self
        VICore.delegateQueue = self.queue
        let providerConfiguration = CXProviderConfiguration()
        providerConfiguration.maximumCallsPerCallGroup = 1
        providerConfiguration.maximumCallGroups = 1
        providerConfiguration.supportedHandleTypes = [.generic]
        providerConfiguration.ringtoneSound = "noisecollector-beam.aiff"
        providerConfiguration.iconTemplateImageData = UIImage.callKitLogo?.pngData()
        callKitHelper.configure(with: providerConfiguration)
        self.observeLoginState()
    }

    func makeCall() {
        queue.async { [weak self] in
            guard let self, self.currentCall == nil else { return }
            self.applyVideoSettings {
                guard let call = self.callManager.createCall(destination: self.destination, settings: self.callSettings) else {
                    self.showError(.startCallFailed())
                    return
                }
                self.currentCall = CallWrapper(uuid: call.callKitUUID ?? UUID(), call: call)
                self.callKitHelper.startCall(call, userDisplayName: self.destination) { [weak self] error in
                    guard let self else { return }
                    if let error {
                        call.hangup()
                        self.showError(.startCallFailed(error.description))
                        self.callClear()
                        return
                    }
                    DispatchQueue.main.async {
                        self.isInCall = true
                        self.data.state = .callConnecting
                    }
                }
            }
        }
    }

    func answerCall() {
        guard let call = currentCall?.call else { return }
        applyVideoSettings {
            self.callKitHelper.answerCall(call, with: self.callSettings) { [weak self] error in
                guard let self, error != nil else { return }
                self.showError(.answerFailed)
                self.callClear()
            }
        }
    }

    func endCall() {
        guard let call = currentCall?.call else { return }
        endCurrentCall(call)
    }

    func toggleMute() {
        guard let call = currentCall?.call else { return }
        callKitHelper.muteAudioForCall(call, muted: !data.isMuted) { _ in }
    }

    func toggleVideo() {
        guard !isChangingVideo, let call = currentCall?.call else { return }
        if localVideoStream != nil {
            isChangingVideo = true
            call.stopSendingVideo { [weak self] error in
                let message = error?.description
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isChangingVideo = false
                    guard self.currentCall != nil else { return }
                    if let message {
                        self.callError = .changeVideoFailed(message)
                        return
                    }
                    self.replaceLocalVideoStream(nil)
                }
            }
        } else {
            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
                showError(.changeVideoFailed())
                return
            }
            guard let stream = VILocalVideoStream(videoSource: cameraSource) else {
                showError(.changeVideoFailed())
                return
            }
            isChangingVideo = true
            call.startSendingVideo(with: stream) { [weak self] error in
                let message = error?.description
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isChangingVideo = false
                    guard self.currentCall != nil else { return }
                    if let message {
                        self.callError = .changeVideoFailed(message)
                        return
                    }
                    self.replaceLocalVideoStream(stream)
                }
            }
        }
    }

    func switchCamera() {
        guard !isChangingVideo else { return }
        let targetType: VICameraDeviceType = cameraSource.currentDevice?.type == .backCamera ? .frontCamera : .backCamera
        guard let device = cameraSource.devices.first(where: { $0.type == targetType }) else {
            showError(.changeVideoFailed())
            return
        }
        isChangingVideo = true
        cameraSource.selectCameraDevice(device) { [weak self] error in
            let message = error?.description
            DispatchQueue.main.async {
                guard let self else { return }
                self.isChangingVideo = false
                if let message {
                    self.callError = .changeVideoFailed(message)
                }
            }
        }
    }

    func assignLocalVideoStream(_ stream: VILocalVideoStream?) {
        localVideoStream = stream
    }

    func showError(_ callError: CallError) {
        DispatchQueue.main.async {
            self.callError = callError
        }
    }
}

// MARK: - VICallManagerDelegate
extension CallViewModel: VICallManagerDelegate {
    func callManager(
        _ callManager: VICallManager,
        didReceiveIncomingCall call: VICall,
        withVideo video: Bool,
        headers: [String: String]?
    ) {
        guard currentCall?.call == nil else {
            call.reject(with: .decline)
            return
        }
        guard let incomingCallUuid = call.callKitUUID, let user = call.user, let displayName = call.userDisplayName else {
            call.reject(with: .decline)
            return
        }

        requestCameraAccess { _ in }
        currentCall = CallWrapper(uuid: incomingCallUuid, call: call)
        callKitHelper.reportNewIncomingCall(call, hasVideo: true) { [weak self] error in
            guard let self else { return }
            if let error {
                if error.type != .callAlreadyEnded {
                    call.reject(with: .decline)
                    self.showError(.reportIncomingCallFailed)
                }
                self.callClear()
                return
            }
            DispatchQueue.main.async {
                self.data.state = .incomingCall(displayName)
                self.isInCall = true
            }
        }
    }

    func callManager(_ callManager: VICallManager, pushDidExpire callKitUUID: UUID, reason: VIPushExpireReason) {
        guard currentCall?.call == nil else { return }
        callClear()
    }
}

// MARK: - VICallDelegate
extension CallViewModel: VICallDelegate {
    func call(_ call: VICall, didConnectWithVideo video: Bool, headers: [String: String]?) {
        guard currentCall?.call == call else {
            call.delegate = nil
            call.hangup()
            callClear()
            return
        }
        DispatchQueue.main.async {
            self.data.state = .callConnected(call.userDisplayName ?? "Unknown user")
            self.startDurationTimer()
        }
    }

    func call(_ call: VICall, didAddRemoteVideoStream videoStream: VIRemoteVideoStream) {
        DispatchQueue.main.async {
            self.remoteVideoStream = videoStream
        }
    }

    func call(_ call: VICall, didRemoveRemoteVideoStream videoStream: VIRemoteVideoStream) {
        DispatchQueue.main.async {
            self.remoteVideoStream = nil
        }
    }

    func call(_ call: VICall, didDisconnectWithReason reason: VICallDisconnectReason, headers: [String: String]?) {
        guard currentCall?.call == call else { return }
        switch reason {
        case .answeredElsewhere:
            showError(.answeredElsewhere)
        case .connectionLost:
            showError(.connectionLost)
        default:
            break
        }
        callClear()
    }

    func call(_ call: VICall, didFailWithError error: VICallConnectionError, headers: [String: String]?) {
        guard currentCall?.call == call else { return }
        showError(.startCallFailed(error.description))
        callClear()
    }

    func callDidStartReconnecting(_ call: VICall) {
        DispatchQueue.main.async {
            guard self.currentCall?.call == call else { return }
            self.isReconnecting = true
        }
    }

    func callDidReconnect(_ call: VICall) {
        DispatchQueue.main.async {
            guard self.currentCall?.call == call else { return }
            self.isReconnecting = false
        }
    }

    func call(_ call: VICall, didStartRingingWithHeaders headers: [String: String]?) {}
    func callDidStopRinging(_ call: VICall) {}
}

// MARK: - PushCallNotifierDelegate
extension CallViewModel: PushCallNotifierDelegate {
    func pushCallNotifier(
        _ notifier: PushCallNotifier,
        didReceiveIncomingPush payload: [AnyHashable: Any],
        with completion: @escaping () -> Void
    ) {
        requestCameraAccess { _ in }
        callKitHelper.reportIncomingPush(payload, pushCompletion: completion) { [weak self] error in
            guard let self, error != nil, self.currentCall == nil else { return }
            self.callClear()
        }
        loginService.login { [weak self] result in
            guard let self, case .failure = result, self.currentCall == nil else { return }
            self.callClear()
        }
    }
}

// MARK: - VICallKitHelperDelegate
extension CallViewModel: VICallKitHelperDelegate {
    func callKitHelper(_ callKitHelper: VICallKitHelper, call: VICall, didChangeMuteStatus muted: Bool) {
        DispatchQueue.main.async {
            guard self.currentCall?.call == call else { return }
            self.data.isMuted = muted
        }
    }

    func callKitHelper(_ callKitHelper: VICallKitHelper, call: VICall, didChangeHoldStatus onHold: Bool) {}

    func callKitHelper(
        _ callKitHelper: VICallKitHelper,
        willAnswerCall call: VICall,
        withSettings settings: VICallSettings
    ) -> VICallSettings {
        prepareCallSettings(cameraGranted: AVCaptureDevice.authorizationStatus(for: .video) == .authorized)
        return callSettings
    }
}

// MARK: - Private helpers
extension CallViewModel {
    private func endCurrentCall(_ call: VICall) {
        if call.direction == .incoming, call.state == .created {
            callKitHelper.rejectCall(call, with: .decline) { _ in }
        } else {
            callKitHelper.hangupCall(call) { _ in }
        }
    }

    private func requestCameraAccess(completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video, completionHandler: completion)
        default:
            completion(false)
        }
    }

    private func applyVideoSettings(_ completion: @escaping () -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                self?.queue.async {
                    guard let self else { return }
                    self.prepareCallSettings(cameraGranted: granted)
                    completion()
                }
            }
            return
        }
        prepareCallSettings(cameraGranted: status == .authorized)
        completion()
    }

    private func prepareCallSettings(cameraGranted: Bool) {
        callSettings.receiveVideo = true
        callSettings.callKitSupport = true
        guard cameraGranted, let localVideoStream = VILocalVideoStream(videoSource: cameraSource) else {
            callSettings.localVideoStream = nil
            publishLocalVideoStream(nil)
            return
        }
        callSettings.localVideoStream = localVideoStream
        publishLocalVideoStream(localVideoStream)
    }

    private func publishLocalVideoStream(_ stream: VILocalVideoStream?) {
        DispatchQueue.main.async {
            self.replaceLocalVideoStream(stream)
        }
    }

    private func observeLoginState() {
        loginService.$isLoggedIn
            .receive(on: self.queue)
            .sink { [weak self] isLoggedIn in
                guard let self, !isLoggedIn, self.currentCall != nil else { return }
                if let call = self.currentCall?.call {
                    self.endCurrentCall(call)
                }
                self.callClear()
            }
            .store(in: &cancellables)
    }

    private func resetCallData() {
        DispatchQueue.main.async {
            self.stopDurationTimer()
            self.data.state = .noCall
            self.data.isMuted = false
        }
    }

    private func startDurationTimer() {
        durationTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.data.duration = self?.currentCall?.call?.duration ?? 0
        }
    }

    private func stopDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = nil
        data.duration = 0
    }

    private func callClear() {
        currentCall = nil
        DispatchQueue.main.async {
            self.isChangingVideo = false
            self.replaceLocalVideoStream(nil)
            self.clearVideoEffect()
            self.remoteVideoStream = nil
            self.isInCall = false
            self.isReconnecting = false
            self.resetCallData()
        }
    }
}
