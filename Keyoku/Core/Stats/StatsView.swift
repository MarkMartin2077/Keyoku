//
//  StatsView.swift
//  Keyoku
//
//  Created by Mark Martin on 2/9/26.
//

import SwiftUI
import Charts

struct StatsView: View {

    @State var presenter: StatsPresenter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                streakCard
                summaryGrid
                dueThisWeekCard
                deckBreakdownCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .navigationTitle("Insights")
        .background(Color(.systemGroupedBackground))
        .onAppear {
            presenter.onViewAppear()
        }
    }

    // MARK: - Streak Card

    private var streakCard: some View {
        StreakCardView(
            currentStreak: presenter.currentStreak,
            longestStreak: presenter.longestStreak,
            todayCompleted: presenter.todayStudied,
            studiedDaysThisWeek: presenter.studiedDaysThisWeek
        )
    }

    // MARK: - Summary Grid

    private var summaryGrid: some View {
        let pairLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))

        return VStack(spacing: 12) {
            pairLayout {
                statCard(
                    title: "Learned",
                    value: "\(presenter.learnedCards)",
                    unit: "of \(presenter.totalCards) cards",
                    icon: "checkmark.circle.fill",
                    color: .green
                )
                statCard(
                    title: "Due Today",
                    value: "\(presenter.dueToday)",
                    unit: presenter.dueToday == 1 ? "card" : "cards",
                    icon: "clock.fill",
                    color: .blue
                )
            }
            statCard(
                title: "Retention",
                value: presenter.retentionRate.map { "\(Int($0 * 100))%" } ?? "—",
                unit: presenter.retentionRate == nil ? "start reviewing" : "of reviewed",
                icon: "chart.line.uptrend.xyaxis",
                color: .purple
            )
        }
    }

    private func statCard(
        title: String,
        value: String,
        unit: String,
        icon: String,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.footnote)
                    .foregroundStyle(color)
                Text(title)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(unit)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.secondarySystemGroupedBackground))
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Due This Week

    private var dueThisWeekCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Due This Week")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            Chart(presenter.dueByDay) { item in
                BarMark(
                    x: .value("Day", item.date, unit: .day),
                    y: .value("Cards", item.count)
                )
                .foregroundStyle(Color.accentColor.gradient)
                .cornerRadius(5)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    if let date = value.as(Date.self) {
                        AxisValueLabel {
                            Text(shortWeekdayLabel(for: date))
                                .font(.caption)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .frame(height: 150)
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.secondarySystemGroupedBackground))
        }
    }

    private func shortWeekdayLabel(for date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    // MARK: - Deck Breakdown

    private var deckBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Deck Breakdown")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            if presenter.perDeckStats.isEmpty {
                Text("No decks yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else {
                ForEach(Array(presenter.perDeckStats.enumerated()), id: \.element.id) { index, stat in
                    VStack(spacing: 0) {
                        if index > 0 {
                            Divider()
                                .padding(.horizontal, 16)
                        }
                        deckRow(stat: stat)
                    }
                }
            }

            Color.clear.frame(height: 4)
        }
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.secondarySystemGroupedBackground))
        }
    }

    private func deckRow(stat: DeckStat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(stat.color.color)
                    .frame(width: 10, height: 10)
                Text(stat.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if stat.dueCards > 0 {
                    Text("\(stat.dueCards) due")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background { Capsule().fill(.orange.opacity(0.15)) }
                }
            }

            HStack(spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(.systemGray5))
                        let ratio = stat.totalCards > 0
                            ? CGFloat(stat.learnedCards) / CGFloat(stat.totalCards)
                            : 0
                        RoundedRectangle(cornerRadius: 3)
                            .fill(.green.opacity(0.7))
                            .frame(width: geo.size.width * ratio)
                    }
                }
                .frame(height: 6)

                Text("\(stat.learnedCards)/\(stat.totalCards)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityLabel("\(stat.learnedCards) of \(stat.totalCards) learned")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - CoreBuilder Extension

extension CoreBuilder {

    func statsView(router: AnyRouter) -> some View {
        StatsView(
            presenter: StatsPresenter(
                interactor: interactor,
                router: CoreRouter(router: router, builder: self)
            )
        )
    }
}

// MARK: - Preview

#Preview {
    let container = DevPreview.shared.container()
    let builder = CoreBuilder(interactor: CoreInteractor(container: container))

    RouterView { router in
        builder.statsView(router: router)
    }
}
