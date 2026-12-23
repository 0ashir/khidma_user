import UIKit
import Flutter
import GoogleMaps
import PassKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override var window: UIWindow? {
    get {
      if let w = super.window {
        return w
      }
      if #available(iOS 13.0, *) {
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
          return scene.windows.first { $0.isKeyWindow } ?? scene.windows.first
        }
      }
      return nil
    }
    set {
      super.window = newValue
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("AIzaSyDNbeNlSQb8NyHK-z-JlVQWicssGnzyJms")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KhidmaApplePay") {
      ApplePaySheet.shared.attach(registrar.messenger())
    }
  }
}

/// The app's own Apple Pay sheet (channel "khidma/apple_pay").
/// "pay" returns PKPaymentToken.paymentData as a JSON string once the customer
/// confirms, while the sheet keeps spinning; "finish" then closes it with the
/// server's answer. Error "cancelled" when the customer closes the sheet.
final class ApplePaySheet: NSObject, PKPaymentAuthorizationControllerDelegate {
  static let shared = ApplePaySheet()
  private var channel: FlutterMethodChannel?
  private var pending: FlutterResult?
  private var completion: ((PKPaymentAuthorizationResult) -> Void)?
  private var controller: PKPaymentAuthorizationController?
  private static let networks: [PKPaymentNetwork] = [.visa, .masterCard]

  func attach(_ messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "khidma/apple_pay", binaryMessenger: messenger)
    c.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    channel = c
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "canPay":
      result(PKPaymentAuthorizationController.canMakePayments(usingNetworks: Self.networks))
    case "pay":
      guard pending == nil, controller == nil,
            let a = call.arguments as? [String: Any],
            let merchant = a["merchantId"] as? String, !merchant.isEmpty,
            let amount = a["amount"] as? String,
            let currency = a["currency"] as? String else {
        result(FlutterError(code: "failed", message: "Apple Pay is not available", details: nil)); return
      }
      let request = PKPaymentRequest()
      request.merchantIdentifier = merchant
      request.supportedNetworks = Self.networks
      request.merchantCapabilities = .capability3DS
      request.countryCode = (a["country"] as? String) ?? "AE"
      request.currencyCode = currency
      request.paymentSummaryItems = [
        PKPaymentSummaryItem(label: (a["label"] as? String) ?? "Khidma Plus", amount: NSDecimalNumber(string: amount))
      ]
      let sheet = PKPaymentAuthorizationController(paymentRequest: request)
      sheet.delegate = self
      pending = result
      controller = sheet
      sheet.present { [weak self] shown in
        if !shown { self?.reply(FlutterError(code: "failed", message: "Apple Pay is not available", details: nil)); self?.controller = nil }
      }
    case "finish":
      let ok = ((call.arguments as? [String: Any])?["success"] as? Bool) ?? false
      completion?(PKPaymentAuthorizationResult(status: ok ? .success : .failure, errors: nil))
      completion = nil
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func reply(_ value: Any?) {
    pending?(value)
    pending = nil
  }

  func paymentAuthorizationController(_ controller: PKPaymentAuthorizationController,
                                      didAuthorizePayment payment: PKPayment,
                                      handler completion: @escaping (PKPaymentAuthorizationResult) -> Void) {
    self.completion = completion
    reply(String(data: payment.token.paymentData, encoding: .utf8) ?? "")
  }

  func paymentAuthorizationControllerDidFinish(_ controller: PKPaymentAuthorizationController) {
    controller.dismiss(completion: nil)
    self.controller = nil
    // Closed before paying: nothing was authorised.
    reply(FlutterError(code: "cancelled", message: nil, details: nil))
    // Never leave Apple's sheet waiting for an answer.
    completion?(PKPaymentAuthorizationResult(status: .failure, errors: nil))
    completion = nil
  }
}


class AppLinks {

    var window: UIWindow?

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
        return handleDeepLink(url: url)
    }

    func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
           let url = userActivity.webpageURL {
            return handleDeepLink(url: url)
        }
        return false
    }

    private func handleDeepLink(url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            return false
        }

        if let urlPattern = components.path.split(separator: "/").last {
            print("URL pattern: \(urlPattern)")
            return true
        }

        return false
    }

}