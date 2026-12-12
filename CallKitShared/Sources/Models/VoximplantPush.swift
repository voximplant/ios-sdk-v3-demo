//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import Foundation

public struct VoximplantPush {
    public var callUuid: UUID
    public let remoteDisplayName: String
    public let remoteNumber: String

    public init?(from pushPayload: [AnyHashable: Any], callUuid: UUID) {
        guard let voximplantContent = pushPayload["voximplant"] as? [String: Any],
              let displayName = voximplantContent["display_name"] as? String,
              let sipUri = voximplantContent["sipuri"] as? String else {
            return nil
        }

        self.remoteDisplayName = displayName
        self.remoteNumber = String(sipUri.dropFirst(4))
        self.callUuid = callUuid
    }
}
