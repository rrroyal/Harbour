//
//  ContainerLogsView+TextView.swift
//  Harbour
//
//  Created by royal on 17/11/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

extension ContainerLogsView {
	struct TextView: View {
		var logs: [LogEntry]
		var scrollProxy: ScrollViewProxy
		var searchText: String

		var body: some View {
			LazyVStack(alignment: .leading, spacing: 0) {
				ForEach(logs) { logEntry in
					HighlightedText(logEntry.string)
						.highlighting(searchText)
//						.textSelection(.enabled)
						.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
				}
			}
#if os(iOS)
			.padding(.horizontal, 10)
#elseif os(macOS)
			.padding(.horizontal)
#endif
			.id(ContainerLogsView.ViewID.logsLabel)
		}
	}
}

// MARK: - Previews

#Preview {
	ScrollViewReader { proxy in
		ScrollView {
			ContainerLogsView.TextView(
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
