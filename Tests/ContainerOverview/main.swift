import Foundation
import PortainerKit

private func checkStatesAndFilters() {
	let running = (0..<8).map { index in
		Container(
			id: String(index),
			names: ["/db\(index)"],
			state: .running,
			status: index < 3 ? "Up (healthy)" : "Up"
		)
	}
	let containers = running + [
		Container(id: "backup", state: .exited),
		Container(id: "worker", state: .paused),
		Container(id: "unknown")
	]
	let result = ContainerOverview(containers)
	precondition(result.counts == [.running: 8, .exited: 1, .paused: 1, nil: 1])
	precondition(result.total == 11 && result.healthy == 3 && result.unknownHealth == 5)
	let compact = result.groups(expanded: false)
	precondition(compact.count == 3 && compact.last?.states == [.paused, nil])
	precondition(result.groups(expanded: true).count == 4)
	let matches = containers.filter(ContainerOverview.Filter.states([.running]).matches).filter("db2")
	precondition(matches.map(\.id) == ["2"])
	precondition(ContainerOverview([]).total == 0)
}

private func checkHealth() {
	let containers = [
		Container(id: "1", names: ["/postgres"], state: .running, status: "Up 3 hours (unhealthy) "),
		Container(id: "2", state: .running, status: "Up (health: starting)"),
		Container(id: "3", state: .running, status: "Up (healthy-ish)"),
		Container(id: "4", state: .running),
		Container(id: "5", state: .paused, status: "Up (unhealthy)"),
		Container(id: "6", state: .exited, status: "Exited (0)")
	]
	let result = ContainerOverview(containers)
	precondition(result.problems[.unhealthy] == ["5", "postgres"] && result.unhealthy == 2)
	precondition(result.starting == 1 && result.unknownHealth == 2 && result.healthy == 0)
	precondition(containers.filter(ContainerOverview.Filter.problem(.unhealthy).matches).map(\.id) == ["1", "5"])
	let failures = (0..<7).map { Container(id: String($0), state: .running, status: "Up (unhealthy)") }
	let overflow = ContainerOverview(failures.reversed())
	precondition(overflow.problems[.unhealthy]?.prefix(4) == ["0", "1", "2", "3"] && overflow.unhealthy == 7)
}

private func checkDynamicGroups() {
	let states: [Container.State?] = [.running, .exited, .paused, .restarting, .created, .removing, .dead, nil]
	for mask in 0..<(1 << states.count) {
		let containers = states.indices.filter { mask & (1 << $0) != 0 }.map { Container(id: String($0), state: states[$0]) }
		let overview = ContainerOverview(containers)
		for expanded in [false, true] {
			let groups = overview.groups(expanded: expanded)
			let limit = expanded ? 5 : 3
			precondition(groups.count == min(containers.count, limit))
			precondition(groups.reduce(0) { $0 + $1.count } == containers.count)
			for group in groups {
				let matches = containers.filter(group.filter.matches)
				precondition(!matches.isEmpty && matches.count == group.count)
			}
			for container in containers {
				precondition(groups.filter { $0.filter.matches(container) }.count == 1)
			}
		}
	}
}

private func checkProblems() {
	let containers = [
		Container(id: "dead", state: .dead, status: "Exited (1)"),
		Container(id: "backup", state: .exited, status: "Exited (137) 2 hours ago"),
		Container(id: "api", state: .running, status: "Up (unhealthy)"),
		Container(id: "ok", state: .exited, status: "Exited (0)"),
		Container(id: "restart", state: .restarting, status: "Restarting (1)"),
		Container(id: "unknown", state: .exited, status: "Exited (?)"),
		Container(id: "missing", state: .exited)
	]
	let overview = ContainerOverview(containers)
	precondition(overview.problemCount == 3)
	for problem in ContainerOverview.Problem.allCases {
		let filter = ContainerOverview.Filter.problem(problem)
		precondition(overview.availableFilters.contains(filter))
		precondition(overview.problems[problem] == containers.filter(filter.matches).map(\.id))
	}
	let refreshed = ContainerOverview(Array(containers.dropFirst(3)))
	precondition(refreshed.problemCount == 0)
	precondition(!refreshed.availableFilters.contains(.problem(.unhealthy)))
	precondition(!refreshed.availableFilters.contains(.states([.dead, .restarting])))
}

private func checkEndpointIdentity() throws {
	let first = try URL("https://one.example.org", strategy: .url)
	let second = try URL("https://two.example.org", strategy: .url)
	let key = OverviewEndpointID.make(server: first, endpointID: 1)
	precondition(key == OverviewEndpointID.make(server: first, endpointID: 1))
	precondition(key != OverviewEndpointID.make(server: second, endpointID: 1))
	precondition(key != OverviewEndpointID.make(server: first, endpointID: 2))
}

checkStatesAndFilters()
checkHealth()
checkDynamicGroups()
checkProblems()
try checkEndpointIdentity()
print("Container overview checks passed.")
