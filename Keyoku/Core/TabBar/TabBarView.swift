//
//  TabBarView.swift
//  
//
//  
//

import CoreSpotlight
import SwiftUI

struct TabBarScreen: Identifiable {
    var id: String {
        title
    }
    
    let title: String
    let systemImage: String
    @ViewBuilder var screen: () -> AnyView
}

struct TabBarView: View {

    var tabs: [TabBarScreen]
    var searchView: (() -> AnyView)?

    @State private var selectedTab: String = ""
    @State private var launchEvent: LaunchEvent?

    private static let searchTabId = "search"

    /// The first tab is Home, which handles everything that opens the app at a certain screen.
    private var homeTabId: String { tabs.first?.id ?? "" }

    private var selection: Binding<String> {
        Binding(
            get: { selectedTab.isEmpty ? homeTabId : selectedTab },
            set: { selectedTab = $0 }
        )
    }

    var body: some View {
        TabView(selection: selection) {
            ForEach(tabs) { tab in
                Tab(tab.title, systemImage: tab.systemImage, value: tab.id) {
                    tab.screen()
                }
            }

            if let searchView {
                Tab(value: Self.searchTabId, role: .search) {
                    searchView()
                }
            }
        }
        .environment(\.launchEvent, $launchEvent)
        .onOpenURL { url in
            open(.url(url))
        }
        .onContinueUserActivity(CSSearchableItemActionType) { userActivity in
            open(.spotlight(userActivity))
        }
        .onNotificationReceived(name: .pushNotification) { notification in
            open(.pushNotification(notification))
        }
        .onNotificationReceived(name: .quickAction) { notification in
            open(.quickAction(notification))
        }
    }

    private func open(_ source: LaunchEvent.Source) {
        selectedTab = homeTabId
        launchEvent = LaunchEvent(source: source)
    }
}

extension CoreBuilder {
    
    func tabbarView() -> some View {
        TabBarView(
            tabs: [
                TabBarScreen(title: String(localized: "Home"), systemImage: "house.fill", screen: {
                    RouterView { router in
                        homeView(router: router, delegate: HomeDelegate())
                    }
                    .any()
                }),
                TabBarScreen(title: String(localized: "Decks"), systemImage: "menucard.fill", screen: {
                    RouterView { router in
                        decksView(router: router, delegate: DecksDelegate())
                    }
                    .any()
                }),
                TabBarScreen(title: String(localized: "Insights"), systemImage: "chart.bar.fill", screen: {
                    RouterView { router in
                        statsView(router: router)
                    }
                    .any()
                }),
                TabBarScreen(title: String(localized: "Profile"), systemImage: "person.fill", screen: {
                    RouterView { router in
                        profileView(router: router, delegate: ProfileDelegate())
                    }
                    .any()
                })
            ],
            searchView: {
                RouterView { router in
                    searchView(router: router, delegate: SearchDelegate())
                }
                .any()
            }
        )
    }

}

#Preview("Fake tabs") {
    TabBarView(
        tabs: [
            TabBarScreen(title: "Explore", systemImage: "eyes", screen: {
                Color.red.any()
            }),
            TabBarScreen(title: "Chats", systemImage: "bubble.left.and.bubble.right.fill", screen: {
                Color.blue.any()
            }),
            TabBarScreen(title: "Profile", systemImage: "person.fill", screen: {
                Color.green.any()
            })
        ]
    )
}

#Preview("Real tabs") {
    let container = DevPreview.shared.container()
    let builder = CoreBuilder(interactor: CoreInteractor(container: container))
    
    return builder.tabbarView()
}
