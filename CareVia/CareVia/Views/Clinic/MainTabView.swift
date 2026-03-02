import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            NavigationStack { DashboardView() }
                .tabItem { Label("Home", systemImage: "house.fill") }

            NavigationStack { PatientsView() }
                .tabItem { Label("Patients", systemImage: "person.3.fill") }

            NavigationStack { AppointmentsView() }
                .tabItem { Label("Appointments", systemImage: "calendar") }

            NavigationStack { MessagingCenterView() }
                .tabItem { Label("Channels", systemImage: "message.fill") }

            NavigationStack { ProfileView() }
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
        }
        .tint(CVTheme.primaryDark)
        .toolbarBackground(CVTheme.card, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}

