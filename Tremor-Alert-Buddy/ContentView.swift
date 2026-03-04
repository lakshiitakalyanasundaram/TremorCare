import SwiftUI

struct ContentView: View {
    enum AppTab: Hashable {
        case home
        case monitor
        case speak
        case tasks
        case contacts
    }

    @StateObject private var model = AppModel()
    @State private var selectedTab: AppTab = .home

    var body: some View {
        
        
        
        
        
        
        
        
        
        
        
        Group {
            if model.onboardingComplete {
                RootTabView(selectedTab: $selectedTab)
            } else {
                OnboardingView()
            }
        }
        .environmentObject(model)
        .preferredColorScheme(nil)
        .onChange(of: selectedTab) { _, newTab in
            if newTab == .home || newTab == .monitor {
                model.startTremorEngineIfNeeded()
            } else {
                model.stopTremorEngine()
            }
        }
    }
}

private struct RootTabView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selectedTab: ContentView.AppTab

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(selectedTab: $selectedTab)
                .tag(ContentView.AppTab.home)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }

            MonitorView()
                .tag(ContentView.AppTab.monitor)
                .tabItem {
                    Label("Monitor", systemImage: "waveform.path.ecg")
                }

            SpeakView()
                .tag(ContentView.AppTab.speak)
                .tabItem {
                    Label("Speak", systemImage: "message.fill")
                }

            TasksView()
                .tag(ContentView.AppTab.tasks)
                .tabItem {
                    Label("Tasks", systemImage: "checklist")
                }

            ContactsView()
                .tag(ContentView.AppTab.contacts)
                .tabItem {
                    Label("Contacts", systemImage: "person.2.fill")
                }
        }
        .tint(.blue)
        .task {
            model.startTremorEngineIfNeeded()
        }
    }
}

#Preview {
    ContentView()
}
