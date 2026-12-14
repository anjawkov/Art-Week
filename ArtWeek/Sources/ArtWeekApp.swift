import SwiftUI

@main
struct ArtWeekApp: App {
    @StateObject private var content = ContentStore()
    @StateObject private var progress = ProgressStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(content)
                .environmentObject(progress)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
            LearnView()
                .tabItem { Label("Learn", systemImage: "book") }
            ArtistsView()
                .tabItem { Label("Artists", systemImage: "paintpalette") }
            QuizHomeView()
                .tabItem { Label("Quiz", systemImage: "questionmark.circle") }
        }
    }
}
