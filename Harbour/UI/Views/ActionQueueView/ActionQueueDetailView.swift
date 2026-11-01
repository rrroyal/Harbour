//
//  ActionQueueDetailView.swift
//  Harbour
//

import SwiftUI

struct ActionQueueDetailView: View {
	@Environment(AppState.self) private var appState
	@Environment(SceneDelegate.self) private var sceneDelegate
	let actionID: ActionQueue.Action.ID

	var body: some View {
		if let snapshot = appState.actionSnapshot(id: actionID) {
			Form {
				Section("ActionQueue.Detail.Progress") {
					LabeledContent("ActionQueue.Detail.State", value: snapshot.state.localizedTitle)
					LabeledContent("ActionQueue.Detail.Phase", value: snapshot.progress.phase.localizedTitle)
					if snapshot.state.isActive {
						Group {
							if let fraction = snapshot.progress.fractionCompleted {
								ProgressView(value: fraction)
									.accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
							} else {
								ProgressView()
							}
						}
						.accessibilityLabel(snapshot.progress.phase.localizedTitle)
					}

					if let transfer = snapshot.progress.request {
						TransferRowView(transfer: transfer, title: "ActionQueue.Detail.Request")
					}

					if let transfer = snapshot.progress.response {
						TransferRowView(transfer: transfer, title: "ActionQueue.Detail.Response")
					}
				}

				Section("ActionQueue.Detail.Metadata") {
					LabeledContent("ActionQueue.Detail.Action", value: snapshot.descriptor.title)
					if let subtitle = snapshot.descriptor.subtitle {
						LabeledContent("ActionQueue.Detail.Target", value: subtitle)
					}
					if let serverURL = snapshot.descriptor.targetServerURL {
						LabeledContent("ActionQueue.Detail.Server", value: serverURL.absoluteString)
					}
					LabeledContent("ActionQueue.Detail.Attempt", value: snapshot.attempt.formatted())
					LabeledContent("ActionQueue.Detail.Submitted", value: snapshot.submittedAt.formatted(.dateTime))
				}

				if let failure = snapshot.failure {
					ActionErrorSection(failure: failure)
				}

				Section {
					switch snapshot.state {
					case .failure, .interrupted:
						FailureRouteView(snapshot: snapshot)
					case .success:
						SuccessRouteView(snapshot: snapshot)
					case .queued, .running:
						Button("ActionQueue.Action.Cancel", role: .destructive) {
							Task { await appState.actionQueue.cancel(actionID: snapshot.id) }
						}
					}
				}
			}
			.formStyle(.grouped)
			.navigationTitle(snapshot.descriptor.subtitle ?? snapshot.descriptor.title)
		} else {
			ContentUnavailableView("ActionQueue.Detail.Missing", systemImage: SFSymbol.error, description: Text("ActionQueue.Detail.Missing.Description"))
		}
	}
}

private extension ActionQueueDetailView {
	struct SuccessRouteView: View {
		@Environment(AppState.self) private var appState
		@Environment(SceneDelegate.self) private var sceneDelegate
		let snapshot: ActionQueue.Snapshot

		var body: some View {
			switch snapshot.descriptor.successRoute {
			case .stackDetails:
				Button("ActionQueue.Action.OpenStack") {
					sceneDelegate.presentCompletedAction(for: snapshot)
				}
				.buttonStyle(.borderedProminent)
			case .none, .editor:
				EmptyView()
			}
		}
	}

	struct FailureRouteView: View {
		@Environment(AppState.self) private var appState
		@Environment(SceneDelegate.self) private var sceneDelegate
		let snapshot: ActionQueue.Snapshot

		var body: some View {
			switch snapshot.descriptor.failureRoute {
			case .editor where snapshot.descriptor.kind == ActionQueue.debugRequestKind:
				Button("ActionQueue.Action.Retry") {
					Task {
						await appState.actionQueue.retryDebugRequest(actionID: snapshot.id)
					}
				}
				.buttonStyle(.borderedProminent)
			case .editor:
				Button("ActionQueue.Action.Retry") {
					sceneDelegate.presentActionEditor(for: snapshot)
				}
				.buttonStyle(.borderedProminent)
			case .none, .stackDetails:
				EmptyView()
			}
		}
	}
}

private extension ActionQueueDetailView {
	struct TransferRowView: View {
		let transfer: ActionQueue.Transfer
		let title: LocalizedStringKey

		var body: some View {
			LabeledContent(title) {
				if let fraction = transfer.fractionCompleted {
					Text(fraction, format: .percent.precision(.fractionLength(0)))
				} else {
					Text(transfer.completedByteCount, format: .byteCount(style: .file))
				}
			}
		}
	}
}

private extension ActionQueue.Snapshot {
	var failure: ActionQueue.Failure? {
		switch state {
		case .failure(let failure), .interrupted(let failure): failure
		case .queued, .running, .success: nil
		}
	}
}
