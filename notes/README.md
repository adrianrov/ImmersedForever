# Release notes, one file per change

Each pull request that changes something a player sees adds one file here instead of editing
`CHANGELOG.md` or `ImmersedForever/WhatsNew.lua`, so open pull requests don't conflict over them.
Name it after the change, component first: `signet-button-order.md`.

```
- **Signet: the buttons at the bottom keep one order.** The longer words, for the changelog.

## What's new
### Signet: buttons in one order
One or two sentences, shown under the line when it's picked in the game.
```

The top is one or more changelog lines, each starting with `- `. Everything from `## What's new` on is
for the page in the game, and can be left out; it can hold more than one `###`.

`scripts/bump.sh <version>` puts them all (in the order of their names) under the new version in both
places, then deletes the files. This README stays.
