//
//  SetupView.swift
//  Harbour
//
//  Created by royal on 28/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonFoundation
import CommonHaptics
import SwiftUI

// MARK: - SetupView

struct SetupView: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(\.errorHandler) private var errorHandler

	@State private var viewModel: ViewModel
	@FocusState private var focusedField: ViewModel.FocusedField?
	let onDismiss: (() -> Void)?

	init(portainerStore: PortainerStore, onDismiss: (() -> Void)? = nil) {
		self.onDismiss = onDismiss
		_viewModel = State(initialValue: ViewModel(portainerStore: portainerStore))
	}

	private let urlPlaceholder: String = "https://172.17.0.2"
	private let tokenPlaceholder: String = "ptr_********************************************"
	// swiftlint:disable:next force_unwrapping
	private let howToLoginURL = URL(string: "https://harbour.shameful.xyz/docs/setup")!

	var body: some View {
		Form {
			NormalizedSection {
				URLTextField(
					placeholder: urlPlaceholder,
					url: $viewModel.url,
					focusedField: $focusedField,
					onChange: viewModel.cancelLogin,
					onSubmit: viewModel.onURLTextFieldSubmit
				)
			} header: {
				Text("SetupView.URL")
			}

			NormalizedSection {
				TokenTextField(
					placeholder: tokenPlaceholder,
					token: $viewModel.token,
					canSubmit: viewModel.canSubmit,
					focusedField: $focusedField,
					onChange: viewModel.cancelLogin,
					onSubmit: { login() }
				)
			} header: {
				Text("SetupView.Token")
			}
		}
		.formStyle(.grouped)
		.scrollDisabled(true)
		#if os(iOS)
		.safeAreaInset(edge: .bottom) {
			VStack {
				LoginButton(viewModel: viewModel) { login() }
					.buttonStyle(.customPrimary(foregroundColor: .white, backgroundColor: viewModel.buttonColor ?? .accentColor))

				HowToLoginButton(url: howToLoginURL)
					.buttonStyle(.customTransparent)
					.font(.callout)
					.fontWeight(.medium)
			}
			.padding()
		}
		#endif
		.toolbar {
			#if os(macOS)
			ToolbarItem(placement: .primaryAction) {
				LoginButton(viewModel: viewModel) { login() }
			}

			ToolbarItem(placement: .destructiveAction) {
				HowToLoginButton(url: howToLoginURL)
					.font(.callout)
					.fontWeight(.medium)
			}
			#endif
		}
		.navigationTitle("SetupView.Title")
		#if os(iOS)
		.navigationBarTitleDisplayMode(.large)
		#endif
		.onDisappear(perform: viewModel.onViewDisappear)
		.alert(
			"SetupView.UntrustedCertificateAlert.Title",
			isPresented: .init(
				get: { viewModel.untrustedCertificate != nil },
				set: { if !$0 { viewModel.untrustedCertificate = nil } }
			),
			presenting: viewModel.untrustedCertificate
		) { certificate in
			Button("SetupView.UntrustedCertificateAlert.Trust") {
				viewModel.trustCertificate(certificate)
				login()
			}
			Button("Generic.Cancel", role: .cancel) { }
		} message: { certificate in
			Text("SetupView.UntrustedCertificateAlert.Message Fingerprint:\(Text(certificate.formattedFingerprint).monospaced())")
		}
	}
}

private extension SetupView {
	struct URLTextField: View {
		let placeholder: String
		@Binding var url: String
		@FocusState.Binding var focusedField: ViewModel.FocusedField?
		let onChange: () -> Void
		let onSubmit: () -> Void

		var body: some View {
			TextField(placeholder, text: $url)
				.fontDesign(.monospaced)
				.submitLabel(.next)
				.autocorrectionDisabled()
				#if os(iOS)
				.keyboardType(.URL)
				.autocapitalization(.none)
				#endif
				.labelsHidden()
				.focused($focusedField, equals: .url)
				.onChange(of: url, onChange)
				.onSubmit {
					onSubmit()
					focusedField = .token
				}
		}
	}

	struct TokenTextField: View {
		let placeholder: String
		@Binding var token: String
		let canSubmit: Bool
		@FocusState.Binding var focusedField: ViewModel.FocusedField?
		let onChange: () -> Void
		let onSubmit: () -> Void

		var body: some View {
			SecureField(placeholder, text: $token)
				.fontDesign(.monospaced)
				.submitLabel(.go)
				.submitScope(token.isReallyEmpty)
				.autocorrectionDisabled()
				#if os(iOS)
				.keyboardType(.default)
				.autocapitalization(.none)
				#endif
				.labelsHidden()
				.focused($focusedField, equals: .token)
				.onChange(of: token, onChange)
				.onSubmit {
					guard canSubmit else { return }
					Haptics.generateIfEnabled(.light)
					onSubmit()
				}
		}
	}

	struct LoginButton: View {
		let viewModel: ViewModel
		let action: () -> Void

		var body: some View {
			Button {
				Haptics.generateIfEnabled(.light)
				action()
			} label: {
				if viewModel.isLoading {
					ProgressView()
						#if os(macOS)
						.controlSize(.small)
						#endif
				} else if let buttonLabel = viewModel.buttonLabel {
					Text(buttonLabel)
						.transition(.opacity)
				} else {
					Text("SetupView.LoginButton.Login")
						.transition(.opacity)
				}
			}
			.keyboardShortcut(.defaultAction)
			.animation(.default, value: viewModel.buttonLabel)
			.animation(.default, value: viewModel.buttonColor)
			.animation(.default, value: viewModel.isLoading)
			.disabled(!viewModel.canSubmit)
		}
	}

	struct HowToLoginButton: View {
		let url: URL

		var body: some View {
			Link(destination: url) {
				Label("SetupView.HowToLogin", systemImage: "person.fill.questionmark")
			}
			.foregroundStyle(.accent)
		}
	}
}

// MARK: - SetupView+Actions

private extension SetupView {
	@discardableResult
	func login() -> Task<Void, Never> {
		Task {
			do {
				let success = try await viewModel.login().value
				if success {
					if let onDismiss {
						onDismiss()
					} else {
						dismiss()
					}
				}
			} catch {
				// Untrusted certificates are handled by the trust alert
				if viewModel.untrustedCertificate == nil {
					errorHandler(error)
				}
			}
		}
	}
}

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	SetupView(portainerStore: portainerStore)
}
