//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import AVFAudio
import SwiftUI
import VoximplantCore

public final class AudioDevicesViewModel: ObservableObject {
    @Published public var error: AudioDeviceError?
    @Published public var selectedAudioDevice: AudioDevice? {
        didSet {
            if oldValue != selectedAudioDevice, let selectedAudioDevice {
                selectAudioDevice(selectedAudioDevice)
            }
        }
    }
    @Published public var audioDevices: [AudioDevice] = []

    private let audioDeviceService: VIAudioManager

    public init() {
        audioDeviceService = VIAudioManager.shared
        audioDeviceService.delegate = self
        updateAudioDevices()
    }

    private func selectAudioDevice(_ audioDevice: AudioDevice) {
        guard let chosenDevice = audioDeviceService.deviceList.first(where: { $0.id == audioDevice.id }) else {
            self.error = .internalError
            return
        }
        nonisolated(unsafe) let viewModel = self
        audioDeviceService.setActiveDevice(chosenDevice) { error in
            guard let error else { return }
            viewModel.showErrorIfNeeded(error)
        }
    }

    private func updateAudioDevices() {
        selectedAudioDevice = getCurrentAudioDevice()
        audioDevices = getOrderedAudioDevicesList()
    }

    private func getOrderedAudioDevicesList() -> [AudioDevice] {
        let unorderedModels = audioDeviceService.deviceList.map {
            AudioDevice(name: $0.name, id: $0.id, type: $0.type)
        }
        let priority: [VIAudioDevice.VIDeviceType] = [.speaker, .receiver, .bluetooth, .wired]
        return priority.compactMap { type in
            unorderedModels.first { $0.type == type }
        }
    }

    private func getCurrentAudioDevice() -> AudioDevice? {
        guard let current = audioDeviceService.currentDevice else { return nil }
        return AudioDevice(name: current.name, id: current.id, type: current.type)
    }

    private func showErrorIfNeeded(_ error: VIAudioDeviceError) {
        let errorType = error.type
        nonisolated(unsafe) let viewModel = self
        DispatchQueue.main.async {
            switch errorType {
            case .deviceAlreadyActive, .noSuchDeviceInDeviceList:
                break
            case .unsupportedDevice:
                viewModel.error = .unsupportedDeviceDetected
            case .internalError:
                viewModel.error = .internalError
            default:
                viewModel.error = .internalError
            }
        }
    }
}

extension AudioDevicesViewModel: VIAudioManagerDelegate {
    public func audioManager(_ audioManager: VIAudioManager, didReceiveError error: VIAudioDeviceError) {
        showErrorIfNeeded(error)
    }

    public func audioManager(_ audioManager: VIAudioManager, didAddDevice device: VIAudioDevice) {
        nonisolated(unsafe) let viewModel = self
        DispatchQueue.main.async {
            viewModel.updateAudioDevices()
        }
    }

    public func audioManager(_ audioManager: VIAudioManager, didRemoveDevice device: VIAudioDevice) {
        nonisolated(unsafe) let viewModel = self
        DispatchQueue.main.async {
            viewModel.updateAudioDevices()
        }
    }
}
