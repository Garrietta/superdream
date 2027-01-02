// How large people are in the field. The game keeps them at 0.84 of their height, which leaves them small on a screen that
// shows many tiles above each other. What they bump into stays as it was, so doors and narrow paths still work.
public enum ReverieScale {
  /// The player's choice: 1 is the size that the game itself uses.
  nonisolated(unsafe) public static var people: Float = 1.4
}
