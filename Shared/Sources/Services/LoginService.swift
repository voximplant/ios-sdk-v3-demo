//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import Combine
import VoximplantCore

public final class LoginService {
    public nonisolated(unsafe) static let shared = LoginService()

    @Published public private(set) var isLoggedIn = false
    public private(set) var displayName = ""
    public let usernameSuffix = ".voximplant.com"

    private var username: String {
        userDefaults.string(forKey: "username") ?? ""
    }
    private var password: String {
        userDefaults.string(forKey: "password") ?? ""
    }
    private var selectedNode: VINode {
        let rawValue = userDefaults.integer(forKey: "selectedNode")
        return VINode(rawValue: rawValue) ?? .node4
    }

    private let client = VIClient.shared
    private let userDefaults = UserDefaults.standard
    private let defaultDisplayName = "Unknown"

    private init() {
        client.delegate = self
    }

    public func login(completion: @escaping (Result<String, LoginError>) -> Void) {
        // The SDK invokes connect and login completions on its delegate queue.
        nonisolated(unsafe) let completion = completion
        guard !username.isEmpty, !password.isEmpty else {
            completion(.failure(.emptyCredentials))
            return
        }
        switch client.state {
        case .disconnected:
            client.connect(to: selectedNode) { [weak self] error in
                guard let self else { return }
                let connected = error == nil
                if connected {
                    self.performLogin(completion: completion)
                    return
                }
                DispatchQueue.main.async {
                    completion(.failure(.connectFailed))
                }
            }
        case .connected:
            performLogin(completion: completion)
        case .loggedIn:
            isLoggedIn = true
            completion(.success(displayName))
        default:
            completion(.failure(.wrongState))
        }
    }

    public func disconnect() {
        client.disconnect()
    }

    private func performLogin(completion: @escaping (Result<String, LoginError>) -> Void) {
        nonisolated(unsafe) let completion = completion
        var preparedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        preparedUsername = preparedUsername.contains(usernameSuffix) ? preparedUsername : preparedUsername + usernameSuffix

        client.login(withPassword: self.password, user: preparedUsername) { [weak self] loginResult, error in
            let displayName = loginResult?.displayName
            let succeeded = error == nil
            nonisolated(unsafe) let service = self
            DispatchQueue.main.async {
                guard let service else { return }
                if succeeded {
                    service.isLoggedIn = true
                    service.displayName = displayName ?? service.defaultDisplayName
                    completion(.success(service.displayName))
                } else {
                    completion(.failure(.loginFailed))
                }
            }
        }
    }
}

extension LoginService: VIClientSessionDelegate {
    public func client(_ client: VIClient, didDisconnectWithReason reason: VIDisconnectReason) {
        nonisolated(unsafe) let service = self
        DispatchQueue.main.async {
            service.isLoggedIn = false
        }
    }
}
