import Foundation
import UIKit
import WebKit
import Capacitor
import UserNotifications

/// ChapterBridgePlugin — iOS counterpart of the Android shell's native surface
/// for ChapterOnce: `BillingBridge` (Play Billing) + `AndroidBridge`
/// (saveTextFile / saveBlob file export, the daily reading reminder
/// remindSync / notifGranted / requestNotifPerm / openNotifSettings, and
/// setBackState). A document-start user script defines both objects with the
/// exact JS-facing names/signatures the shipped web core already calls;
/// StoreKit 2 (product pro_unlock, $0.99 non-consumable) backs billing and
/// UNUserNotificationCenter backs the reminder, so the core runs unchanged
/// apart from the approved iOS cuts. Billing state is pushed through
/// `window.__onBilling` as a JSON string in the Android shape:
///   {"owned": <bool>, "status": ..., "price": "...", "debug": "..."}
/// The synchronous `notifGranted()` is served from a JS-side cache that
/// native seeds at document start and refreshes on every change — the same
/// mirror pattern as the EMS Field Calc port. The blob-download shim mirrors
/// the Android shell's BLOB_SHIM: the core's CSV/backup export clicks an
/// `a[download]` with a blob: URL, which WKWebView cannot save, so the bytes
/// are routed to the native share sheet via saveBlob. The core's promo-code
/// entry is cut from the iOS copy (Jim's 2026-12-02 ruling: promo-code entry
/// never ships on iOS), so the promo grant path has no writer on this
/// platform (promoGranted() is pinned false in the core).
@objc(ChapterBridgePlugin)
public class ChapterBridgePlugin: CAPPlugin, CAPBridgedPlugin,
    UNUserNotificationCenterDelegate {

    public let identifier = "ChapterBridgePlugin"
    public let jsName = "ChapterBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "billingBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRefresh", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTextFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveBlob", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "remindSync", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "syncNotifGranted", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestNotifPerm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openNotifSettings", returnType: CAPPluginReturnPromise)
    ]

    private static let reminderID = "chapteronce-reminder"

    private static let shimJS = #"""
(function(){
  if (window.BillingBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.ChapterBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.__prBillingState = '';
  window.__chapterNotifGranted = true;
  window.BillingBridge = {
    getState: function(){ callNative('billingRefresh', {}); return window.__prBillingState || ''; },
    refresh: function(){ callNative('billingRefresh', {}); },
    buy: function(){ callNative('billingBuy', {}); },
    restore: function(){ callNative('billingRestore', {}); }
  };
  window.AndroidBridge = {
    saveTextFile: function(name, content){ callNative('saveTextFile', {name: name || 'export.txt', content: content || ''}); },
    saveBlob: function(b64, name){ callNative('saveBlob', {base64: b64 || '', name: name || 'export.txt'}); },
    setBackState: function(consumed){ window.__chapterBack = !!consumed; },
    remindSync: function(on, hh, mm, title){ callNative('remindSync', {on: !!on, hh: hh|0, mm: mm|0, title: title || ''}); },
    notifGranted: function(){ callNative('syncNotifGranted', {}); return !!window.__chapterNotifGranted; },
    requestNotifPerm: function(){ callNative('requestNotifPerm', {}); },
    openNotifSettings: function(){ callNative('openNotifSettings', {}); }
  };
  function blobToB64(blob, cb){ var r = new FileReader(); r.onload = function(){ cb(String(r.result || '').split(',')[1] || ''); }; r.readAsDataURL(blob); }
  document.addEventListener('click', function(e){
    var a = e.target && e.target.closest ? e.target.closest('a[download]') : null;
    if (!a) return;
    var href = a.getAttribute('href') || '';
    if (href.indexOf('blob:') === 0) {
      e.preventDefault();
      fetch(href).then(function(r){ return r.blob(); }).then(function(b){
        blobToB64(b, function(b64){ try { window.AndroidBridge.saveBlob(b64, a.getAttribute('download') || 'export.txt'); } catch(x){} });
      }).catch(function(){});
    }
  }, true);
})();
"""#

    private let store = StoreKitManager()

    override public func load() {
        if let webView = bridge?.webView {
            webView.configuration.userContentController.addUserScript(
                WKUserScript(source: ChapterBridgePlugin.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        UNUserNotificationCenter.current().delegate = self
        store.onState = { [weak self] json in self?.pushBilling(json) }
        store.onToast = { [weak self] msg in self?.toast(msg) }
        store.refresh()
        refreshNotifCache()
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        for delay in [2.0, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.pushBilling(self.store.stateJSON())
                self.refreshNotifCache()
            }
        }
    }

    @objc private func appDidBecomeActive() {
        store.refresh()
        refreshNotifCache()
        eval("window.__onNativeResume&&window.__onNativeResume()")
    }

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.bridge?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func jsStringLiteral(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }

    private func pushBilling(_ json: String) {
        eval("window.__prBillingState=\(jsStringLiteral(json));window.__onBilling&&window.__onBilling(\(jsStringLiteral(json)))")
    }

    private func toast(_ msg: String) {
        eval("window.toast&&window.toast(\(jsStringLiteral(msg)))")
    }

    // MARK: - Billing

    @objc func billingBuy(_ call: CAPPluginCall) { store.buy(); call.resolve() }
    @objc func billingRestore(_ call: CAPPluginCall) { store.restore(); call.resolve() }
    @objc func billingRefresh(_ call: CAPPluginCall) { store.refresh(); call.resolve() }

    // MARK: - File export (AndroidBridge saveTextFile / saveBlob)

    private func presentShare(items: [Any], _ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let vc = self?.bridge?.viewController else { call.resolve(); return }
            let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = activity.popoverPresentationController {
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            }
            vc.present(activity, animated: true, completion: nil)
            call.resolve()
        }
    }

    @objc func saveTextFile(_ call: CAPPluginCall) {
        let name = call.getString("name") ?? "export.txt"
        let content = call.getString("content") ?? ""
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            presentShare(items: [url], call)
        } catch {
            presentShare(items: [content], call)
        }
    }

    @objc func saveBlob(_ call: CAPPluginCall) {
        let name = call.getString("name") ?? "export.txt"
        let base64 = call.getString("base64") ?? ""
        guard let data = Data(base64Encoded: base64) else {
            presentShare(items: [base64], call)
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            presentShare(items: [url], call)
        } catch {
            call.resolve()
        }
    }

    // MARK: - Daily reading reminder (AndroidBridge reminder surface)
    //
    // Android semantics: the page syncs {on, time, current in-progress book
    // title} on every save; a one-shot alarm fires the local notification
    // and re-arms daily. The iOS equivalent is a single repeating calendar
    // trigger — it needs no re-arm and survives force-stop, which is at
    // least as strong as the Android contract. Notification text matches
    // the Android receiver verbatim.

    @objc func remindSync(_ call: CAPPluginCall) {
        let on = call.getBool("on") ?? false
        let hh = call.getInt("hh") ?? 19
        let mm = call.getInt("mm") ?? 0
        let title = call.getString("title") ?? ""
        let defaults = UserDefaults.standard
        defaults.set(on, forKey: "remindOn")
        defaults.set(hh, forKey: "remindHH")
        defaults.set(mm, forKey: "remindMM")
        defaults.set(title, forKey: "remindTitle")
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [ChapterBridgePlugin.reminderID])
        if on {
            let content = UNMutableNotificationContent()
            content.title = "ChapterOnce"
            content.body = title.isEmpty
                ? "Time to read — a few pages is all it takes"
                : "Time to read — \(title) is waiting"
            content.sound = .default
            var comps = DateComponents()
            comps.hour = hh
            comps.minute = mm
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let request = UNNotificationRequest(identifier: ChapterBridgePlugin.reminderID,
                                                content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
        call.resolve()
    }

    private func refreshNotifCache() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let granted: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: granted = true
            case .denied: granted = false
            default: granted = true // notDetermined: no denial yet — the core shows the blocked note only on a real denial, matching the Android pre-permission state
            }
            self?.eval("window.__chapterNotifGranted=\(granted)")
        }
    }

    @objc func syncNotifGranted(_ call: CAPPluginCall) {
        refreshNotifCache()
        call.resolve()
    }

    @objc func requestNotifPerm(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
                self?.refreshNotifCache()
                self?.eval("window.__onNotifPerm&&window.__onNotifPerm()")
            }
        call.resolve()
    }

    @objc func openNotifSettings(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
        }
        call.resolve()
    }

    // MARK: - UNUserNotificationCenterDelegate

    public func userNotificationCenter(_ center: UNUserNotificationCenter,
                                       willPresent notification: UNNotification,
                                       withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
