//
//  ActionQueueDetailView.swift
//  Harbour
//

import SwiftUI

struct ActionQueueDetailView: View {
	@Environment(AppState.self) private var appState
	@Environment(PortainerStore.self) private var portainerStore
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Environment(\.errorHandler) private var errorHandler
	let actionID: ActionQueue.Action.ID

	var body: some View {
		if let snapshot = appState.actionSnapshot(id: actionID) {
			Form {
				Section("ActionQueue.Detail.Progress") {
					LabeledContent("ActionQueue.Detail.State", value: snapshot.state.localizedTitle)
					LabeledContent("ActionQueue.Detail.Phase", value: snapshot.progress.phase.localizedTitle)
					if let fraction = snapshot.progress.fractionCompleted {
						ProgressView(value: fraction)
							.accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
					} else if snapshot.state.isActive {
						ProgressView()
					}
					transferRow("ActionQueue.Detail.Request", transfer: snapshot.progress.request)
					transferRow("ActionQueue.Detail.Response", transfer: snapshot.progress.response)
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
						failureAction(for: snapshot)
					case .success:
						successAction(for: snapshot)
					case .queued, .running:
						Button("ActionQueue.Action.Cancel", role: .destructive) {
							Task { await portainerStore.actionQueue.cancel(actionID: snapshot.id) }
						}
					}
				}
			}
			.formStyle(.grouped)
			.navigationTitle(snapshot.descriptor.subtitle ?? snapshot.descriptor.title)
		} else {
			ContentUnavailableView("ActionQueue.Detail.Missing", systemImage: SFSymbol.error)
		}
	}

	@ViewBuilder
	private func failureAction(for snapshot: ActionQueue.Snapshot) -> some View {
		switch snapshot.descriptor.failureAction {
		case .retryOperation where snapshot.descriptor.kind == ActionQueue.debugRequestKind:
			Button("ActionQueue.Action.Retry") {
				Task {
					do {
						try await portainerStore.actionQueue.retryDebugRequest(actionID: snapshot.id)
					} catch {
						errorHandler(error)
					}
				}
			}
			.buttonStyle(.borderedProminent)
		case .retryOperation:
			Button("ActionQueue.Action.Retry") {
				sceneDelegate.openActionEditor(snapshot)
			}
			.buttonStyle(.borderedProminent)
		case .none, .openStack:
			EmptyView()
		}
	}

	@ViewBuilder
	private func successAction(for snapshot: ActionQueue.Snapshot) -> some View {
		switch snapshot.descriptor.successAction {
		case .openStack:
			Button("ActionQueue.Action.OpenStack") {
				sceneDelegate.openCompletedAction(snapshot)
			}
			.buttonStyle(.borderedProminent)
		case .none, .retryOperation:
			EmptyView()
		}
	}

	@ViewBuilder
	private func transferRow(_ title: LocalizedStringKey, transfer: ActionQueue.Transfer?) -> some View {
		if let transfer {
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
