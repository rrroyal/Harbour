//
//  SetupView+ViewModel.swift
//  Harbour
//
//  Created by royal on 30/01/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import CommonOSLog
import OSLog
import PortainerKit
import SwiftUI

// MARK: - SetupView+ViewModel

extension SetupView {
	@Observable @MainActor
	final class ViewModel {
		private let logger = Logger(.custom(SetupView.self))
		private let portainerStore: PortainerStore

		@ObservationIgnored
		private var loginTask: Task<Bool, Error>?

		private(set) var viewState: ViewState<Bool, Error>?
		private(set) var errorTimer: Timer?

		var url: String = ""
		var token: String = ""
		var buttonLabel: String?
		var buttonColor: Color?
		/// Certificate of the server that failed the last login, awaiting the user's decision.
		var untrustedCertificate: UntrustedCertificate?

		var isLoading: Bool {
			viewState?.isLoading ?? false
		}

		var canSubmit: Bool {
			!isLoading && !url.isReallyEmpty && !token.isReallyEmpty
		}

		init(portainerStore: PortainerStore) {
			self.portainerStore = portainerStore
		}

		func onURLTextFieldSubmit() {
			if !url.isReallyEmpty && !url.starts(with: "http") {
				Haptics.generateIfEnabled(.selectionChanged)
				url = "https://\(url)"
			}
		}

		func cancelLogin() {
			viewState = nil
			loginTask?.cancel()
			loginTask = nil
		}

		func login() -> Task<Bool, Error> {
			logger.info("Attempting to login with URL: \"\(self.url)\"...")

			cancelLogin()
			let task = Task {
				defer {
					self.loginTask = nil
				}

				viewState = .loading

				do {
					guard let url = URL(string: url) else {
						throw URLError(.badURL)
					}

					let portainer = PortainerClient(serverURL: url, token: self.token, urlSessionConfiguration: .app, serverTrustPolicy: .app)
					let endpoints = try await portainer.fetchEndpoints()
					logger.info("Got \(endpoints.count, privacy: .public) endpoint(s) from the new server, switching...")

					Task { @MainActor [portainerStore] in
						guard !Task.isCancelled else { return }

						portainerStore.reset()
						portainerStore.setup(url: url, token: token, saveToken: true)
						portainerStore.preferences.selectedServer = url

						portainerStore.setEndpoints(endpoints)
						if portainerStore.selectedEndpoint != nil {
							portainerStore.refreshContainers()
						}
					}

					Haptics.generateIfEnabled(.success)

					Task { @MainActor in
						buttonColor = .green
						buttonLabel = String(localized: "SetupView.LoginButton.Success")
						viewState = .success(true)
					}

					try? await Task.sleep(for: .seconds(2))

					return true
				} catch {
					Haptics.generateIfEnabled(.error)

					if let fingerprint = ServerTrustPolicy.untrustedCertificateFingerprint(from: error), let url = URL(string: url) {
						untrustedCertificate = .init(url: url, fingerprint: fingerprint)
					}

					Task { @MainActor in
						buttonColor = .red
						buttonLabel = error.localizedDescription.localizedCapitalized
						viewState = .failure(error)
					}

					errorTimer?.invalidate()

					Task {
						try? await Task.sleep(for: .seconds(Constants.errorDismissTimeout))
						guard !Task.isCancelled else { return }
						await MainActor.run {
							self.buttonLabel = nil
							self.buttonColor = nil
							self.viewState = nil
						}
					}

					throw error
				}
			}
			self.loginTask = task
			return task
		}

		func onViewDisappear() {
			errorTimer?.invalidate()
			loginTask?.cancel()
		}

		func trustCertificate(_ certificate: UntrustedCertificate) {
			logger.notice("Trusting certificate for \"\(certificate.url.absoluteString, privacy: .sensitive(mask: .hash))\": \(certificate.fingerprint, privacy: .public)")
			ServerTrustPolicy.pinCertificate(certificate.fingerprint, for: certificate.url)
		}
	}
}

// MARK: - SetupView.ViewModel+UntrustedCertificate

extension SetupView.ViewModel {
	struct UntrustedCertificate {
		let url: URL
		let fingerprint: String

		/// Fingerprint formatted for display, e.g. "AB:CD:…".
		var formattedFingerprint: String {
			let characters = Array(fingerprint.uppercased())
			return stride(from: 0, to: characters.count, by: 2)
				.map { String(characters[$0..<min($0 + 2, characters.count)]) }
				.joined(separator: ":")
		}
	}
}

// MARK: - SetupView.ViewModel+FocusedField {

extension SetupView.ViewModel {
	enum FocusedField {
		case url, token
	}
}
