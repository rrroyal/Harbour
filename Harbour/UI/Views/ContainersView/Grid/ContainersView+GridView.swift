//
//  ContainersView+GridView.swift
//  Harbour
//
//  Created by royal on 23/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - ContainersView+GridView

extension ContainersView {
	/// Grid of containers, backed by a collection view hosting SwiftUI cells.
	@MainActor
	struct GridView {
		@Environment(SceneDelegate.self) private var sceneDelegate
		@Environment(PortainerStore.self) private var portainerStore

		let containers: [Container]

		func makeCoordinator() -> Coordinator {
			Coordinator(sceneDelegate: sceneDelegate, portainerStore: portainerStore)
		}

		private func update(_ coordinator: Coordinator, animated: Bool) {
			coordinator.update(
				containers: containers,
				removedIDs: portainerStore.removedContainerIDs,
				selectedID: sceneDelegate.navigationState.containers.selection?.id,
				animated: animated
			)
		}

		fileprivate static func makeSection(environment: any NSCollectionLayoutEnvironment) -> NSCollectionLayoutSection {
			let spacing: Double = 8
			#if os(iOS)
			let minimumWidth: Double = environment.traitCollection.horizontalSizeClass == .regular ? 120 : 100
			let insets = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16)
			#elseif os(macOS)
			let minimumWidth: Double = 100
			let insets = NSDirectionalEdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
			#endif

			let width = environment.container.effectiveContentSize.width - insets.leading - insets.trailing
			let columns = max(1, Int((width + spacing) / (minimumWidth + spacing)))
			let itemWidth = max(1, (width - spacing * Double(columns - 1)) / Double(columns))

			let item = NSCollectionLayoutItem(layoutSize: .init(widthDimension: .absolute(itemWidth), heightDimension: .fractionalHeight(1)))
			let group = NSCollectionLayoutGroup.horizontal(
				layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(itemWidth)),
				subitems: Array(repeating: item, count: columns)
			)
			group.interItemSpacing = .fixed(spacing)

			let section = NSCollectionLayoutSection(group: group)
			section.interGroupSpacing = spacing
			section.contentInsets = insets
			return section
		}
	}
}

// MARK: - ContainersView.GridView+UIViewRepresentable

#if os(iOS)
extension ContainersView.GridView: UIViewRepresentable {
	func makeUIView(context: Context) -> UICollectionView {
		let layout = UICollectionViewCompositionalLayout { _, environment in
			Self.makeSection(environment: environment)
		}
		let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
		collectionView.backgroundColor = .clear
		collectionView.allowsFocus = true
		collectionView.delegate = context.coordinator

		let coordinator = context.coordinator
		coordinator.collectionView = collectionView
		let registration = UICollectionView.CellRegistration<UICollectionViewCell, Container.ID> { [weak coordinator] cell, _, id in
			guard let content = coordinator?.content(for: id) else { return }
			cell.contentConfiguration = UIHostingConfiguration { content }
				.margins(.all, 0)

			// System background, so that UIKit draws the highlighted, selected and focused states.
			var background = UIBackgroundConfiguration.listGroupedCell()
			background.cornerRadius = ContainerCell.cornerRadius
			cell.backgroundConfiguration = background
		}
		coordinator.dataSource = .init(collectionView: collectionView) { collectionView, indexPath, id in
			collectionView.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: id)
		}

		if context.environment.refresh != nil {
			collectionView.refreshControl = UIRefreshControl(frame: .zero, primaryAction: UIAction { [weak coordinator] action in
				Task {
					await coordinator?.refresh?()
					(action.sender as? UIRefreshControl)?.endRefreshing()
				}
			})
		}

		return collectionView
	}

	func updateUIView(_ collectionView: UICollectionView, context: Context) {
		context.coordinator.refresh = context.environment.refresh
		// Arrow keys shouldn't push the details when they're not shown side by side.
		collectionView.selectionFollowsFocus = context.environment.horizontalSizeClass == .regular
		update(context.coordinator, animated: collectionView.window != nil)
	}
}
#endif

// MARK: - ContainersView.GridView+NSViewRepresentable

#if os(macOS)
extension ContainersView.GridView: NSViewRepresentable {
	func makeNSView(context: Context) -> NSScrollView {
		let collectionView = NSCollectionView()
		collectionView.collectionViewLayout = NSCollectionViewCompositionalLayout { _, environment in
			Self.makeSection(environment: environment)
		}
		collectionView.isSelectable = true
		collectionView.backgroundColors = [.clear]
		collectionView.delegate = context.coordinator
		collectionView.register(Item.self, forItemWithIdentifier: Item.identifier)

		let coordinator = context.coordinator
		coordinator.collectionView = collectionView
		coordinator.dataSource = .init(collectionView: collectionView) { [weak coordinator] collectionView, indexPath, id in
			let item = collectionView.makeItem(withIdentifier: Item.identifier, for: indexPath)
			(item as? Item)?.content = coordinator?.content(for: id)
			return item
		}

		let scrollView = NSScrollView()
		scrollView.documentView = collectionView
		scrollView.drawsBackground = false
		return scrollView
	}

	func updateNSView(_ scrollView: NSScrollView, context: Context) {
		update(context.coordinator, animated: scrollView.window != nil)
	}
}

// MARK: ContainersView.GridView+Item

extension ContainersView.GridView {
	final class Item: NSCollectionViewItem {
		static let identifier = NSUserInterfaceItemIdentifier(String(describing: Item.self))

		private let hostingView = NSHostingView<ItemContent?>(rootView: nil)

		var content: ItemContent? {
			didSet {
				content?.cell.isSelected = isSelected
				hostingView.rootView = content
			}
		}

		// AppKit doesn't draw the selection, so the cell does.
		override var isSelected: Bool {
			didSet { content?.cell.isSelected = isSelected }
		}

		override func loadView() {
			hostingView.sizingOptions = []
			view = hostingView
		}

		override func prepareForReuse() {
			super.prepareForReuse()
			hostingView.prepareForReuse()
		}
	}
}
#endif

// MARK: - ContainersView.GridView+ItemContent

extension ContainersView.GridView {
	/// Content of a single cell. It's hosted outside of this view's hierarchy, so it doesn't inherit its environment.
	struct ItemContent: View {
		var cell: ContainerCell
		let sceneDelegate: SceneDelegate
		let portainerStore: PortainerStore

		var body: some View {
			Group {
				#if os(iOS)
				PreviewingContextMenuCell(cell: cell)
				#elseif os(macOS)
				ContainersView.ContainerNavigationCell(container: cell.container) {
					cell
				}
				#endif
			}
			.environment(sceneDelegate)
			.environment(portainerStore)
			.environment(\.errorHandler, .init(target: sceneDelegate))
			.environment(\.presentIndicator, .init(target: sceneDelegate))
		}
	}

	#if os(iOS)
	/// Cell whose context menu previews the whole tile.
	///
	/// UIKit draws the cell's background, so the default preview, lifting only the SwiftUI content, would miss it.
	private struct PreviewingContextMenuCell: View {
		@Environment(PortainerStore.self) private var portainerStore
		@State private var size: CGSize = .zero
		let cell: ContainerCell

		var body: some View {
			cell
				.contextMenu {
					ContainerContextMenu(container: cell.container) {
						portainerStore.refreshContainers(ids: [cell.container.id])
					}
				} preview: {
					cell
						.frame(width: size.width, height: size.height)
						.background(Color.secondaryGroupedBackground)
				}
				.onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
				.tint(Color.primary)
		}
	}
	#endif
}

// MARK: - ContainersView.GridView+Coordinator

extension ContainersView.GridView {
	@MainActor
	final class Coordinator: NSObject {
		#if os(iOS)
		typealias CollectionView = UICollectionView
		typealias DataSource = UICollectionViewDiffableDataSource<Int, Container.ID>
		#elseif os(macOS)
		typealias CollectionView = NSCollectionView
		typealias DataSource = NSCollectionViewDiffableDataSource<Int, Container.ID>
		#endif

		let sceneDelegate: SceneDelegate
		let portainerStore: PortainerStore
		weak var collectionView: CollectionView?
		var dataSource: DataSource?
		#if os(iOS)
		var refresh: RefreshAction?
		#endif

		/// Cells currently displayed, by their container's ID.
		private var cells: [Container.ID: ContainerCell] = [:]

		init(sceneDelegate: SceneDelegate, portainerStore: PortainerStore) {
			self.sceneDelegate = sceneDelegate
			self.portainerStore = portainerStore
		}

		func content(for id: Container.ID) -> ItemContent? {
			cells[id].map { ItemContent(cell: $0, sceneDelegate: sceneDelegate, portainerStore: portainerStore) }
		}

		func update(containers: [Container], removedIDs: Set<Container.ID>, selectedID: Container.ID?, animated: Bool) {
			guard let dataSource else { return }

			var newCells: [Container.ID: ContainerCell] = [:]
			var ids: [Container.ID] = []
			// Diffable data sources trap on duplicate identifiers.
			for container in containers where newCells[container.id] == nil {
				newCells[container.id] = ContainerCell(container: container, isBeingRemoved: removedIDs.contains(container.id))
				ids.append(container.id)
			}
			let changedIDs = ids.filter { cells[$0] != nil && cells[$0] != newCells[$0] }
			cells = newCells

			var snapshot = NSDiffableDataSourceSnapshot<Int, Container.ID>()
			snapshot.appendSections([0])
			snapshot.appendItems(ids)
			#if os(iOS)
			snapshot.reconfigureItems(changedIDs)
			#elseif os(macOS)
			snapshot.reloadItems(changedIDs)
			#endif
			dataSource.apply(snapshot, animatingDifferences: animated)

			select(selectedID.flatMap { dataSource.indexPath(for: $0) }, animated: animated)
		}

		private func setSelection(_ indexPath: IndexPath?) {
			let container = indexPath
				.flatMap { dataSource?.itemIdentifier(for: $0) }
				.flatMap { cells[$0]?.container }
			sceneDelegate.navigationState.containers.selection = container.map {
				.init(id: $0.id, displayName: $0.displayName, endpointID: portainerStore.selectedEndpoint?.id)
			}
		}
	}
}

#if os(iOS)
extension ContainersView.GridView.Coordinator: UICollectionViewDelegate {
	func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
		setSelection(indexPath)
	}

	/// Mirrors `selectedID` in the collection view, without calling the delegate.
	private func select(_ indexPath: IndexPath?, animated: Bool) {
		guard let collectionView else { return }
		let selected = collectionView.indexPathsForSelectedItems ?? []
		guard selected != [indexPath].compactMap({ $0 }) else { return }
		selected.forEach { collectionView.deselectItem(at: $0, animated: animated) }
		if let indexPath {
			collectionView.selectItem(at: indexPath, animated: animated, scrollPosition: [])
		}
	}
}
#elseif os(macOS)
extension ContainersView.GridView.Coordinator: NSCollectionViewDelegate {
	func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
		setSelection(collectionView.selectionIndexPaths.first)
	}

	func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
		setSelection(collectionView.selectionIndexPaths.first)
	}

	/// Mirrors `selectedID` in the collection view, without calling the delegate.
	private func select(_ indexPath: IndexPath?, animated: Bool) {
		guard let collectionView else { return }
		let selection = Set([indexPath].compactMap { $0 })
		guard collectionView.selectionIndexPaths != selection else { return }
		collectionView.selectionIndexPaths = selection
	}
}
#endif

// MARK: - Previews

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContainersView.GridView(containers: [.preview()])
		.background(Color.groupedBackground)
		.environment(SceneDelegate())
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
}
