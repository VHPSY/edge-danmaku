enum ShortcutValidator {
    static func wouldCollide(
        firstKeyCode: Int, firstModifiers: Int,
        secondKeyCode: Int, secondModifiers: Int
    ) -> Bool {
        firstKeyCode == secondKeyCode && firstModifiers == secondModifiers
    }
}
