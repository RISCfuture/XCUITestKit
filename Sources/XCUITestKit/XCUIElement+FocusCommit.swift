public import Testing
public import XCUIAutomation

@MainActor
extension XCUIElement {
  /**
   Commit this field by moving first responder to another focusable element.

   A `TextField(value:format:)` only writes to its binding when editing ends.
   A `numberPad` / `decimalPad` has no Return key, and when the form fits
   onscreen the keyboard can't be dismissed by scroll or tap-away — so the only
   reliable way to end editing is to move focus to another field. Pass a sibling
   `other` element (already scrolled into view by the caller); this taps it to
   take first responder, committing `self`.

   Unlike the keyboard-centric text-entry helpers this lives outside any
   soft-keyboard assumption — it only taps a sibling — so it is available on
   every platform.

   - Parameters:
     - other: The focusable element to move first responder to.
     - sourceLocation: Where to attribute a failure. Defaults to the caller's location.
   */
  public func commitByMovingFocus(
    to other: XCUIElement,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async {
    #expect(
      await other.wait(),
      "Sibling field for focus-commit never appeared",
      sourceLocation: sourceLocation
    )
    other.forceTap()
  }
}
