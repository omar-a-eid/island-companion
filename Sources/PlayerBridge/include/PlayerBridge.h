/// Prints one JSON line per change in what is playing, and performs what it reads from standard input:
/// `c <command>` for a MediaRemote command number, `s <seconds>` to move within the track.
/// Returns never: the process ends when standard input closes.
void player_bridge_run(void);
