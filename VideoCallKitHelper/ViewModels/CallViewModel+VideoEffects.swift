//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import VoximplantCalls

extension CallViewModel {
    func replaceLocalVideoStream(_ stream: VILocalVideoStream?) {
        if localVideoStream !== stream {
            localVideoStream?.clearVideoFrameProcessor()
        }
        assignLocalVideoStream(stream)
        guard let stream else { return }
        do {
            try videoEffectController.apply(selectedVideoEffect, to: stream)
        } catch {
            showError(.videoEffectFailed((error as? CustomStringConvertible)?.description))
            revertVideoEffect(to: .off)
            videoEffectController.reset()
        }
    }

    func applyVideoEffectChange(from previous: VideoEffect) {
        guard !isRestoringVideoEffect, selectedVideoEffect != previous else { return }
        do {
            try videoEffectController.apply(selectedVideoEffect, to: localVideoStream)
        } catch {
            showError(.videoEffectFailed((error as? CustomStringConvertible)?.description))
            revertVideoEffect(to: previous)
            try? videoEffectController.apply(previous, to: localVideoStream)
        }
    }

    func revertVideoEffect(to effect: VideoEffect) {
        isRestoringVideoEffect = true
        selectedVideoEffect = effect
        isRestoringVideoEffect = false
    }
}
