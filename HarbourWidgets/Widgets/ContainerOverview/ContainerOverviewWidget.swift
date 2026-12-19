import AppIntents
import PortainerKit
import SwiftUI
import WidgetKit

struct ContainerOverviewWidget: Widget {
	struct OverviewIntent: WidgetConfigurationIntent {
		static let title: LocalizedStringResource = "ContainerOverview.Title"

		@Parameter(title: "AppIntents.Parameter.Endpoint.Title")
		var endpoint: OverviewEndpoint?
	}

	var body: some WidgetConfiguration {
		AppIntentConfiguration(kind: HarbourWidgetKind.containerOverview, intent: OverviewIntent.self, provider: Provider()) { entry in
			ContentView(entry: entry)
				.containerBackground(Color.widgetBackground, for: .widget)
		}
		.configurationDisplayName("ContainerOverview.Title")
		.description("ContainerOverview.Description")
		.supportedFamilies([.systemMedium, .systemLarge])
	}

	private struct ContentView: View {
		@Environment(\.widgetFamily) private var family
		let entry: Entry

		var body: some View {
			switch entry.result {
			case .unconfigured:
				Label("ContainerOverview.Configure", systemImage: "server.rack")
			case .unreachable:
				Label("ContainerOverview.Offline", systemImage: "network.slash")
			case .failed:
				Label("ContainerOverview.Failed", systemImage: "exclamationmark.triangle")
			case .loaded(let endpoint, let overview):
				ContainerOverviewView(overview: overview, endpoint: endpoint, date: entry.date, expanded: family == .systemLarge)
					.dynamicTypeSize(...DynamicTypeSize.xLarge)
			}
		}
	}
}

#Preview("Medium", as: .systemMedium) {
	ContainerOverviewWidget()
} timeline: {
	ContainerOverviewWidget.Entry.sample
}

#Preview("Large", as: .systemLarge) {
	ContainerOverviewWidget()
} timeline: {
	ContainerOverviewWidget.Entry.sample
}
