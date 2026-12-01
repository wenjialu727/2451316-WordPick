import SwiftUI

@main
struct WordPickApp: App {
    @StateObject private var homeModel = AppDependencies.makeHomeModel()
    @StateObject private var wordBookModel = AppDependencies.makeWordBookModel()
    @StateObject private var reviewModel = AppDependencies.makeReviewModel()
    @StateObject private var shakeObserver = AppDependencies.makeShakeObserver()

    var body: some Scene {
        WindowGroup {
            RootTabView(
                homeModel: homeModel,
                wordBookModel: wordBookModel,
                reviewModel: reviewModel,
                shakeObserver: shakeObserver
            )
            .task {
                // UI 测试预置数据；正常启动为无操作。
                await AppDependencies.seedWordBookIfRequested()
            }
        }
    }
}

/// 三 Tab 外壳：拾词 / 生词本 / 复习。TabView 默认选中第一个 Tab。
struct RootTabView: View {
    @ObservedObject var homeModel: HomeViewModel
    @ObservedObject var wordBookModel: WordBookViewModel
    @ObservedObject var reviewModel: ReviewViewModel
    @ObservedObject var shakeObserver: MotionShakeObserver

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

            ReviewView(model: reviewModel, shake: shakeObserver)
                .tabItem {
                    Label("复习", systemImage: "clock.arrow.circlepath")
                }
        }
    }
}
