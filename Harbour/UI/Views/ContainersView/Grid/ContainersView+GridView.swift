//
//  ContainersView+GridView.swift
//  Harbour
//
//  Created by royal on 23/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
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

			cell.configurationUpdateHandler = { cell, state in
				// System background, so that UIKit draws the highlighted, selected and focused states.
				var background = UIBackgroundConfiguration.listCell().updated(for: state)
				background.cornerRadius = ContainerCell.cornerRadius
				let color = state.isHighlighted || state.isSelected ? background.backgroundColor : .secondarySystemGroupedBackground
				// Resolved, as UIKit draws dynamic colors with the sidebar's translucent fills in a split view's sidebar.
				background.backgroundColor = color?.resolvedColor(with: state.traitCollection)
				cell.backgroundConfiguration = background
			}
		}
		coordinator.dataSource = .init(collectionView: collectionView) { collectionView, indexPath, id in
			collectionView.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: id)
		}

		if let refresh = context.environment.refresh {
			collectionView.refreshControl = UIRefreshControl(frame: .zero, primaryAction: UIAction { [weak collectionView] _ in
				Task {
					await refresh()
					collectionView?.refreshControl?.endRefreshing()
				}
			})
		}

		return collectionView
	}

	func updateUIView(_ collectionView: UICollectionView, context: Context) {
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
				// The collection view presents the context menu, lifting the whole cell.
				cell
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

		private func container(at indexPath: IndexPath?) -> Container? {
			indexPath
				.flatMap { dataSource?.itemIdentifier(for: $0) }
				.flatMap { cells[$0]?.container }
		}

		private func setSelection(_ indexPath: IndexPath?) {
			sceneDelegate.navigationState.containers.selection = container(at: indexPath).map {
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

	func collectionView(
		_ collectionView: UICollectionView,
		contextMenuConfigurationForItemsAt indexPaths: [IndexPath],
		point: CGPoint
	) -> UIContextMenuConfiguration? {
		guard indexPaths.count == 1, let indexPath = indexPaths.first, let container = container(at: indexPath) else { return nil }
		let menu = menu(for: container, sharingFrom: collectionView.cellForItem(at: indexPath))
		return UIContextMenuConfiguration(actionProvider: { _ in menu })
	}

	/// Builds the menu from ``ContainerContextMenu/Item``, as iOS can't present a SwiftUI menu from a collection view.
	private func menu(for container: Container, sharingFrom sourceView: UIView?) -> UIMenu {
		let portainerURL = ContainerContextMenu.Item.portainerURL(for: container, portainerStore: portainerStore)
		let sections = ContainerContextMenu.Item.sections(for: container, portainerURL: portainerURL).map { section in
			UIMenu(options: .displayInline, children: section.map { item in
				UIAction(
					title: item.title,
					image: UIImage(systemName: item.icon),
					attributes: item.isDestructive ? .destructive : []
				) { [weak self, weak sourceView] _ in
					self?.perform(item, on: container, portainerURL: portainerURL, sharingFrom: sourceView)
				}
			})
		}
		return UIMenu(children: sections)
	}

	private func perform(_ item: ContainerContextMenu.Item, on container: Container, portainerURL: URL?, sharingFrom sourceView: UIView?) {
		switch item {
		case .action(let action):
			sceneDelegate.executeContainerAction(action, on: container)
		case .remove:
			confirmRemoving(container, from: sourceView)
		case .sharePortainerURL:
			guard let portainerURL else { return }
			let activityViewController = UIActivityViewController(activityItems: [portainerURL], applicationActivities: nil)
			activityViewController.popoverPresentationController?.sourceItem = sourceView
			presenter(for: sourceView)?.present(activityViewController, animated: true)
		}
	}

	/// Asks to confirm removing `container` in an action sheet anchored to its cell, as SwiftUI can't present from the cells.
	private func confirmRemoving(_ container: Container, from sourceView: UIView?) {
		Haptics.generateIfEnabled(.warning)
		let alert = UIAlertController(
			title: String(localized: "ContainersView.RemoveContainerAlert.Title ContainerName:\(container.displayName ?? container.id)"),
			message: portainerStore.preferences.containerRemoveVolumes
				? String(localized: "ContainersView.RemoveContainerAlert.Message.RemovingVolumes")
				: String(localized: "ContainersView.RemoveContainerAlert.Message"),
			preferredStyle: .actionSheet
		)
		alert.addAction(UIAlertAction(title: String(localized: "ContainersView.RemoveContainerAlert.Remove"), style: .destructive) { [weak self] _ in
			Haptics.generateIfEnabled(.heavy)
			self?.sceneDelegate.removeContainer(container)
		})
		alert.addAction(UIAlertAction(title: String(localized: "Generic.Cancel"), style: .cancel))
		// Popovers need a source - the cell may be gone after reloading
		alert.popoverPresentationController?.sourceItem = sourceView ?? collectionView
		presenter(for: sourceView ?? collectionView)?.present(alert, animated: true)
	}

	/// The closest view controller presenting the collection view.
	private func presenter(for view: UIView?) -> UIViewController? {
		sequence(first: view as UIResponder?, next: { $0?.next }).lazy.compactMap { $0 as? UIViewController }.first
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
	let portainerStore = PortainerStore.preview(preferences: preferences)
	let appState = AppState(portainerStore: portainerStore)
	ContainersView.GridView(containers: [.preview()])
		.background(Color.groupedBackground)
		.environment(SceneDelegate())
		.withEnvironment(appState: appState, preferences: preferences, portainerStore: portainerStore)
}
