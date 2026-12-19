import PortainerKit
import WidgetKit

extension ContainerOverviewWidget {
	struct Entry: TimelineEntry {
		enum Result {
			case unconfigured, unreachable, failed
			case loaded(String, ContainerOverview)
		}

		let date: Date
		let result: Result

		static var sample: Self {
			let running = (0..<14).map { index in
				Container(id: String(index), state: .running, status: index < 12 ? "Up (healthy)" : "Up")
			}
			let overview = ContainerOverview(running + [
				Container(id: "db", names: ["postgres"], state: .running, status: "Up (unhealthy)"),
				Container(id: "cache", names: ["redis"], state: .running, status: "Up (unhealthy)"),
				Container(id: "jobs", state: .paused),
				Container(id: "backup", state: .exited)
			])
			return Self(date: .now, result: .loaded("Homelab", overview))
		}
	}

	struct Provider: AppIntentTimelineProvider {
		func placeholder(in context: Context) -> Entry { .sample }

		func snapshot(for configuration: OverviewIntent, in context: Context) async -> Entry {
			if context.isPreview { return .sample }
			return await load(configuration)
		}

		func timeline(for configuration: OverviewIntent, in context: Context) async -> Timeline<Entry> {
			let entry = await load(configuration)
			return Timeline(entries: [entry], policy: .atEnd)
		}

		private func load(_ configuration: OverviewIntent) async -> Entry {
			guard let endpoint = configuration.endpoint else {
				return Entry(date: .now, result: .unconfigured)
			}
			do {
				let store = IntentPortainerStore()
				try await store.setupIfNeeded()
				let server = store.portainer.serverURL
				guard endpoint.matches(server) else {
					return Entry(date: .now, result: .unconfigured)
				}
				let containers = try await store.portainer.fetchContainers(endpointID: endpoint.endpointID)
				guard await Preferences.shared.selectedServer == server?.absoluteString else {
					return Entry(date: .now, result: .unconfigured)
				}
				return Entry(date: .now, result: .loaded(endpoint.name, ContainerOverview(containers)))
			} catch {
				return Entry(date: .now, result: error is URLError ? .unreachable : .failed)
			}
		}
	}
}
