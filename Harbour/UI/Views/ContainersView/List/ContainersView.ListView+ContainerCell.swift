//
//  ContainersView.ListView+ContainerCell.swift
//  Harbour
//
//  Created by royal on 29/09/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - ContainersView.ListView+ContainerCell

extension ContainersView.ListView {
	struct ContainerCell: View {
		@Environment(PortainerStore.self) private var portainerStore
		@ScaledMetric(relativeTo: .body) private var circleSize = 12
		private let minimumScaleFactor: Double = 0.8
		private let background = RoundedRectangle(cornerRadius: 18, style: .circular)

		let container: Container

		@MainActor
		private var tintColor: Color {
			isBeingRemoved ? .gray : (container._isStored ? Container.State?.none.color : container.state.color)
		}

		@MainActor
		private var isBeingRemoved: Bool {
			portainerStore.removedContainerIDs.contains(container.id)
		}

		var body: some View {
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					HeadlineLabel(container: container)
					SubheadlineLabel(container: container, isBeingRemoved: isBeingRemoved, tintColor: tintColor)
				}
				.minimumScaleFactor(minimumScaleFactor)

				Spacer(minLength: 20)

				Image(systemName: "circle")
					.symbolVariant(isBeingRemoved ? .none : (container._isStored ? .none : .fill))
					.symbolEffect(.pulse, options: .repeating.speed(1.5), isActive: isBeingRemoved)
					.imageScale(.small)
					.font(.system(size: circleSize))
					.fontWeight(.black)
					.foregroundStyle(tintColor)
					.accessibilityHidden(true)
			}
			.lineLimit(1)
			.tint(isBeingRemoved ? .gray : (container._isStored ? Container.State?.none.color : container.state.color))
			#if os(macOS)
			.padding(4)
			#endif
			.accessibilityElement(children: .combine)
//			#if os(iOS)
//			.background(Color.secondaryGroupedBackground, in: background)
//			#elseif os(macOS)
//			.background(.thickMaterial, in: background)
//			#endif
			.animation(.default, value: container)
			.animation(.default, value: container.state)
			.animation(.default, value: container.status)
			.animation(.default, value: container._isStored)
			.animation(.default, value: isBeingRemoved)
				.id(self.id)
		}

		private struct HeadlineLabel: View {
			let container: Container

			var body: some View {
				Text(container.displayName ?? String(localized: "Generic.Unknown"))
					.font(.headline)
					.fontWeight(.semibold)
					.foregroundStyle(container.displayName != nil ? .primary : .secondary)
					.tint(Color.primary)
			}
		}

		private struct SubheadlineLabel: View {
			let container: Container
			let isBeingRemoved: Bool
			let tintColor: Color

			var body: some View {
				HStack(spacing: 4) {
					ZStack {
						if isBeingRemoved {
							Text("Generic.Removing")
						} else if let containerStatus = container.status {
							Text(container.state.title).foregroundStyle(tintColor) +
							Text(verbatim: " • ") +
							Text(containerStatus)
						} else if container._isStored {
							Text(Container.State?.none.title)
						} else {
							Text(container.state.title)
						}
					}
				}
				.font(.subheadline)
				.fontWeight(.medium)
				.foregroundStyle(isBeingRemoved ? tintColor : .secondary)
			}
		}
	}
}

// MARK: - ContainersView.ListView.ContainerCell+Identifiable

extension ContainersView.ListView.ContainerCell: Identifiable {
	nonisolated var id: String {
		"\(Self.self).\(container.id)"
	}
}

// MARK: - ContainersListView.ContainerCell+Equatable

extension ContainersView.ListView.ContainerCell: @MainActor Equatable {
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.container._isStored == rhs.container._isStored &&
		lhs.container.state == rhs.container.state &&
		lhs.container.status == rhs.container.status &&
		lhs.container.displayName == rhs.container.displayName &&
		lhs.container.id == rhs.container.id
	}
}

// MARK: - Previews

#Preview("Cell") {
	Button(action: {}) {
		ContainersView.ListView.ContainerCell(container: .preview())
	}
	.padding()
	.background(Color.groupedBackground)
}

#Preview("Cell (Removed)") {
	Button(action: {}) {
		ContainersView.ListView.ContainerCell(container: .preview())
	}
	.padding()
	.background(Color.groupedBackground)
}
