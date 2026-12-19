import CryptoKit
import Foundation
import PortainerKit

struct ContainerOverview: Sendable {
	enum Filter: Equatable {
		case states(Set<Container.State?>)
		case problem(Problem)

		func matches(_ container: Container) -> Bool {
			switch self {
			case .states(let states): states.contains(container.state)
			case .problem(let problem): Problem(container) == problem
			}
		}
	}

	struct Group: Identifiable {
		let states: Set<Container.State?>
		let count: Int
		var id: Set<Container.State?> { states }
		var filter: Filter { .states(states) }
	}

	enum Problem: CaseIterable {
		case dead, abnormalExit, unhealthy

		init?(_ container: Container, health: Health? = nil) {
			if container.state == .dead {
				self = .dead
			} else if container.state == .exited,
					  let status = container.status, status.hasPrefix("Exited ("),
					  let end = status.firstIndex(of: ")"),
					  let code = Int(status.dropFirst("Exited (".count).prefix(upTo: end)), code != 0 {
				self = .abnormalExit
			} else if (health ?? Health(container.status)) == .unhealthy {
				self = .unhealthy
			} else {
				return nil
			}
		}
	}

	enum Health {
		case healthy, unhealthy, starting, unknown

		init(_ status: String?) {
			// The list API returns Docker's display string, not an inspect response.
			let status = status?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
			if status.hasSuffix("(healthy)") {
				self = .healthy
			} else if status.hasSuffix("(unhealthy)") {
				self = .unhealthy
			} else if status.hasSuffix("(health: starting)") {
				self = .starting
			} else {
				self = .unknown
			}
		}
	}

	let total: Int
	private(set) var counts: [Container.State?: Int] = [:]
	private(set) var healthy = 0
	private(set) var starting = 0
	private(set) var unknownHealth = 0
	private(set) var problems: [Problem: [String]] = [:]

	var problemCount: Int { problems.values.reduce(0) { $0 + $1.count } }
	var unhealthy: Int { problems[.unhealthy]?.count ?? 0 }

	var availableFilters: [Filter] {
		groups(expanded: false).map(\.filter) + Problem.allCases.filter { problems[$0] != nil }.map(Filter.problem)
	}

	// The legend, segments and tap targets must use the same partition.
	func groups(expanded: Bool) -> [Group] {
		let order: [Container.State?] = [.running, .exited, .dead, .paused, .restarting, .created, .removing, nil]
		let visible = order.filter { counts[$0] != nil }
		let limit = expanded ? 5 : 3
		let individual = visible.count > limit ? limit - 1 : visible.count
		var result = visible.prefix(individual).map { Group(states: [$0], count: counts[$0, default: 0]) }
		if visible.count > individual {
			let rest = Set(visible.dropFirst(individual))
			result.append(Group(states: rest, count: rest.reduce(0) { $0 + counts[$1, default: 0] }))
		}
		return result
	}

	init(_ containers: [Container]) {
		total = containers.count
		for container in containers {
			counts[container.state, default: 0] += 1
			let health = Health(container.status)
			if let problem = Problem(container, health: health) {
				let name = container.displayName ?? ""
				problems[problem, default: []].append(name.isEmpty ? String(container.id.prefix(12)) : name)
			} else if container.state == .running {
				switch health {
				case .healthy: healthy += 1
				case .starting: starting += 1
				case .unknown: unknownHealth += 1
				case .unhealthy: break
				}
			}
		}
		for problem in Problem.allCases {
			problems[problem]?.sort()
		}
	}
}

/// Bind the endpoint to its server without storing the URL in the widget configuration.
enum OverviewEndpointID {
	static func make(server: URL, endpointID: Endpoint.ID) -> String {
		let digest = SHA256.hash(data: Data(server.absoluteString.utf8))
		return "\(Data(digest).base64EncodedString()):\(endpointID)"
	}
}
