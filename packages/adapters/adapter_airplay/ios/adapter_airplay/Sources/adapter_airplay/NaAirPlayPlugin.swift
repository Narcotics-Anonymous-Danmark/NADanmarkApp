import AVFoundation
import AVKit
import Flutter
import UIKit

private final class AirPlayRoutes: AirPlayRoutesStreamHandler {
    var sink: PigeonEventSink<AirPlayRouteMessage>?

    override func onListen(withArguments arguments: Any?, sink: PigeonEventSink<AirPlayRouteMessage>) {
        self.sink = sink
        sink.success(NaAirPlayPlugin.currentRoute())
    }

    override func onCancel(withArguments arguments: Any?) {
        sink = nil
    }
}

public class NaAirPlayPlugin: NSObject, FlutterPlugin, AirPlayHostApi, AVRoutePickerViewDelegate {

    private let routes = AirPlayRoutes()
    private var picker: AVRoutePickerView?
    private var fallbackBackdrop: UIView?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = NaAirPlayPlugin()
        AirPlayHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
        AirPlayRoutesStreamHandler.register(with: registrar.messenger(), streamHandler: instance.routes)
        NotificationCenter.default.addObserver(
            instance,
            selector: #selector(routeChanged(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: nil
        )
    }

    func current() throws -> AirPlayRouteMessage {
        return Self.currentRoute()
    }

    func choose() throws {
        guard let host = Self.hostView() else {
            throw PigeonError(code: "no_view", message: "No view controller", details: nil)
        }
        showPicker(in: host)
    }

    public func routePickerViewDidEndPresentingRoutes(_ routePickerView: AVRoutePickerView) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.removePicker()
        }
    }

    @objc private func routeChanged(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.routes.sink?.success(Self.currentRoute())
        }
    }

    private func showPicker(in host: UIView) {
        removePicker()

        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = false
        picker.delegate = self
        picker.alpha = 0.02
        host.addSubview(picker)
        pinInSafeArea(picker, of: host, side: 44)
        host.layoutIfNeeded()
        self.picker = picker

        if let button = Self.findButton(in: picker) {
            button.sendActions(for: .touchUpInside)
        } else {
            showFallback(picker, in: host)
        }
    }

    private static func hostView() -> UIView? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
        return window?.rootViewController?.view
    }

    static func currentRoute() -> AirPlayRouteMessage {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let airplay = outputs.contains { $0.portType == .airPlay }
        let primary = outputs.first { $0.portType == .airPlay } ?? outputs.first
        return AirPlayRouteMessage(airplay: airplay, routeName: primary?.portName ?? "")
    }

    private static func findButton(in view: UIView) -> UIButton? {
        for subview in view.subviews {
            if let button = subview as? UIButton {
                return button
            }
            if let nested = findButton(in: subview) {
                return nested
            }
        }
        return nil
    }

    private func showFallback(_ picker: AVRoutePickerView, in host: UIView) {
        let backdrop = UIControl(frame: host.bounds)
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        backdrop.addTarget(self, action: #selector(dismissFallback), for: .touchUpInside)
        host.insertSubview(backdrop, belowSubview: picker)
        fallbackBackdrop = backdrop

        picker.alpha = 1
        picker.removeFromSuperview()
        host.addSubview(picker)
        pinInSafeArea(picker, of: host, side: 88)
        picker.backgroundColor = UIColor.systemBackground
        picker.layer.cornerRadius = 16
        picker.activeTintColor = .systemBlue
        picker.tintColor = .label
    }

    private func pinInSafeArea(_ picker: AVRoutePickerView, of host: UIView, side: CGFloat) {
        let safeArea = host.safeAreaLayoutGuide
        picker.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            picker.widthAnchor.constraint(equalToConstant: side),
            picker.heightAnchor.constraint(equalToConstant: side),
            picker.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
            picker.centerYAnchor.constraint(equalTo: safeArea.centerYAnchor)
        ])
    }

    @objc private func dismissFallback() {
        removePicker()
    }

    private func removePicker() {
        picker?.removeFromSuperview()
        picker = nil
        fallbackBackdrop?.removeFromSuperview()
        fallbackBackdrop = nil
    }
}
