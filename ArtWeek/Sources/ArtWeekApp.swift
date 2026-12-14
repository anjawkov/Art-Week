import SwiftUI

@main
struct ArtWeekApp: App {
    @StateObject private var content = ContentStore()
    @StateObject private var progress = ProgressStore()
    @StateObject private var images = ImageStore()
    @StateObject private var news = NewsStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(content)
                .environmentObject(progress)
                .environmentObject(images)
                .environmentObject(news)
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
            ProgressTab()
                .tabItem { Label("Progress", systemImage: "chart.bar") }
        }
    }
}
