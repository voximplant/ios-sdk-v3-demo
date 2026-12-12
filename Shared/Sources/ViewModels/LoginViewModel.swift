//
//  Copyright (c) 2011-2026, Voximplant, Inc. All rights reserved.
//

import Combine
import SwiftUI
import VoximplantCore

public final class LoginViewModel: ObservableObject {
    @Published public var isLoggedIn: Bool
    @Published public var loginError: LoginError?
    @Published public var displayName: String

    public var usernameSuffix: String { loginService.usernameSuffix }
    public let availableNodes: [VINode]

    private let loginService: LoginService
    private var cancellables = Set<AnyCancellable>()

    public init() {
        self.availableNodes = VINode.allCases
        self.isLoggedIn = false
        self.displayName = ""
        self.loginService = LoginService.shared
        self.observeLoginState()
    }

    public func login() {
        loginService.login { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let name):
                self.displayName = name
                self.loginError = nil
            case .failure(let error):
                self.loginError = error
            }
        }
    }

    public func logout() {
        loginService.disconnect()
    }

    private func observeLoginState() {
        loginService.$isLoggedIn
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoggedIn in
                guard let self else { return }
                self.isLoggedIn = isLoggedIn
                self.displayName = self.loginService.displayName
            }
            .store(in: &cancellables)
    }
}
