//
//  ContainersView.GridView+ContainerCell.swift
//  Harbour
//
//  Created by royal on 29/09/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - ContainersView.GridView+ContainerCell

extension ContainersView.GridView {
	struct ContainerCell: View {
		@Environment(PortainerStore.self) private var portainerStore
		@ScaledMetric(relativeTo: .body) private var circleSize = 10
		private let minimumScaleFactor: Double = 0.7
		private let paddingSize: Double = 12
		private let background = RoundedRectangle(cornerRadius: 18, style: .circular)

		let container: Container
		/// Whether the container is currently selected in the enclosing view.
		var isSelected = false

		@MainActor
		private var isBeingRemoved: Bool {
			portainerStore.removedContainerIDs.contains(container.id)
		}

		var body: some View {
			VStack(alignment: .leading) {
				StateHeader(container: container, isBeingRemoved: isBeingRemoved, circleSize: circleSize, minimumScaleFactor: minimumScaleFactor)
				Spacer()
				NameAndStatusLabels(container: container, isBeingRemoved: isBeingRemoved, minimumScaleFactor: minimumScaleFactor)
			}
			.padding(paddingSize)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.accessibilityElement(children: .combine)
			.aspectRatio(1, contentMode: .fit)
			.tint(isBeingRemoved ? .gray : (container._isStored ? Container.State?.none.color : container.state.color))
			#if os(iOS)
			.background(Color.secondaryGroupedBackground, in: background)
			#elseif os(macOS)
			.background(.regularMaterial, in: background)
			.background(Color(nsColor: .windowBackgroundColor).opacity(0.1), in: background)
			#endif
			.contentShape(background)
			#if os(iOS)
			.contentShape(.contextMenuPreview, background)
			#endif
			.overlay {
				if isSelected {
					background.strokeBorder(Color.accentColor, lineWidth: 3)
				}
			}
			.animation(.default, value: container)
			.animation(.default, value: container.state)
			.animation(.default, value: container.status)
			.animation(.default, value: container._isStored)
			.animation(.default, value: isBeingRemoved)
			.animation(.default, value: isSelected)
				.id(self.id)
		}

		private struct StateHeader: View {
			let container: Container
			let isBeingRemoved: Bool
			let circleSize: Double
			let minimumScaleFactor: Double

			var body: some View {
				HStack {
					ZStack {
						if isBeingRemoved {
							Text("Generic.Removing")
						} else if container._isStored {
							Text(Container.State?.none.title)
						} else {
							Text(container.state.title)
						}
					}
					.font(.footnote)
					.fontWeight(.medium)
					.foregroundStyle(.tint)
					.lineLimit(1)

					Spacer()

					Image(systemName: "circle")
						.symbolVariant(isBeingRemoved ? .none : (container._isStored ? .none : .fill))
						.symbolEffect(.pulse, options: .repeating.speed(1.5), isActive: isBeingRemoved)
						.imageScale(.small)
						.font(.system(size: circleSize))
						.fontWeight(.black)
						.foregroundStyle(.tint)
						.accessibilityHidden(true)
				}
				.minimumScaleFactor(minimumScaleFactor)
			}
		}

		private struct NameAndStatusLabels: View {
			let container: Container
			let isBeingRemoved: Bool
			let minimumScaleFactor: Double

			var body: some View {
				VStack(alignment: .leading, spacing: 2) {
					Text(container.displayName ?? String(localized: "Generic.Unknown"))
						.font(.callout)
						.fontWeight(.semibold)
						.foregroundStyle(container.displayName != nil ? .primary : .secondary)
						.lineLimit(2)

					if !isBeingRemoved {
						Text(container.status ?? String(localized: "Generic.Unknown"))
							.font(.footnote)
							.fontWeight(.medium)
							.foregroundStyle(container.status != nil ? .secondary : .tertiary)
							.lineLimit(2)
					}
				}
				.foregroundStyle(Color.primary)
				.multilineTextAlignment(.leading)
				.minimumScaleFactor(minimumScaleFactor)
			}
		}
	}
}

// MARK: - ContainersView.GridView.ContainerCell+Identifiable

extension ContainersView.GridView.ContainerCell: Identifiable {
	nonisolated var id: String {
		"\(Self.self).\(container.id)"
	}
}

// MARK: - ContainersView.GridView.ContainerCell+Equatable

extension ContainersView.GridView.ContainerCell: @MainActor Equatable {
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.container._isStored == rhs.container._isStored &&
		lhs.container.state == rhs.container.state &&
		lhs.container.status == rhs.container.status &&
		lhs.container.displayName == rhs.container.displayName &&
		lhs.container.id == rhs.container.id &&
		lhs.isSelected == rhs.isSelected
	}
}

// MARK: - Previews

#Preview("Cell") {
	Button(action: {}) {
		ContainersView.GridView.ContainerCell(container: .preview())
	}
	.padding()
	.frame(width: 168, height: 168)
	.background(Color.groupedBackground)
}

#Preview("Cell (Removed)") {
	Button(action: {}) {
		ContainersView.GridView.ContainerCell(container: .preview())
	}
	.padding()
	.frame(width: 168, height: 168)
	.background(Color.groupedBackground)
}
