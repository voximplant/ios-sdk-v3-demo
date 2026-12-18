//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import UIKit
import VoximplantCalls
import VoximplantVideoEffects

enum VideoEffect: String, CaseIterable, Identifiable {
    case off
    case blur
    case background

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off:
            "Off"
        case .blur:
            "Blur"
        case .background:
            "Background"
        }
    }
}

enum VideoEffectError: Error, CustomStringConvertible {
    case missingBackgroundImage

    var description: String {
        switch self {
        case .missingBackgroundImage:
            "The background image is missing."
        }
    }
}

final class VideoEffectController {
    private var processor: Any?

    func apply(_ effect: VideoEffect, to stream: VILocalVideoStream?) throws {
        guard #available(iOS 18, *) else { return }
        switch effect {
        case .off:
            currentProcessor()?.disableAllEffects()
        case .blur:
            try makeProcessor().enableBlur(.medium)
        case .background:
            guard let image = UIImage(named: "VideoBackground", in: .main, compatibleWith: nil) else {
                throw VideoEffectError.missingBackgroundImage
            }
            try makeProcessor().applyBackgroundImage(image, resizeMode: .fill)
        }
        if let stream, let processor = currentProcessor() {
            try stream.setVideoFrameProcessor(processor)
        }
    }

    func reset() {
        guard #available(iOS 18, *) else { return }
        currentProcessor()?.disableAllEffects()
        processor = nil
    }

    @available(iOS 18, *)
    private func currentProcessor() -> VIVideoFrameProcessor? {
        processor as? VIVideoFrameProcessor
    }

    @available(iOS 18, *)
    private func makeProcessor() throws -> VIVideoFrameProcessor {
        if let processor = currentProcessor() {
            return processor
        }
        let created = try VIVideoFrameProcessor.create()
        processor = created
        return created
    }
}
