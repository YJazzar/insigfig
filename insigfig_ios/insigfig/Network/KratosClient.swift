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

class KratosClient: ObservableObject {
    static let kratosUrl = "http://127.0.0.1:4433"

    static var session_token: String?
    static var identity: KratosIdentity?

    var activeFlow: FlowResponse?
    var activeFlowType: WorkflowType?
    var errorString: String?

    var errorMessages: [String]?

    func signIn(_ username: String, _ password: String) async {
        guard let url = URL(string: KratosClient.kratosUrl + "/sessions/whoami") else { return }

        NSLog("Refreshing flow if needed")
        guard await self.refreshFlow(.login) else { return }
        NSLog("Getting session")

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let session = try? JSONDecoder().decode(KratosSession.self, from: data) {
                NSLog("Session received: ")
                print(session)
            } else if let sessionErr = try? JSONDecoder().decode(KratosSessionError.self, from: data) {
                NSLog("Kratos Error received: ")
                print(sessionErr)
                self.errorString = sessionErr.error.message

            } else {
                NSLog("Invalid Response")
                let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
                print(outputStr)
            }
        } catch {
            print("HTTP Request Failed \(error)")
            self.errorString = "could not fetch"
        }
    }

    func register(_ email: String, _ username: String, _ password: String) async {
        guard await self.refreshFlow(.register) else { return }
        guard let url = URL(string: KratosClient.kratosUrl + "/self-service/registration?flow=\(self.activeFlow?.id ?? "")") else { return }

        let body = KratosRegistrationRequestBody(csrf_token: "adas", method: .password, password: password, traits: .init(username: username, email: email))

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.addValue("application/json", forHTTPHeaderField: "Content-Type")
            request.addValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = try? JSONEncoder().encode(body)

            let (data, _) = try await URLSession.shared.data(for: request)
            if let flowResponse = try? JSONDecoder().decode(FlowResponse.self, from: data) {
                NSLog("Flow response: ")
//                print(flowResponse)
                self.errorMessages = self.extractFlowErrors(response: flowResponse)
            } else if let session = try? JSONDecoder().decode(FlowSuccessComplete.self, from: data) {
                NSLog("Session received: ")
//                print(session)
                KratosClient.session_token = session.session_token
                KratosClient.identity = session.session.identity
            } else if let sessionErr = try? JSONDecoder().decode(KratosSessionError.self, from: data) {
                NSLog("Kratos Error received: ")
                print(sessionErr)
                self.errorString = sessionErr.error.message
            } else {
                NSLog("Invalid Response")
                let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
//                print(outputStr)
            }
        } catch {
            print("HTTP Request Failed \(error)")
            self.errorString = "could not fetch"
        }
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

        var url = KratosClient.kratosUrl
        if flowType == .login {
            url += "/self-service/login/api"
        }
        if flowType == .register {
            url += "/self-service/registration/api"
        }

        guard let url = URL(string: url) else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        do {
            let (data, response) = try await URLSession.shared.data(from: url)

            NSLog("response object: ")
            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "could not parse body") as String
//            print(outputStr)
//            print(response)

            if let flowResponse = try? JSONDecoder().decode(FlowResponse.self, from: data) {
                NSLog("Flow Response received: ")
//                print(flowResponse)
                self.activeFlow = flowResponse
                self.activeFlowType = flowType
                return true
            } else if let sessionErr = try? JSONDecoder().decode(KratosSessionError.self, from: data) {
                NSLog("Kratos Error received: ")
                print(sessionErr)

            } else {
                NSLog("Invalid Response")
                let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "could not parse body") as String
                print(outputStr)
            }
        } catch {
            NSLog("HTTP Request Failed \(error)")
        }
        return false
    }

    private func extractFlowErrors(response: FlowResponse) -> [String] {
        var errorMessages: [String] = response.ui.nodes.flatMap { node in
            if let messages = node.messages {
                return messages.compactMap { msg in
                    msg.text
                }
            }
            return []
        }
//        response.ui.messages TODO: Get the ui.messages object, and format this as a popup. Format the node messages to be errors displayed under the entry fields
        return errorMessages
    }

    private func shouldGetNewFlow() -> Bool {
        guard let flow = activeFlow else { return true }
        guard flow.id != "" else { return true }

        let flowDate = KratosClient.getDate(flow.expires_at)
        let now = Date()
        let n2 = now.timeIntervalSinceReferenceDate
        let fd2 = flowDate.timeIntervalSinceReferenceDate
        if now.timeIntervalSinceReferenceDate > flowDate.timeIntervalSinceReferenceDate { return true }

        return false
    }

    private static func getDate(_ dateStr: String) -> Date {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ"
        let date = dateFormatter.date(from: dateStr)!
        return date
    }
}
