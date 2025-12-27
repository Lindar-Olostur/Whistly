import SwiftUI
import FirebaseCore

#if os(iOS)
import UIKit

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        FirebaseApp.configure()
        return true
    }
}
#endif

@main
struct WhistlyApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    #endif
    @State var viewModel = MainContainer()
    
    init() {
        #if os(macOS)
        FirebaseApp.configure()
        #endif
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
            .environment(viewModel)
        }
    }
}
