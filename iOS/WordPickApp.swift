import SwiftUI

@main
struct WordPickApp: App {
    @StateObject private var homeModel = AppDependencies.makeHomeModel()
    @StateObject private var wordBookModel = AppDependencies.makeWordBookModel()
    @StateObject private var reviewModel = AppDependencies.makeReviewModel()

    var body: some Scene {
        WindowGroup {
            RootTabView(
                homeModel: homeModel,
                wordBookModel: wordBookModel,
                reviewModel: reviewModel
            )
        }
    }
}

/// 三 Tab 外壳：拾词 / 生词本 / 复习。TabView 默认选中第一个 Tab。
struct RootTabView: View {
    @ObservedObject var homeModel: HomeViewModel
    @ObservedObject var wordBookModel: WordBookViewModel
    @ObservedObject var reviewModel: ReviewViewModel

    var body: some View {
        TabView {
            HomeView(model: homeModel)
                .tabItem {
                    Label("拾词", systemImage: "text.viewfinder")
                }

            WordBookView(model: wordBookModel)
                .tabItem {
                    Label("生词本", systemImage: "book")
                }

            ReviewView(model: reviewModel)
                .tabItem {
                    Label("复习", systemImage: "clock.arrow.circlepath")
                }
        }
    }
}
