import SwiftUI

@main
struct SnowNightApp: App {
    var body: some Scene {
        WindowGroup {
            WebView()
                .ignoresSafeArea()
                .background(Color(red: 0.13, green: 0.13, blue: 0.14))
        }
    }
}
