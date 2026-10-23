//
//  ContainerLogsView+ViewModel.swift
//  Harbour
//
//  Created by royal on 30/01/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import Foundation
import PortainerKit
#if canImport(UIKit)
import UIKit.UIPasteboard
#elseif canImport(AppKit)
import AppKit.NSPasteboard
#endif

// MARK: - ContainerLogsView+ViewModel

extension ContainerLogsView {
	@Observable @MainActor
	final class ViewModel {
		typealias _ViewState = ViewState<String, Error>

		private let portainerStore: PortainerStore
		private let preferences: Preferences

		private var fetchTask: Task<Void, Error>?
		private(set) var viewState: _ViewState = .loading

		var containerID: Container.ID

		var scrollViewIsRefreshing = false

		var lineCount = 100

		var searchText: String = "" {
			didSet { updateFilteredLogs() }
		}
		var isSearchVisible = false {
			didSet { updateFilteredLogs() }
		}
		var isSearchFilteringLines = false {
			didSet { updateFilteredLogs() }
		}

		/// All log entries of the last fetch, parsed once per fetch.
		private var entries: [LogEntry]?

		/// Log entries filtered by the current search.
		private(set) var logs: [LogEntry]?

		private(set) var searchOccurences: Int?

		var isLoading: Bool {
			viewState.isLoading
		}

		var isStatusProgressViewVisible: Bool {
			!scrollViewIsRefreshing &&
			(
				(viewState.isLoading && viewState.showAdditionalLoadingView) ||
				(isLoading && !showBackgroundPlaceholder)
			)
		}

		var showBackgroundPlaceholder: Bool {
			logs?.isEmpty ?? true
		}

		init(containerID: Container.ID, portainerStore: PortainerStore, preferences: Preferences) {
			self.containerID = containerID
			self.portainerStore = portainerStore
			self.preferences = preferences
		}

		@discardableResult
		func getLogs() -> Task<Void, Error> {
			fetchTask?.cancel()
			let task = Task { @MainActor in
				defer { if !Task.isCancelled { self.fetchTask = nil } }

				self.viewState = viewState.reloading

				do {
					let includeTimestamps = preferences.clIncludeTimestamps
					// https://github.com/portainer/portainer/blob/8bb5129be039c3e606fb1dcc5b31e5f5022b5a7e/app/docker/helpers/logHelper/formatLogs.ts#L124
					let logs = try await portainerStore.fetchContainerLogs(
						for: containerID,
						tail: .limit(lineCount),
						timestamps: includeTimestamps
					)

					let (logsParsed, entries) = await Task.detached {
						let logsParsed = ANSIParser.trim(logs)
						let entries = logsParsed
							.split(whereSeparator: \.isNewline)
							.enumerated()
							.map { LogEntry(line: $0, string: String($1), includeTimestamps: includeTimestamps) }
						return (logsParsed, entries)
					}.value
					try Task.checkCancellation()

					self.entries = entries
					updateFilteredLogs()
					self.viewState = .success(logsParsed)
				} catch {
					guard !error.isCancellationError else { return }
					self.viewState = .failure(error)
					throw error
				}
			}
			self.fetchTask = task
			return task
		}

		private func updateFilteredLogs() {
			let isSearching = isSearchVisible && !searchText.isEmpty

			if isSearching && isSearchFilteringLines {
				logs = entries?.filter { $0.string.localizedCaseInsensitiveContains(searchText) }
			} else {
				logs = entries
			}

			if isSearching, let logs {
				searchOccurences = logs.reduce(0) { $0 + $1.string.occurrences(of: searchText) }
			} else {
				searchOccurences = nil
			}
		}
	}
}

// MARK: - ContainerLogsView+LogEntry

extension ContainerLogsView {
	struct LogEntry: Hashable, Identifiable {
		nonisolated(unsafe) private static let formatter: ISO8601DateFormatter = {
			let formatter = ISO8601DateFormatter()
			formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
			return formatter
		}()

		var line: Int
		/// Full line, as received.
		var string: String
		/// Line without the timestamp.
		var content: String
		var date: Date?

		var id: Int {
			line
		}

		init(line: Int, string: String, includeTimestamps: Bool) {
			self.line = line
			self.string = string

			if includeTimestamps {
				let split = string
					.trimmingCharacters(in: .whitespacesAndNewlines)
					.split(separator: " ", maxSplits: 1)
				let timestamp = split.first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""

				self.date = Self.formatter.date(from: timestamp)

				if split.count == 2 {
					self.content = String(split[1])
				} else if self.date != nil {
					self.content = ""
				} else {
					self.content = string
				}
			} else {
				self.content = string
			}
		}
	}
}

private extension String {
	/// Case-insensitive count of non-overlapping occurrences of `searchText`.
	func occurrences(of searchText: String) -> Int {
		var count = 0
		var searchRange = startIndex..<endIndex
		while let range = range(of: searchText, options: .caseInsensitive, range: searchRange) {
			count += 1
			searchRange = range.upperBound..<endIndex
		}
		return count
	}
}
