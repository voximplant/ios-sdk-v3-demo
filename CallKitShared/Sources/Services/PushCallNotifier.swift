//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import PushKit

public protocol PushCallNotifierDelegate: AnyObject {
    func pushCallNotifier(
        _ notifier: PushCallNotifier,
        didReceiveIncomingPush push: VoximplantPush,
        with completion: @escaping () -> Void
    )
}

public final class PushCallNotifier: NSObject {
    nonisolated(unsafe) public static let shared = PushCallNotifier()

    public weak var delegate: PushCallNotifierDelegate?
    private var pushToken: Data?
    private let voIPRegistry = PKPushRegistry(queue: .main)
    private let pushService = PushService.shared

    override private init() {
        super.init()
        self.voIPRegistry.delegate = self
        if let pushToken = voIPRegistry.pushToken(for: .voIP) {
            self.pushToken = pushToken
            self.pushService.register(voIPPushToken: pushToken, completion: nil)
        } else {
            self.voIPRegistry.desiredPushTypes = [.voIP]
        }
    }
}

extension PushCallNotifier: PKPushRegistryDelegate {
    public func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingPushWith payload: PKPushPayload,
        for type: PKPushType,
        completion pushCompletion: @escaping () -> Void
    ) {
        handleIncomingPush(payload: payload, pushCompletion: pushCompletion)
    }

    @available(iOS 26.4, *)
    public func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingVoIPPushWith payload: PKPushPayload,
        metadata: PKVoIPPushMetadata,
        withCompletionHandler pushCompletion: @escaping () -> Void
    ) {
        handleIncomingPush(payload: payload, pushCompletion: pushCompletion)
    }

    public func pushRegistry(_ registry: PKPushRegistry, didUpdate pushCredentials: PKPushCredentials, for type: PKPushType) {
        pushToken = pushCredentials.token
        pushService.register(voIPPushToken: pushCredentials.token, completion: nil)
    }

    public func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
        if let pushToken {
            PushService.shared.unregister(voIPPushToken: pushToken, completion: nil)
        }
        pushToken = nil
    }

    private func handleIncomingPush(payload: PKPushPayload, pushCompletion: @escaping () -> Void) {
        guard let callUuid = pushService.handlePushNotification(pushPayload: payload.dictionaryPayload),
              let push = VoximplantPush(from: payload.dictionaryPayload, callUuid: callUuid) else {
            return
        }

        delegate?.pushCallNotifier(self, didReceiveIncomingPush: push, with: pushCompletion)
    }
}
