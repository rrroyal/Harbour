//
//  ContainerLogsView+SeparatedView.swift
//  Harbour
//
//  Created by royal on 17/11/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

// MARK: - ContainerLogsView+SeparatedView

extension ContainerLogsView {
	struct SeparatedView: View {
		var logs: [LogEntry]
		var scrollProxy: ScrollViewProxy
		var searchText: String

		var body: some View {
			LazyVStack(alignment: .leading) {
				SeparatedLayout {
					ForEach(logs) { logEntry in
						VStack(alignment: .leading, spacing: 2) {
							HighlightedText(logEntry.content)
								.highlighting(searchText)
//								.textSelection(.enabled)

							if let date = logEntry.date {
								Text(date, format: .dateTime)
									.font(.caption2)
									.fontDesign(.monospaced)
									.foregroundStyle(.secondary)
							}
						}
						.padding(.vertical, 1)
						.padding(.horizontal, 10)
						.frame(maxWidth: .infinity, alignment: .leading)
					}
				}
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
			.id(ContainerLogsView.ViewID.logsLabel)
		}
	}
}

// MARK: - ContainerLogsView.SeparatedView+SeparatedLayout

private extension ContainerLogsView.SeparatedView {
	struct SeparatedLayout<Content: View>: View {
		@ViewBuilder var content: Content

		var body: some View {
			Group(subviews: content) { subviews in
				ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
					subview

					if subviews.endIndex > index + 1 {
						Divider()
					}
				}
			}
		}
	}
}

// MARK: - Previews

#Preview("Without Timestamps") {
	ScrollViewReader { proxy in
		ScrollView {
			ContainerLogsView.SeparatedView(
				logs: ContainerLogsView.PreviewContext.logs
					.split(separator: "\n")
					.enumerated()
					.map { .init(line: $0, string: String($1), includeTimestamps: false) },
				scrollProxy: proxy,
				searchText: "lsio"
			)
		}
	}
}

#Preview("With Timestamps") {
	ScrollViewReader { proxy in
		ScrollView {
			ContainerLogsView.SeparatedView(
				logs: ContainerLogsView.PreviewContext.logsTimestamped
					.split(separator: "\n")
					.enumerated()
					.map { .init(line: $0, string: String($1), includeTimestamps: true) },
				scrollProxy: proxy,
				searchText: "lsio"
			)
		}
	}
}
