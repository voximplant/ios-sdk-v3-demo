//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import CallKit

public extension CXCallUpdate {
    func applyVoximplantConfiguration(hasVideo: Bool) {
        self.hasVideo = hasVideo
        self.supportsDTMF = true
        self.supportsHolding = false
        self.supportsGrouping = false
        self.supportsUngrouping = false
    }
}
