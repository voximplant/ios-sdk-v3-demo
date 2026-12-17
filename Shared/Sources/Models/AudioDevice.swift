//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import VoximplantCore

public struct AudioDevice: Identifiable, Hashable {
    public let name: String
    public let id: String
    public let type: VIAudioDevice.VIDeviceType

    public init(name: String, id: String, type: VIAudioDevice.VIDeviceType) {
        self.name = name
        self.id = id
        self.type = type
    }
}
