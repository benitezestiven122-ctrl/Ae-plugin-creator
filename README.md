# After Effects plugin skills

Two skills for Claude Code that help to write and test native After Effects plugins in C++ on Windows.
They collect what cost time while building real effects and a dockable panel.

- **ae-plugin-feature**: how to lay out a new plugin, the order of work, the places to touch for a control or
  a look, the rules a picture must keep, how to make it faster, and the SDK mistakes that cost the most.
- **ae-plugin-test**: run scripts in an After Effects with no window, try a plugin and take it away again,
  compare frames, press buttons and panels from a script, see whether the open After Effects has the plugin
  that is on disk, and what is left to check on the screen.

They refer to each other, so install both.

## Install

Copy the two folders inside `skills` to one of these:

- `%USERPROFILE%\.claude\skills`, for all your projects
- `.claude\skills` in a project, for that one only

## Needs

Windows and After Effects. Tried in After Effects 2025 (25.x) with Windows PowerShell 5.1; the SDK notes
say what was checked and what comes from the documentation. The Adobe SDK is not included.

Not affiliated with Adobe.

## License

MIT, see [LICENSE](LICENSE).
