# Join in

Everyone is welcome to build on this mod: pilots, testers, Lua and C++ people. You don't need to ask first.

## Ways to help

| You want to | Do this |
|---|---|
| Report a problem | [Open an issue](../../issues/new/choose) and pick **Something doesn't work** |
| Fly something untested | Pick a row marked **Not checked** in [What has been flown](docs/GUIDE.md#what-has-been-flown), and tell us how it went |
| Suggest a feature | Open an issue and pick **Idea or feature** |
| Build a feature or a fix | Send a pull request, as below |

## Send a change

1. For something big, open an issue first, so two people don't build the same thing.
2. Fork the repository and make a branch.
3. Make your change. [Development](docs/DEVELOPMENT.md) explains how the mod works, and how to build, test and try it in the jet.
4. Run the tests: `Build.cmd` on Windows, or the Linux steps on the same page.
5. Open a pull request. Say what changes for the pilot, and whether you flew it. Not flown is fine, if you say so.

One change per pull request is easiest to check.

## Rules

- **No Eagle Dynamics files**, and no files from other mods. Describe an edit to a stock file as a short snippet, as in
  [INSTALL.md](docs/INSTALL.md).
- **Nothing taken out of DCS's DLLs**: no code, function names or memory addresses. The mod only uses what DCS offers to cockpit scripts.
- **Say what is a guess.** If you don't know how the real jet does it, write that down.
- Your contribution is shared under the mod's [MIT licence](LICENSE).
