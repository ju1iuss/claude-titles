# Claude Titles

Big titles on your Claude windows, so you always know which chat is which.

![Three Claude windows with the titles Edit, Meta Ads and Website](docs/windows.png)

Type `/titel Website blue` in Claude Code and the title sits on that window. It moves along with the window and stays when you switch chats.

## Install

You need a Mac with macOS 14 or newer and the Claude desktop app. Open Terminal and paste this:

```bash
git clone https://github.com/ju1iuss/claude-titles.git && cd claude-titles && ./install.command
```

It builds the app, starts it and asks whether to add the `/titel` command to Claude Code.

<details>
<summary>Something is missing?</summary>

- **"Command line tools are missing":** confirm the window from Apple, wait until it is done, then run `./install.command` again.
- **`/titel` is unknown:** open a new Claude Code session. If you skipped that step, type these two lines in Claude Code:
  ```
  /plugin marketplace add ju1iuss/claude-titles
  /plugin install titel@claude-titles
  ```
- **You don't use Claude Code:** click the tag in the menu bar and choose "Title for frontmost Claude window".

</details>

## Use

| Type this | What happens |
| --- | --- |
| `/titel Website` | sets a title |
| `/titel Edit red, Ads yellow` | two titles next to each other |
| `/titel hotblue` | changes the colour |
| `/titel 64px` | changes the size |
| `/titel off` | removes it |

Drag a title to move it. Click it to change text, colour and size.

**Colours:** red, yellow, blue, green, pink, orange, teal, purple, white, black. Put `hot` in front for the loud version (`hotpink`), or use a hex code (`#FF3B3B`).

## Good to know

- The app only reads where your Claude windows are. It does not record your screen and never goes online.
- "Start at login" is in the menu bar.
- To remove everything: quit it in the menu bar, delete `Claude Titles` from the Applications folder in your home folder, and run `/plugin uninstall titel@claude-titles` in Claude Code.

The command is `/titel` because "Titel" is German for title. Not made by Anthropic. [MIT license](LICENSE).
