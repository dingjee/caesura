import Foundation

/// How long the radial reveal of a break takes.
///
/// The wave is the calmest transition of the app: a break arrives, it does
/// not pop up. The duration is the preference of the reader (Preferences ▸
/// Appearance ▸ Break reveal) and the default is deliberately longer than
/// the small feedback of the menu bar. The dismissal keeps the share of the
/// opening wave it always had (700 ms of 900 ms), so a slower wave also
/// leaves a little more slowly and a quick one still closes promptly.
///
/// A value outside the range of the slider is clamped when it is read — the
/// stored value is never rewritten, exactly like the other preferences whose
/// UI range is narrower than what an advanced JSON user may keep. A missing
/// key and an unsafe stored value fall back to the default (the storage
/// applies that rule; this is the second line of defence).
public enum BreakRevealTiming {
    /// The key of the setting.
    public static let settingKey = "breakRevealDuration"
    /// The default duration of the opening wave, in milliseconds.
    public static let defaultMillis: Int64 = 1600
    /// The shortest wave the preferences offer.
    public static let minimumMillis: Int64 = 300
    /// The longest wave the preferences offer.
    public static let maximumMillis: Int64 = 5000
    /// The step of the preferences slider.
    public static let stepMillis: Int64 = 100
    /// The share of the opening wave that the dismissal takes (700 ms of
    /// 900 ms — the durations the wave had before it became adjustable).
    public static let exitShare: Double = 700.0 / 900.0
    /// The shortest dismissal, in milliseconds: the small feedback of the
    /// app, so a very short wave never closes in a blink.
    public static let minimumExitMillis: Int64 = TransitionTokens.smallFeedbackMillis

    /// The duration of the opening wave of the settings: a missing or unsafe
    /// value falls back to the default, a value outside the range is clamped
    /// into it.
    public static func millis(settings: SettingsStore) -> Int64 {
        millis(raw: settings.getMillis(settingKey))
    }

    /// The duration of a raw value, clamped into the range of the slider.
    public static func millis(raw: Int64) -> Int64 {
        min(max(raw, minimumMillis), maximumMillis)
    }

    /// The duration of the dismissal of a wave that opens in `entry` millis.
    public static func exitMillis(forEntryMillis entry: Int64) -> Int64 {
        let opening = millis(raw: entry)
        return max(minimumExitMillis, Int64((Double(opening) * exitShare).rounded()))
    }

    /// The duration of the dismissal of the settings.
    public static func exitMillis(settings: SettingsStore) -> Int64 {
        exitMillis(forEntryMillis: millis(settings: settings))
    }
}
