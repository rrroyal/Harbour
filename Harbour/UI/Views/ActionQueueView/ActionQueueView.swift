//
//  ActionQueueView.swift
//  Harbour
//

import SwiftUI

struct ActionQueueView: View {
	@Environment(AppState.self) private var appState

	private var snapshots: [ActionQueue.Snapshot] {
		appState.actionQueueSnapshots
	}

	var body: some View {
		List {
			let active = snapshots.filter { $0.state.isActive }
			let history = snapshots
				.filter { !$0.state.isActive }
				.sorted { ($0.completedAt ?? $0.submittedAt) > ($1.completedAt ?? $1.submittedAt) }

			if !active.isEmpty {
				Section("ActionQueue.Section.Active") {
					ForEach(active.reversed()) { snapshot in
						NavigationLink {
							ActionQueueDetailView(actionID: snapshot.id)
						} label: {
							ActionQueueRow(snapshot: snapshot)
						}
					}
				}
			}

			if !history.isEmpty {
				Section("ActionQueue.Section.History") {
					ForEach(history) { snapshot in
						NavigationLink {
							ActionQueueDetailView(actionID: snapshot.id)
						} label: {
							ActionQueueRow(snapshot: snapshot)
						}
					}
				}
			}
		}
		.overlay {
			if snapshots.isEmpty {
				ContentUnavailableView("ActionQueue.Empty.Title", systemImage: SFSymbol.checkmark, description: Text("ActionQueue.Empty.Description"))
			}
		}
		.navigationTitle("ActionQueue.Title")
	}
}

private struct ActionQueueRow: View {
	let snapshot: ActionQueue.Snapshot

	var body: some View {
		LabeledContent {
			VStack(alignment: .trailing) {
				StateView(snapshot: snapshot)
				Text(snapshot.state.localizedTitle)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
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

	private struct StateView: View {
		let snapshot: ActionQueue.Snapshot

		var body: some View {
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
					.accessibilityHidden(true)
			case .failure, .interrupted:
				Image(systemName: SFSymbol.error)
					.foregroundStyle(.red)
					.accessibilityHidden(true)
			}
		}
	}
}
