# Adding weapons, armor, skills and creatures

A step-by-step guide for helping with The South Ridge. No programming or
GitHub experience needed. Do Parts 1 and 2 once; after that, every batch of
changes is Parts 3 to 7.

You will only ever edit **one file**: `GameTypes.pas`. Look for the comments
marked `BRYCE` in it. Leave everything else alone.

---

## Part 1: One-time setup

### 1.1 Make a GitHub account
1. Go to **https://github.com/signup** and create a free account.
2. Send Jeff your GitHub **username**.
3. Jeff will invite you to the project. You'll get an email from GitHub.
   Click **View invitation**, then **Accept invitation**.
   (No email? Go to https://github.com/j-stroup/ForbiddenDoor/invitations
   while signed in.)

### 1.2 Install GitHub Desktop
GitHub Desktop is a free app that handles Git for you with buttons instead
of typed commands. It includes Git, so there is nothing else to install.

1. Go to **https://desktop.github.com** and click **Download for Windows**.
2. Run the downloaded file. It installs and opens by itself.
3. Click **Sign in to GitHub.com**. Your browser opens; sign in and click
   **Authorize desktop**. Your browser may ask to open GitHub Desktop; allow it.
4. On the "Configure Git" screen, keep your name and email as shown and
   click **Finish**.

### 1.3 Download the project ("clone" it)
1. In GitHub Desktop, click **File → Clone repository...**
2. Click the **GitHub.com** tab and pick **j-stroup/ForbiddenDoor** from the list.
3. Leave **Local path** as it is. It will be something like
   `C:\Users\YourName\Documents\GitHub\ForbiddenDoor`.
4. Click **Clone**.

You now have your own copy of the game on your computer.

### 1.4 (Recommended) Install Free Pascal, to test your changes
This lets you check your changes work, and even play the game on your own
computer, before you send anything to Jeff.

1. Go to **https://www.freepascal.org/download.html**, choose
   **Windows** (the 32-bit "i386-win32" version), and download the
   **3.2.2** installer (`fpc-3.2.2.i386-win32.exe`).
2. Run it and click **Next** through every screen, keeping the defaults.
   It installs to `C:\FPC\3.2.2`.

---

## Part 2: Find your way around

- **GitHub Desktop** shows which "branch" you're on (top bar, middle),
  your changes (left side, **Changes** tab), and a button on the right of the
  top bar that changes between **Fetch origin**, **Pull origin**,
  **Publish branch** and **Push origin** depending on what's needed.
- To open the project folder: **Repository → Show in Explorer**.
- To open `GameTypes.pas` for editing: in that folder, right-click
  **GameTypes.pas → Open with → Notepad**. (Any plain text editor works.
  Never use Word.)

---

## Part 3: Start a batch of changes

Do this every time you sit down to make changes.

1. Open GitHub Desktop. Make sure **Current branch** (top bar) says **main**.
   If it doesn't, click it and choose **main**.
2. Click **Fetch origin**. If the button then says **Pull origin**, click
   it. This gets Jeff's latest version, so you're not editing an old copy.
3. Click **Current branch → New branch**. Name it after what you're adding,
   with your name first, for example `bryce/swamp-creatures`. Click
   **Create branch**.

A branch is your own scratch copy. Nothing you do on it affects the real
game until Jeff looks it over and accepts it.

---

## Part 4: Edit GameTypes.pas

Open `GameTypes.pas` in Notepad and press **Ctrl+F** to search for `BRYCE`.
Each `BRYCE` comment sits right above one of the four lists:

| List | What it holds | Size today |
|---|---|---|
| `SKILLS` | Spells and abilities | 13 |
| `WEAPONS` | Weapons sold at the Blacksmith | 15 |
| `ARMORS` | Armor sold at the Armorer | 12 |
| `MONSTERS` | Forest creatures | 24 |

### The four rules that matter

Almost every mistake comes from one of these.

**1. Change the number at the top of the list.**
Each list starts with a line like this:

```pascal
  WEAPONS: array[1..15] of TItem = (
```

The `15` is how many entries the list has. Adding one weapon means changing
it to `16`. Adding three creatures to a list of 24 means changing it to `27`.
If the number and the real count don't match, the game won't build.

**2. Commas go between entries, not after the last one.**
Every entry ends with a comma except the very last, which is followed by
`);` on the next line. When you add a new last entry, put a comma on the end
of the line that used to be last.

**3. Apostrophes are typed twice.**
Names sit between single quotes, so an apostrophe inside a name is written as
two single quotes: `'Worm Man''s Mace'` shows in the game as *Worm Man's Mace*.
That is two `'` characters, not one `"`.

**4. Respect the size limits.**

| Field | Limit |
|---|---|
| Weapon, armor or skill name | 25 characters |
| Creature name | 30 characters |
| `Cost` (weapons and armor) | up to 2,000,000,000 |
| Every other number | up to 32,767 |

Going over a limit doesn't stop the game from building; the name gets cut
short or the number silently turns into a wrong (even negative) value. The
check in Part 5 warns you about both.

The extra spaces that line entries up into neat columns are just for looks.
Use as many or as few as you like.

### Example: adding a weapon

The list ends like this today:

```pascal
  WEAPONS: array[1..15] of TItem = (
    (Name: 'Rusty Dagger';          StatBonus: 2;   Cost: 0),
    ...
    (Name: 'Abyssal Soulreaver';    StatBonus: 132; Cost: 23000),
    (Name: 'Blade of the First Sun';StatBonus: 160; Cost: 32000)
  );
```

After adding the *Ridgebreaker Maul*:

```pascal
  WEAPONS: array[1..16] of TItem = (
    (Name: 'Rusty Dagger';          StatBonus: 2;   Cost: 0),
    ...
    (Name: 'Abyssal Soulreaver';    StatBonus: 132; Cost: 23000),
    (Name: 'Blade of the First Sun';StatBonus: 160; Cost: 32000),
    (Name: 'Ridgebreaker Maul';     StatBonus: 190; Cost: 45000)
  );
```

Three things changed: `15` became `16`, a comma went on the end of the
*Blade of the First Sun* line, and the new line went in last.

### Weapons and armor: add new ones at the end

The shops sell items in list order, and a warrior can only buy something
further down the list than what they already own. So:

- Keep each list in order from weakest to strongest.
- **Add new items at the end** only, stronger and pricier than the current
  last one.
- Don't insert in the middle or reorder. The game remembers each warrior's
  gear by its position in the list, so shifting items would swap everyone's
  equipment. If a new item really belongs in the middle, ask Jeff first.
- Fixing a name, `StatBonus` or `Cost` of an existing item is fine.
- The first item in each list is the free starting gear. Leave it first.

`StatBonus` is attack for weapons and defense for armor.

### Creatures

```pascal
    (Name: 'Bog Witch of Ashtabula';  HP: 1010; Attack: 110; GoldReward: 1600; XPReward: 1490; MinLevel: 13; MaxLevel: 15),
```

- `MinLevel` and `MaxLevel` are the warrior levels that meet this creature.
  A level 14 warrior meets anything whose range covers 14.
- `NO_LEVEL_CAP` (no quotes) as `MaxLevel` means it never stops appearing.
- Ranges may overlap. That just adds variety.
- Creatures can go anywhere in the list; order doesn't matter here. Keeping
  them grouped under the `{ Tier ... }` comments makes the list easier to read.
- For fair numbers, look at the creatures already in that level range and
  stay close to them.

### Skills

```pascal
    (Name: 'Frost Lance';  MPCost: 12; Power: 34; MinLevel: 4; IsHeal: False; Calling: CL_NONE),
```

- `Power` is the damage for an attack, or the HP healed for a heal.
- `IsHeal` is `True` for a healing spell, `False` for an attack.
- `MinLevel` is the level a warrior must reach to use it.
- `Calling` says who can use it: `CL_NONE` (everyone), `CL_FIGHTER`,
  `CL_MAGE` or `CL_ROGUE`. No quotes.
- In a fight, a warrior picks from the skills they've unlocked with keys
  1 to 9, then A to Z. That allows up to 35 unlocked at once, so there's
  plenty of room, but keep each calling's total to 35 or fewer.
- Skills can go anywhere in the list. Keeping the shared ones first and
  each calling's own skills grouped under its `{ Fighter }`, `{ Mage }` or
  `{ Rogue }` comment makes the list easier to read.

### Don't change anything else

Only edit inside the four lists. Leave the `BRYCE` comments, the
`{ Tier ... }` comments and everything else in the file as they are.

Save with **Ctrl+S** when you're done.

---

## Part 5: Check your work (if you did step 1.4)

1. In GitHub Desktop, click **Repository → Open in Command Prompt**.
   A black window opens, already in the project folder.
2. Type this and press **Enter**:

   ```
   C:\FPC\3.2.2\bin\i386-win32\fpc.exe wyrm.pas
   ```

3. Read the result:
   - It ends with something like `6752 lines compiled` and no **Error**
     lines: it worked.
   - Lines with **Error** or **Fatal** list the file and the line number,
     for example `GameTypes.pas(212,5) Error: ...` means line 212. The usual
     causes are a missing comma, an extra comma, or the list size (rule 1).
     In Notepad, press **Ctrl+G** to jump to a line number.
   - A line with **Warning** that mentions `GameTypes.pas` and "longer than"
     or "range check" means a name or number is over its limit (rule 4).
     Fix those too.
   - One warning about a variable called `Top` is normal. Ignore it.
4. To play your version, type `wyrm` and press **Enter**. Make a new
   character and go find your creature or buy your new weapon. Quit the game
   from the town menu with **Q**.

Building and playing creates some extra files in the folder (`wyrm.exe`,
`PLAYER.DAT` and others). They are set to be ignored, so they won't be sent
to GitHub. Leave them.

---

## Part 6: Save your changes to GitHub

1. Go back to GitHub Desktop. The **Changes** tab should list only
   `GameTypes.pas`. Click it to see your changes: green lines are added,
   red lines removed. Make sure it's only what you meant to change.
2. At the bottom left, type a short **Summary** of what you did, for
   example `Add three swamp creatures for levels 10-14`.
3. Click **Commit to bryce/swamp-creatures** (it shows your branch name).
   This saves a snapshot on your computer.
4. Click **Publish branch** in the top bar. This uploads it to GitHub.
   (Later commits on the same branch use **Push origin** instead.)

---

## Part 7: Send it to Jeff

1. In GitHub Desktop, click **Create Pull Request** (or **Branch → Create
   pull request**). Your browser opens on GitHub.
2. Write a sentence or two about what you added, then click
   **Create pull request**.
3. That's it. Jeff will look it over, try it out, and merge it into the
   game. If he asks for a change, edit the file again, commit, and click
   **Push origin**. The pull request updates by itself.
4. When you're ready to start something new, go back to Part 3. Starting
   from a fresh, up-to-date `main` each time avoids tangles.
   
   You do not need to go through all of these steps for every item that you
   add. Typically, you really only need to go through these steps once you've 
   finished making your changes for the day.

---

## Oops: how to undo things

- **Messed up the file and haven't committed yet:** in GitHub Desktop,
  right-click `GameTypes.pas` in the **Changes** tab and choose
  **Discard changes...**. The file goes back to how it was.
- **Committed but haven't published or pushed:** click **Undo** at the
  bottom left, next to your last commit. Your edits come back, uncommitted.
- **Already pushed:** don't worry, Jeff reviews everything before it
  reaches the game. Just tell him in the pull request.
- **Anything confusing:** stop and ask Jeff. Nothing on your branch can
  break the real game.
