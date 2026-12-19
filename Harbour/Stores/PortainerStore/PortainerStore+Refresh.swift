//
//  PortainerStore+Refresh.swift
//  Harbour
//
//  Created by royal on 10/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Foundation
import PortainerKit

extension PortainerStore {
	/// Refreshes endpoints, storing the task and handling errors.
	/// Used as user-accessible method of refreshing central data.
	/// - Returns: `Task<[Endpoint], Error>` of refresh
	@discardableResult
	func refreshEndpoints() -> Task<[Endpoint], Error> {
		endpointsTask?.cancel()
		let task = Task { @MainActor in
			defer {
				if !Task.isCancelled { self.endpointsTask = nil }
			}

			do {
				let endpoints = try await fetchEndpoints().sorted()
				try Task.checkCancellation()
				self.setEndpoints(endpoints)
				return endpoints
			} catch {
				guard !error.isCancellationError else { return self.endpoints }
				throw error
			}
		}
		self.endpointsTask = task
		return task
	}

	/// Refreshes containers, storing the task and handling errors.
	/// Used as user-accessible method of refreshing central data.
	/// - Returns: `Task<[Container], Error>` of refresh
	@discardableResult
	func refreshContainers() -> Task<[Container], Error> {
		containersTask?.cancel()
		let task = Task { @MainActor in
			defer {
				if !Task.isCancelled { self.containersTask = nil }
			}

			do {
				let containers = try await self.fetchContainers()
				try Task.checkCancellation()
				self.containerGeneration &+= 1
				self.setContainers(containers)
				self.lastContainerRefresh = .now
				self.containerRefreshFailed = false
				return containers
			} catch {
				guard !Task.isCancelled, !error.isCancellationError else { return self.containers }
				self.containerRefreshFailed = true
				throw error
			}
		}
		self.containersTask = task
		return task
	}

	/// Refreshes containers with specified IDs, handling errors.
	/// Used as user-accessible method of refreshing central data.
	/// - Parameters:
	///   - ids: Container IDs to refresh
	/// - Returns: `Task<[Container], Error>` of refresh.
	@discardableResult
	func refreshContainers(ids: [Container.ID]) -> Task<[Container], Error> {
		let generation = containerGeneration
		return Task { @MainActor in
			try Task.checkCancellation()
			guard generation == self.containerGeneration else { return [] }
			let updates = try await self.fetchContainers(filters: .init(id: ids))
			try Task.checkCancellation()
			guard generation == self.containerGeneration else { return [] }

			let byID = Dictionary(updates.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
			if !byID.isEmpty {
				// Publish one snapshot so the overview is calculated only once per batch.
				self.containers = self.containers.map { byID[$0.id] ?? $0 }
			}
			return updates
		}
	}

	/// Refreshes stacks, storing the task and handling errors.
	/// Used as user-accessible method of refreshing central data.
	/// - Returns: `Task<[Stack], Error>` of refresh
	@discardableResult
	func refreshStacks() -> Task<[Stack], Error> {
		stacksTask?.cancel()
		let task = Task { @MainActor in
			defer { self.stacksTask = nil }

			do {
				let stacks = try await fetchStacks(
					for: Preferences.shared.svFilterByActiveEndpoint ? selectedEndpoint?.id : nil,
					includeOrphaned: true
				)
				self.setStacks(stacks)
				return stacks
			} catch {
				guard !error.isCancellationError else { return self.stacks }
				throw error
			}
		}
		self.stacksTask = task
		return task
	}
}
