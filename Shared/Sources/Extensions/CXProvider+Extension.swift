//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import CallKit

public extension CXProvider {
    func reportIncomingCall(
        with uuid: UUID,
        from userName: String,
        displayName: String,
        hasVideo: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: .generic, value: userName)
        update.localizedCallerName = displayName
        update.applyVoximplantConfiguration(hasVideo: hasVideo)

        reportNewIncomingCall(with: uuid, update: update) { error in
            // CallKit can reject new incoming call in the following cases
            // https://developer.apple.com/documentation/callkit/cxerrorcodeincomingcallerror-swift.struct/code
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
}
