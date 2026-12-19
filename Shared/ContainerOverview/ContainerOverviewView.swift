import PortainerKit
import SwiftUI

struct ContainerOverviewView: View {
	@Environment(\.dynamicTypeSize) private var typeSize
	@State private var showsProblems = false
	let overview: ContainerOverview
	let endpoint: String
	let date: Date?
	var expanded = false
	var selection: ContainerOverview.Filter?
	var onSelect: ((ContainerOverview.Filter) -> Void)?

	private var interactive: Bool { onSelect != nil }
	private var stacked: Bool { interactive && typeSize.isAccessibilitySize }
	private var ringSize: CGFloat { expanded || interactive ? 116 : 78 }

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			header
			gap
			status
			if overview.problemCount > 0 {
				gap
				problemSummary
			} else if !interactive && !expanded {
				Spacer(minLength: 4)
			}
			if expanded {
				gap
				Divider()
				gap
				healthDetails
			}
		}
		.onChange(of: endpoint) { showsProblems = false }
		.onChange(of: overview.problemCount) { if overview.problemCount == 0 { showsProblems = false } }
		.lineLimit(stacked ? nil : 1)
		.minimumScaleFactor(0.8)
		.font(.subheadline)
	}

	@ViewBuilder private var gap: some View {
		if interactive { Color.clear.frame(height: 8) } else { Spacer(minLength: 4) }
	}

	private var header: some View {
		HStack(spacing: 7) {
			Image(systemName: "server.rack")
				.foregroundStyle(.secondary)
				.accessibilityHidden(true)
			Text(verbatim: endpoint)
				.fontWeight(.semibold)
				.privacySensitive()
			Spacer(minLength: 4)
			if let date {
				Text(date, style: .time)
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: !stacked, vertical: true)
			}
		}
	}

	private var status: some View {
		let groups = overview.groups(expanded: expanded)
		let layout = stacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: expanded ? 28 : 22))
		return layout {
			OverviewRing(groups: groups, total: overview.total)
				.frame(maxWidth: ringSize, maxHeight: ringSize)
			VStack(spacing: 0) {
				ForEach(groups) { group in
					control(group.filter) { metric(group) }
				}
			}
			.frame(maxHeight: interactive ? nil : ringSize)
		}
		.frame(maxWidth: .infinity)
	}

	@ViewBuilder
	private func control(_ filter: ContainerOverview.Filter, @ViewBuilder label: () -> some View) -> some View {
		if let onSelect {
			let selected = selection == filter
			Button {
				onSelect(filter)
			} label: {
				label()
					.padding(.horizontal, 8)
					.frame(minHeight: 44)
					.background(.tint.opacity(selected ? 0.16 : 0), in: .rect(cornerRadius: 10))
					.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.accessibilityAddTraits(selected ? .isSelected : [])
		} else {
			label()
		}
	}

	private func metric(_ group: ContainerOverview.Group) -> some View {
		HStack(spacing: 8) {
			Circle().fill(group.color).frame(width: 8, height: 8)
			if group.states.count > 1 {
				Text("ContainerOverview.Other")
			} else if group.states.contains(.running) {
				Text("ContainerOverview.Running")
			} else if let state = group.states.first {
				Text(verbatim: state.title)
			}
			Spacer(minLength: 4)
			if selection == group.filter {
				Image(systemName: "checkmark").foregroundStyle(.tint)
			}
			Text(group.count, format: .number)
				.fontWeight(.semibold)
				.monospacedDigit()
		}
		.font(interactive ? .body : .subheadline)
		.frame(maxHeight: interactive ? nil : .infinity)
		.accessibilityElement(children: .combine)
	}

	private var hasErrors: Bool { overview.problemCount > overview.unhealthy }

	private var summaryLabel: some View {
		HStack(spacing: 6) {
			Image(systemName: hasErrors ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
				.accessibilityHidden(true)
			if overview.problems.count == 1, let problem = overview.problems.keys.first {
				problemTitle(problem, count: overview.problemCount)
			} else {
				Text("ContainerOverview.Problems \(overview.problemCount)")
			}
			Spacer(minLength: 0)
			if interactive {
				Image(systemName: showsProblems ? "chevron.up" : "chevron.down")
					.accessibilityHidden(true)
			} else if overview.problems.count == 1, let names = overview.problems.values.first,
					  !expanded || hasErrors {
				affectedNames(names, limit: 2).foregroundStyle(Color.primary)
			}
		}
		.foregroundStyle(hasErrors ? Color.red : Color.orange)
		.font(interactive ? .footnote.weight(.semibold) : .caption.weight(.semibold))
		.padding(.horizontal, interactive ? 10 : 0)
		.frame(maxWidth: .infinity, minHeight: interactive ? 44 : nil, alignment: .leading)
		.background((hasErrors ? Color.red : Color.orange).opacity(interactive ? 0.11 : 0), in: .rect(cornerRadius: 11))
		.contentShape(.rect)
	}

	@ViewBuilder private var problemSummary: some View {
		if interactive {
			Button { showsProblems.toggle() } label: { summaryLabel }
				.buttonStyle(.plain)
				.accessibilityValue(showsProblems ? Text("ContainerOverview.Expanded") : Text("ContainerOverview.Collapsed"))
			if showsProblems {
				ForEach(ContainerOverview.Problem.allCases, id: \.self) { problem in
					if let names = overview.problems[problem] {
						control(.problem(problem)) {
							HStack {
								VStack(alignment: .leading, spacing: 3) {
									problemTitle(problem, count: names.count)
										.font(.subheadline.weight(.medium))
									affectedNames(names, limit: 4)
										.font(.caption)
								}
								Spacer()
								Image(systemName: selection == .problem(problem) ? "checkmark" : "line.3.horizontal.decrease.circle")
									.foregroundStyle(.tint)
							}
							.padding(.vertical, 5)
						}
					}
				}
			}
		} else if overview.problems.count > 1 {
			HStack(spacing: 6) {
				ForEach(ContainerOverview.Problem.allCases, id: \.self) { problem in
					if let names = overview.problems[problem] {
						HStack(spacing: 3) {
							Image(systemName: problem == .unhealthy ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
								.accessibilityHidden(true)
							switch problem {
							case .dead: problemTitle(problem, count: names.count)
							case .abnormalExit: Text("ContainerOverview.ShortExit \(names.count)")
							case .unhealthy: Text("ContainerOverview.ShortChecks \(names.count)")
							}
						}
						.foregroundStyle(problem == .unhealthy ? Color.orange : Color.red)
						.accessibilityElement(children: .ignore)
						.accessibilityLabel(problemTitle(problem, count: names.count))
					}
				}
			}
			.font(.caption.weight(.semibold))
		} else {
			summaryLabel
		}
	}

	private func problemTitle(_ problem: ContainerOverview.Problem, count: Int) -> Text {
		switch problem {
		case .dead: Text("ContainerOverview.DeadCount \(count)")
		case .abnormalExit: Text("ContainerOverview.ExitCount \(count)")
		case .unhealthy: Text("ContainerOverview.FailedChecks \(count)")
		}
	}

	private func affectedNames(_ names: [String], limit: Int) -> some View {
		HStack(spacing: 4) {
			Text(verbatim: names.prefix(limit).joined(separator: " · "))
				.privacySensitive()
			if names.count > limit { more(names.count - limit) }
		}
		.foregroundStyle(.secondary)
	}

	private var healthDetails: some View {
		VStack(alignment: .leading, spacing: 5) {
			Text("ContainerOverview.Checks")
				.font(.headline)
			if overview.counts[.running] == nil && overview.unhealthy == 0 {
				Text("ContainerOverview.NoActive").foregroundStyle(.secondary)
			} else {
				healthRow("ContainerOverview.HealthyLabel", count: overview.healthy, icon: "checkmark.circle.fill", color: .green)
				if overview.starting > 0 {
					healthRow("ContainerOverview.StartingLabel", count: overview.starting, icon: "clock.fill", color: .blue)
				}
				healthRow("ContainerOverview.UnknownLabel", count: overview.unknownHealth, icon: "minus.circle.fill", color: .secondary)
				healthRow("ContainerOverview.UnhealthyLabel", count: overview.unhealthy, icon: "exclamationmark.triangle.fill", color: .orange)
				if let names = overview.problems[.unhealthy] {
					affectedNames(names, limit: 4).padding(.leading, 26)
				}
			}
		}
		.font(.footnote)
	}

	private func more(_ count: Int) -> some View {
		Text(verbatim: "+\(count)")
			.fixedSize()
			.accessibilityLabel(Text("ContainerOverview.More \(count)"))
	}

	private func healthRow(_ title: LocalizedStringKey, count: Int, icon: String, color: Color) -> some View {
		HStack {
			Image(systemName: icon).foregroundStyle(color).frame(width: 18)
			Text(title)
			Spacer()
			Text(count, format: .number).fontWeight(.semibold).monospacedDigit()
		}
		.accessibilityElement(children: .combine)
	}
}
