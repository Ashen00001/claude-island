# Claude Island

Shows your running Claude Code sessions in the Mac's Dynamic Island, as a native Live Activity.

- **Working:** orange burst with a timer. Expanded, it shows what each session is doing right now.
- **Needs you:** yellow hand. The island pops open when a session is waiting on a question or approval.
- **Done:** green check when a session finishes. It clears once you've looked at Claude.

Only sessions the app has seen running are shown, so old chats waiting on something stay out of the way.

## Requirements

- macOS 27.3 or later on Apple silicon. It was built and tested on a MacBook Pro with a Dynamic Island.
- Xcode 27.3 to build. No Apple developer account is needed; the build is signed locally.
- Claude Code. Clicking the island opens the Claude desktop app.

## Install

```bash
scripts/build --install
```

This builds the app, copies it to `~/Applications` and opens it. To start it at login:

```bash
~/Applications/"Claude Island.app"/Contents/MacOS/ClaudeIsland --login-on
```

Use `--login-off` to undo that. If you dismiss the island, open the app again to bring it back.

## How it works

Claude Code writes a small status file per session in `~/.claude/sessions`. The app reads those once a second, plus the end of each running session's transcript for the activity line. Everything stays on your Mac: there are no hooks to install and the app makes no network requests.

Those files aren't a documented interface, so a Claude Code update could break this.

## Limits

- macOS only lets a frontmost app start a Live Activity. The app takes focus for up to a second when it has to start one, and waits for a pause in typing first.
- A prompt left waiting for 30 minutes drops off the island.
- It shows sessions on this Mac only.

## Development

```bash
scripts/verify
```

That builds the app and tests the session logic. Run the app binary with `--dump` to print what it sees, or `--demo` to cycle through every state with fake sessions.

Unofficial project, not affiliated with Anthropic. MIT licensed.
