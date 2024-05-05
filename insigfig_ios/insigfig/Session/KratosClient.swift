//
//  KratosHelper.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/19/22.
//

import Foundation

enum WorkflowType: String {
    case register = "Register"
    case login = "Login"
}

/**
 * When an error is returned from kratos, it will be parsed into this enum where the calling view can use to display error messages
 */
enum FieldValidationErrorType: String {
    case email = "traits.email"
    case username = "traits.username"
    case password
    case root // Used for "general" errors that are generic to the view, and not to a specific field
}

struct FieldValidationErrors {
    let type: FieldValidationErrorType
    let errorMsg: String
}

enum KratosUrl: String {
    case whoami = "/sessions/whoami"
    case loginFlowInit = "/self-service/login/api"
    case loginSubmit = "/self-service/login"
    case registrationFlowInit = "/self-service/registration/api"
    case registrationSubmit = "/self-service/registration"
}

class KratosClient: ObservableObject {
    // Variables that will be defined once we have a session
    @Published var session_token: String?
    @Published var identity: KratosIdentity?
    @Published var isServerOffline: Bool = false // set to true when we can't communicate to kratos for some reason
    @Published var errorMessages: [FieldValidationErrors] = []

    // Helper fields that outside consumers don't need to worry about
    var activeFlow: FlowResponse?
    var activeFlowType: WorkflowType?

    // Dependencies
    let envManager: EnvironmentManager
    let logger: LoggingManager

    init(envManager: EnvironmentManager, logger: LoggingManager) {
        self.envManager = envManager
        self.logger = logger
    }

    /**
     * Configures a JSONDecoder so that all dates are parsed using ISO 8601
     */
    private func createDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    func signOut() {
        self.session_token = nil // TODO: see if there's another function that sets this to null during a signOut
    }

    func signIn(_ username: String, _ password: String) async {
        guard await self.refreshFlow(.login) else { return }

        // TODO: use this. I create my own URL here for local testing URL(string: self.activeFlow?.ui.action ?? "") else { return }
        guard let flowID = self.activeFlow?.id else { return }
        guard var url = URL(string: self.getAddress(.loginSubmit)) else { return }
        url.append(queryItems: [URLQueryItem(name: "flow", value: flowID)])

        let body = KratosLoginRequestBody(csrf_token: "", method: .password, password: password, identifier: username)

        do {
            var request = URLRequest(url: url)
            request.httpMethod = self.activeFlow?.ui.method ?? "POST"
            request.addValue("application/json", forHTTPHeaderField: "Content-Type")
            request.addValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = try JSONEncoder().encode(body)

            var packetLog = LoggedNetworkPacket(
                sentFrom: .kratosClient,
                headers: request.allHTTPHeaderFields ?? [:],
                packetType: .POST,
                route: KratosUrl.loginSubmit.rawValue,
                body: request.httpBody,
                isBodyJson: true,
                response: nil)
            defer {
                self.logger.logNetworkPacket(packetLog)
            }

            let (data, response) = try await URLSession.shared.data(for: request)
            let responseHeaders = (response as? HTTPURLResponse)?.allHeaderFields
            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String

            if let flowResponse = try? createDecoder().decode(FlowResponse.self, from: data) {
                NSLog("Flow response")
                packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
                await self.extractFlowErrors(response: flowResponse)
            } else if let session = try? createDecoder().decode(FlowSuccessComplete.self, from: data) {
                NSLog("Session received")

                packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
                await MainActor.run {
                    self.session_token = session.session_token
                    self.identity = session.session.identity
                    self.invalidateKratosErrors()
                }

            } else if let sessionErr = try? createDecoder().decode(KratosSessionError.self, from: data) {
                NSLog("Kratos Error received")
                packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
                await self.extractKratosSessionError(response: sessionErr)
            } else {
                NSLog("Invalid Response")
                packetLog.response = .init(didFail: true, responseData: Data(), headers: responseHeaders)
            }
        } catch {
            print("HTTP Request Failed \(error)")
            _ = InSigError.create(title: "HTTP Request Failed", msg: "Is the Kratos server running?", inner_err: String(describing: error))
            await self.notifyOfflineServer()
        }
    }

    func register(_ email: String, _ username: String, _ password: String) async {
        guard await self.refreshFlow(.register) else { return }

        // TODO: use this. I create my own URL here for local testing: guard let url = URL(string: self.activeFlow?.ui.action ?? "") else { return }
        guard let flowID = self.activeFlow?.id else { return }
        guard var url = URL(string: self.getAddress(.registrationSubmit)) else { return }
        url.append(queryItems: [URLQueryItem(name: "flow", value: flowID)])

        print("Requesting again: \(url.absoluteString)")

        let body = KratosRegistrationRequestBody(csrf_token: "adas", method: .password, password: password, traits: .init(username: username, email: email))

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.addValue("application/json", forHTTPHeaderField: "Content-Type")
            request.addValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = try? JSONEncoder().encode(body)

            var packetLog = LoggedNetworkPacket(
                sentFrom: .kratosClient,
                headers: request.allHTTPHeaderFields ?? [:],
                packetType: .POST,
                route: KratosUrl.registrationSubmit.rawValue,
                body: request.httpBody,
                isBodyJson: true,
                response: nil)
            defer {
                self.logger.logNetworkPacket(packetLog)
            }

            let (data, response) = try await URLSession.shared.data(for: request)
            let responseHeaders = (response as? HTTPURLResponse)?.allHeaderFields
            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String

            if let flowResponse = try? createDecoder().decode(FlowResponse.self, from: data) {
                NSLog("Flow response")
                packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
                await self.extractFlowErrors(response: flowResponse)
            } else if let session = try? createDecoder().decode(FlowSuccessComplete.self, from: data) {
                NSLog("Session received")
                packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
                await MainActor.run {
                    self.session_token = session.session_token
                    self.identity = session.session.identity
                    self.invalidateKratosErrors()
                }
            } else if let sessionErr = try? createDecoder().decode(KratosSessionError.self, from: data) {
                NSLog("Kratos Error received")
                packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
                await self.extractKratosSessionError(response: sessionErr)
            } else {
                packetLog.response = .init(didFail: true, responseData: Data(), headers: responseHeaders)
                NSLog("Invalid Response")
            }
        } catch {
            print("HTTP Request Failed \(error)")
            _ = InSigError.create(
                title: "HTTP Request Failed",
                msg: "Is the Kratos server running?",
                inner_err: String(describing: error))
            await self.notifyOfflineServer()
        }
    }

    /** Given an Http request objects, adds the necessary headers to authenticate with the server */
    func addAuthHeaders(_ request: inout URLRequest) {
        NSLog("Session: " + (self.session_token ?? ""))
        request.addValue(self.session_token ?? "", forHTTPHeaderField: "X-Session-Token")
    }

    /**
     * Checks to refresh the flow if needed
     * @return boolean: true if succeeded. False if flow could not be initialized for some reason
     */
    private func refreshFlow(_ flowType: WorkflowType) async -> Bool {
        if !self.shouldGetNewFlow(), let acft = self.activeFlowType, acft == flowType {
            return true
        }

        NSLog("refreshing flow")

        let url: String
        if flowType == .login {
            url = self.getAddress(.loginFlowInit)
        } else {
            url = self.getAddress(.registrationFlowInit)
        }

        guard let url = URL(string: url) else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        var packetLog = LoggedNetworkPacket(
            sentFrom: .kratosClient,
            headers: request.allHTTPHeaderFields ?? [:],
            packetType: .GET,
            route: flowType == .login ? KratosUrl.loginFlowInit.rawValue : KratosUrl.registrationFlowInit.rawValue,
            body: nil,
            isBodyJson: nil,
            response: nil)
        defer {
            self.logger.logNetworkPacket(packetLog)
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let responseHeaders = (response as? HTTPURLResponse)?.allHeaderFields

            if let flowResponse = try? createDecoder().decode(FlowResponse.self, from: data) {
                NSLog("Flow Response received")
                packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
                self.activeFlow = flowResponse
                self.activeFlowType = flowType
                return true
            } else if let sessionErr = try? createDecoder().decode(KratosSessionError.self, from: data) {
                NSLog("Kratos Error received")
                packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
                await self.extractKratosSessionError(response: sessionErr)
            } else {
                NSLog("Invalid Response")
                let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "could not parse body") as String
                packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
            }
        } catch {
            packetLog.response = .init(didFail: true, responseData: Data(), headers: nil)
            NSLog("HTTP Request Failed \(error)")
            _ = InSigError.create(
                title: "HTTP Request Failed",
                msg: "Is the Kratos server running?",
                inner_err: String(describing: error))
            await self.notifyOfflineServer()
        }
        return false
    }

    private func extractFlowErrors(response: FlowResponse) async {
        // Get all errors for the UI elements we're interested in
        var errorMessages: [FieldValidationErrors] = response.ui.nodes.flatMap { node in
            // Get the field that this node is referencing
            if let type = FieldValidationErrorType(rawValue: node.attributes.name) {
                // Extract all the messages attached
                if let messages = node.messages {
                    let temp: [FieldValidationErrors] = messages.compactMap { msg in
                        FieldValidationErrors(type: type, errorMsg: msg.text)
                    }
                    return temp
                }
            }

            return []
        }

        // Add the error message related to the overall UI
        if let rootErrorMsgs = response.ui.messages?.compactMap({ msg in
            msg.text
        }) {
            rootErrorMsgs.forEach { errorMessages.append(FieldValidationErrors(type: .root, errorMsg: $0)) }
        }

        // Must update on the main thread
        await MainActor.run { [errorMessages] in
            self.errorMessages = errorMessages
        }
    }

    /** Parses a KratosSessionError and returns the validation struct */
    private func extractKratosSessionError(response: KratosSessionError) async {
        let parsedRootError = FieldValidationErrors(type: .root, errorMsg: response.error.message)
        await MainActor.run { [parsedRootError] in
            self.errorMessages = [parsedRootError]
        }
    }

    /** If a flow was completed successfully, call this function to remove warnings from the UI */
    private func invalidateKratosErrors() {
        self.errorMessages = []
    }

    /** Updates the published variable on the main thread to inform consumers that the server is offline */
    private func notifyOfflineServer() async {
        await MainActor.run {
            self.isServerOffline = true
        }
    }

    private func shouldGetNewFlow() -> Bool {
        guard let flow = activeFlow else { return true }
        guard flow.id != "" else { return true }

        // Parse the date. Refresh if we couldn't parse it for some reason (maybe there's no flow yet)
        let flowDate = DateUtils.strToDate(flow.expires_at)
        if flowDate == nil {
            return true
        }

        // If the expiration date is in the past, refresh
        if Date.now.timeIntervalSinceReferenceDate > flowDate!.timeIntervalSinceReferenceDate {
            return true
        }

        return false
    }

    private func getAddress(_ type: KratosUrl) -> String {
        return self.envManager.activeEnvironment.kratosUrl + type.rawValue
    }
}
