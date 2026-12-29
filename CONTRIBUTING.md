# Contributing

Thank you for helping. PC Monitor is made by one person in spare time, so an answer can take a while.

## The most useful things right now

1. **Try it on your PC, phone or tablet** and say what worked and what did not. Different hardware is what this beta needs most.
2. **Report a bug** with the [form](https://github.com/subhrajitm19/pc-monitor/issues/new/choose). One problem per issue.
3. **Suggest an idea** with the form. Say what you want to achieve, not only the button you want.

Security problems go through [SECURITY.md](SECURITY.md), never a public issue.

## Changing code

1. For anything larger than a small fix, open an issue first, so that nobody works for nothing.
2. Fork the repository and make a branch from `main`.
3. Read [Development](docs/DEVELOPMENT.md) for the layout, build and tests, and [Design](docs/DESIGN.md) for the rules of the screens.
4. Run the tests for what you changed. Say in the pull request what you ran, and on which real devices you tried it.
5. Keep a pull request to one subject.

## House rules

- Shared files live in `app/`. `build_ui.py` copies parts into `pc-helper/web.html`, so do not edit those parts there.
- The helper must run in Windows PowerShell 5.1, not only in PowerShell 7.
- No accounts, tracking or servers of our own.
- Anything new that a phone can do to the PC needs a switch on the PC.
- Words on screen are short and plain, and say what the person can do.
- Never commit a signing key, password or a real person's readings.
- Do not write that something works on a device where nobody has tried it.

By contributing you agree that your work is released under the [MIT license](LICENSE), and to follow the [code of conduct](CODE_OF_CONDUCT.md).
