import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  func didInitializeImplicitFlutterEngine(_ bridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: bridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "it.verbario/almanacco", binaryMessenger: bridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      if call.method == "calendar", let args = call.arguments as? [String: Any],
         let storage = UserDefaults(suiteName: "group.it.verbario.verbario") {
        for key in ["seed","anchor","day","word"] { storage.set(args[key], forKey: key) }
        WidgetCenter.shared.reloadTimelines(ofKind: "VerbarioAlmanacco")
        result(nil)
        return
      }
      guard call.method == "reminder", let args = call.arguments as? [String: Any],
            let enabled = args["on"] as? Bool, let minute = args["minute"] as? Int else {
        result(FlutterMethodNotImplemented)
        return
      }
      let center = UNUserNotificationCenter.current()
      let id = "it.verbario.daily"
      if !enabled {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        result(true)
        return
      }
      center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
        guard granted else { DispatchQueue.main.async { result(false) }; return }
        var when = DateComponents()
        when.hour = minute / 60
        when.minute = minute % 60
        let content = UNMutableNotificationContent()
        content.title = "Verbario · Parola del giorno"
        content.body = "Apri la pagina di oggi e aggiungila alla tua raccolta."
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true))) { error in
          DispatchQueue.main.async { result(error == nil) }
        }
      }
    }
  }
}
