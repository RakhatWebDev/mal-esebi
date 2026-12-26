import XCTest

/// Touches the screen, presses the keys and takes the pictures that
/// `check/phone.py` asks for.
final class Fingers: XCTestCase {
  func testFingers() throws {
    continueAfterFailure = true
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    safari.activate()
    // Touches at a place of the screen. On the home screen and in an app from
    // there they go through the springboard.
    var screen = safari
    var silence = 0
    while silence < 60 {
      let next = call("/next")
      guard let command = try? JSONSerialization.jsonObject(with: next) as? [String: Any] else {
        silence += 1  // The server is not there yet, or not any more.
        sleep(1)
        continue
      }
      silence = 0
      guard let action = command["do"] as? String else { continue }
      let name = command["name"] as? String ?? ""
      var answer: [String: Any] = [:]
      switch action {
      case "tap", "double tap":
        let x = command["x"] as? Double ?? 0
        let y = command["y"] as? Double ?? 0
        let point = screen.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
        if action == "tap" { point.tap() } else { point.doubleTap() }
      case "keys":
        for key in name {
          let button = safari.keyboards.keys[String(key)]
          if button.exists { button.tap() } else { answer["missing"] = String(key) }
        }
      case "fast keys":
        var places: [Character: XCUICoordinate] = [:]
        for key in Set(name) {
          let button = safari.keyboards.keys[String(key)]
          guard button.exists else { answer["missing"] = String(key); continue }
          let frame = button.frame
          places[key] = safari.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
        }
        for key in name { places[key]?.tap() }
      case "type":
        safari.typeText(name)
      case "button":
        let button = safari.toolbars.buttons[name].firstMatch
        answer["exists"] = button.exists
        if button.exists {
          button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
      case "keyboard":
        let keyboard = safari.keyboards.firstMatch
        answer["exists"] = keyboard.exists
        if keyboard.exists {
          let frame = keyboard.frame
          answer["frame"] = [frame.minX, frame.minY, frame.width, frame.height].map(Double.init)
          answer["keys"] = safari.keyboards.keys.allElementsBoundByIndex.map(\.label)
        }
        answer["toolbar"] = safari.toolbars.buttons.allElementsBoundByIndex.map(\.label)
      case "use":
        screen = XCUIApplication(bundleIdentifier: name)
      case "activate":
        XCUIApplication(bundleIdentifier: name).activate()
      case "home":
        XCUIDevice.shared.press(.home)
      case "lock":
        // Not public, but nothing else presses this button.
        let button = NSSelectorFromString("pressLockButton")
        answer["exists"] = XCUIDevice.shared.responds(to: button)
        if XCUIDevice.shared.responds(to: button) { XCUIDevice.shared.perform(button) }
      case "swipe left":
        screen.swipeLeft()
      case "swipe up":
        screen.swipeUp()
      case "press":
        // The first of these names that can be touched.
        let names = command["names"] as? [String] ?? []
        let found = screen.descendants(matching: .any)
          .matching(NSPredicate(format: "label IN %@ OR identifier IN %@", names, names))
        let end = Date().addingTimeInterval(command["limit"] as? Double ?? 10)
        var pressed = ""
        repeat {
          for element in found.allElementsBoundByIndex
          where element.exists && element.isEnabled && element.isHittable {
            pressed = "\(element.elementType.rawValue) \(element.label) \(element.identifier) \(element.frame)"
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            break
          }
          if pressed.isEmpty { usleep(300_000) }
        } while pressed.isEmpty && Date() < end
        answer["pressed"] = pressed
      case "tree":
        answer["text"] = screen.debugDescription
      case "picture":
        _ = call("/done", XCUIScreen.main.screenshot().pngRepresentation)
        continue
      case "quit":
        _ = call("/done", Data("{}".utf8))
        return
      default:
        break
      }
      _ = call("/done", (try? JSONSerialization.data(withJSONObject: answer)) ?? Data("{}".utf8))
    }
  }

  private func call(_ path: String, _ body: Data? = nil) -> Data {
    var request = URLRequest(url: URL(string: "http://localhost:8127" + path)!, timeoutInterval: 60)
    if let body {
      request.httpMethod = "POST"
      request.httpBody = body
    }
    var result = Data()
    let done = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: request) { data, _, _ in
      result = data ?? Data()
      done.signal()
    }.resume()
    done.wait()
    return result
  }
}
