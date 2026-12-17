//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import VoximplantCalls

public final class CallWrapper {
    public var uuid: UUID {
        call?.callKitUUID ?? uuidOnInit
    }
    public var hasStarted: Bool {
        guard let call else { return false }
        return call.state.isOneOf(.connected, .connecting, .reconnecting)
    }
    public weak var delegate: VICallDelegate? {
        willSet {
            call?.delegate = nil
        }
        didSet {
            call?.delegate = delegate
        }
    }
    public var call: VICall? {
        willSet {
            call?.delegate = nil
        }
        didSet {
            call?.delegate = delegate
        }
    }

    private var uuidOnInit: UUID
    private var pushProcessingCompletion: (() -> Void)?

    public init(uuid: UUID, call: VICall?, withPushCompletion pushProcessingCompletion: (() -> Void)? = nil) {
        self.uuidOnInit = uuid
        self.call = call
        self.pushProcessingCompletion = pushProcessingCompletion
    }

    public func completePushProcessing() {
        self.pushProcessingCompletion?()
        self.pushProcessingCompletion = nil
    }
}
