import UIKit
import Capacitor
import FBSDKCoreKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Meta (Facebook) SDK: אירועי התקנה ופתיחה לקמפיינים של התקנות אפליקציה
        if AppDelegate.metaReady {
            ApplicationDelegate.shared.application(application, didFinishLaunchingWithOptions: launchOptions)
        }
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and invalidate graphics rendering callbacks. Games should use this method to pause the game.
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the active state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // באפליקציה עם Scenes אפל לא קוראת לפונקציה הזו; הקריאה בפועל נמצאת ב-SceneDelegate.sceneDidBecomeActive
        AppDelegate.metaActivate()
    }

    /// ה-SDK של Meta מופעל רק כשיש Client Token אמיתי ב-Info.plist (בלעדיו ה-SDK לא שולח אירועים)
    static var metaReady: Bool {
        let t = Bundle.main.object(forInfoDictionaryKey: "FacebookClientToken") as? String ?? ""
        return !t.isEmpty && !t.contains("PENDING")
    }

    /// fb_mobile_activate_app: פעם אחת בכל פעם שהאפליקציה עוברת לחזית
    private static var lastActivate = Date.distantPast
    static func metaActivate() {
        guard metaReady, Date().timeIntervalSince(lastActivate) > 1 else { return }
        lastActivate = Date()
        AppEvents.shared.activateApp()
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Default Configuration",
                                          sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    // התראות מ-Apple: מעביר את הטוקן לפלאגין ההתראות
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        NotificationCenter.default.post(name: .capacitorDidRegisterForRemoteNotifications, object: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        NotificationCenter.default.post(name: .capacitorDidFailToRegisterForRemoteNotifications, object: error)
    }
}
