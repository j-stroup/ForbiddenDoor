# ANSI art for The South Ridge

Screens drawn as ANSI art live in this folder as `.ans` files. The game
shows them with `ShowArt` (in `AnsiArt.pas`). If a file is missing, the
game quietly falls back to its plain-text screen, so art can be added one
screen at a time.

`tavern.ans` is the working template: a frame, a title, a small picture,
a menu with its hotkeys built in, a status line, and a prompt.

## Drawing in Moebius

- **Canvas:** 80 columns wide. Keep each screen to **24 rows or fewer**;
  a 25th row can scroll the screen on some terminals.
- **Font:** the default IBM VGA (CP437) font. Any character from the
  Moebius character sets works, including blocks and box lines.
- **Colors:** the 16 standard colors are safe everywhere. Leave
  **iCE colors off**: bright backgrounds don't show on most Linux terminals.
- **Save as** `.ans` (ANSI). Moebius adds a SAUCE block with the title and
  author at the end; the game skips it.
- Open `tavern.ans` in Moebius to see how the template is built.

## @-codes: values the game fills in

Type these as ordinary text, in the colors you want the value drawn in:

| Code | Shows |
|---|---|
| `@NAME@` | The warrior's name |
| `@GOLD@` | Gold in hand |
| `@HP@` | HP, as `120/240` |
| `@CURSOR@` | Where the cursor waits afterwards (put it after "Your choice:") |

A screen can use its own codes too. The Tavern uses `@OWNER@` (the
proprietor line, blank if nobody owns it) and `@PIT@` (whether the
Fighting Pit is open).

**Width:** a code's full width, both `@` signs included, is the space the
value gets. Short values are padded with spaces and long ones are cut, so
nothing else on the screen moves. Add underscores to make room:
`@GOLD______@` is 12 columns. Names can be 30 characters, so give `@NAME@`
at least 30 (`@NAME________________________@`).

A code the game doesn't fill in is drawn as typed, which makes typos easy
to spot.

## Checking a screen

Build the viewer once, then open any art file with sample values:

```
fpc tools/ArtView.pas
tools/ArtView art/tavern.ans
```

On Windows use `tools\ArtView art\tavern.ans`. The viewer fills in NAME,
GOLD, HP, MP and LEVEL; screen-specific codes show as typed, so you can
see how wide they are.

## Putting a new screen in the game

The menu's hotkeys stay the same, so each screen needs only a few lines of
code. Using the Tavern as the example (`Tavern.pas`):

1. `ArtTavernMenu` sets the codes with `SetArtVar`, then calls
   `ShowArt('art/tavern.ans')`.
2. `TextTavernMenu` is the old plain-text menu, kept as the fallback.
3. `VisitTavern` calls `if not ArtTavernMenu(P) then TextTavernMenu(P);`
   and then reads the key exactly as before.

Copy that pattern for another building, and add `AnsiArt` to the unit's
`uses` line.

## On the server

The game looks for `art/` in the folder it runs from (the one holding
`PLAYER.DAT`), and then in the folder of the game program itself. Keeping
`art/` beside the `wyrm` program is simplest.
