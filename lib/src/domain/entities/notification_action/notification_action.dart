/// A tappable action button on a notification.
///
/// Actions ride the notification itself: the port presents them as
/// native buttons (or OS text inputs when [textInput] is true) and every
/// tap is reported through the interaction stream with the [id] as
/// `actionId`.
class NotificationAction {
  /// The action id delivered back on tap.
  final String id;

  /// The button label.
  final String title;

  /// Whether tapping the action opens the app (false = background).
  final bool opensApp;

  /// Whether the action presents the OS quick-reply text input instead
  /// of a plain button; the typed text rides the tap stream as
  /// `NotificationInteraction.text`.
  final bool textInput;

  /// Placeholder shown inside the OS text input (null = OS default).
  final String? placeholder;

  const NotificationAction({
    required this.id,
    required this.title,
    this.opensApp = true,
    this.textInput = false,
    this.placeholder,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationAction &&
          other.id == id &&
          other.title == title &&
          other.opensApp == opensApp &&
          other.textInput == textInput &&
          other.placeholder == placeholder;

  @override
  int get hashCode => Object.hash(id, title, opensApp, textInput, placeholder);
}
