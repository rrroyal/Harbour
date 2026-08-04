//
//  ActionQueueView.swift
//  Harbour
//

import SwiftUI

struct ActionQueueView: View {
	@Environment(AppState.self) private var appState
	var includesArchived = false

	private var snapshots: [ActionQueue.Snapshot] {
		includesArchived ? appState.actionQueueSnapshots : appState.visibleActionQueueSnapshots
	}

	var body: some View {
		List {
			let active = snapshots.filter { $0.state.isActive }
			let failed = snapshots.filter { snapshot in
				switch snapshot.state {
				case .failure, .interrupted: true
				case .queued, .running, .success: false
				}
			}
			let successful = snapshots.filter { $0.state == .success }

			if !active.isEmpty {
				Section("ActionQueue.Section.Active") {
					ForEach(active.reversed()) { snapshot in
						NavigationLink(value: snapshot.id) {
							ActionQueueRow(snapshot: snapshot)
						}
					}
				}
			}

			if !failed.isEmpty {
				Section("ActionQueue.Section.Failed") {
					ForEach(failed.reversed()) { snapshot in
						NavigationLink(value: snapshot.id) {
							ActionQueueRow(snapshot: snapshot)
						}
					}
				}
			}

			if !successful.isEmpty {
				Section("ActionQueue.Section.Completed") {
					ForEach(successful.reversed()) { snapshot in
						NavigationLink(value: snapshot.id) {
							ActionQueueRow(snapshot: snapshot)
						}
					}
				}
			}
		}
		.overlay {
			if snapshots.isEmpty {
				ContentUnavailableView("ActionQueue.Empty.Title", systemImage: SFSymbol.checkmark)
			}
		}
		.navigationDestination(for: ActionQueue.Action.ID.self) { actionID in
			ActionQueueDetailView(actionID: actionID)
		}
		.navigationTitle("ActionQueue.Title")
	}
}

private struct ActionQueueRow: View {
	let snapshot: ActionQueue.Snapshot

	var body: some View {
		LabeledContent {
			stateView
		} label: {
			VStack(alignment: .leading) {
				Text(snapshot.descriptor.title)
				if let subtitle = snapshot.descriptor.subtitle {
					Text(subtitle)
						.foregroundStyle(.secondary)
				}
			}
		}
		.accessibilityElement(children: .combine)
	}

	@ViewBuilder
	private var stateView: some View {
		switch snapshot.state {
		case .queued, .running:
			if let fraction = snapshot.progress.fractionCompleted {
				ProgressView(value: fraction)
					.progressViewStyle(.circular)
					.accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
			} else {
				ProgressView()
			}
		case .success:
			Image(systemName: SFSymbol.checkmark)
				.foregroundStyle(.green)
		case .failure, .interrupted:
			Image(systemName: SFSymbol.error)
				.foregroundStyle(.red)
		}
	}
}
