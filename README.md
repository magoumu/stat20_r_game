
# Development Notes

**Authors**: Seongwoo Choi UID 706984104, Joy Rui Xi Lim UID 106984220, Junyi Li UID 506942191, Michael Mu 906648946

## Objective

We are creating a console text-based R mini game.

This game has three levels: prep, campus and finale. You are a UCLA student living on the hill. Use your “prep”
rounds in workouts and food, and purchase supplies in the residential area to gain powers, perks, and options. Then, you go to school only to find the campus flooded with monsters. Use your perks and powers to defeat the monsters and reach MS4000A, where you confront the Superhuman Yoshua and his soldier Mighty Erik.

## Game Structure

### Player Object

The player object has items, buffs and base player statistics.

The prep and combat phase updates player statistic.

The player statistic is composed of following **INTEGERS!!!**:
- hp (current): you die when your HP falls to 0 at any point in the game. Initialize in campus phase (=max_hp).
- max_hp: self-explanatory. Range 100-1000.
- spd (speed): determines how many rounds one get before the other one acts (same logic as the Honkai: Star Rail SPD system), as well as walk length to MS4000A.
- atk (attack): base damage you deal to an enemy. However, combat is random so it will be applied as median of a gaussian distribution.
- def (defense): looking at something like enemy_atk * (1-def%) = received damage.
- luck: LUCK determines flee success rate, crit rate, and modulates buff magnitude in type 2 event.
- money: most useful in prep phase as campus shops are rare.

HP and ATK are the key fight rounds, HP deduction is modulated by high DEF
SPD lets the player skip campus fights (see Campus Phase), LUCK determines flee success rate and the size of buffs and debuffs in type 2 events.

### Updating Player

Every stat change goes through `apply_effect(player, row, scale)` in `main.R`. `row` is one row of `prep_perks`, `campus_buffs`, or `shop_items`, and its `STAT_COLS` columns are added to the player, rounded to integers. Afterwards hp is kept between 0 and `max_hp`. `scale` is 1 (as written) except for choice-event effects and flee debuffs, where `luck_scale()` makes buffs bigger and debuffs smaller.

- Names go into `player$inventory` (items and perks) or `player$buffs` (campus buffs and debuffs).
- `show_status(player)` prints hp, atk, def, spd, luck, money, inventory, and buffs.

**Shops** (`run_shop()`, shared by prep locations and campus shops):

- Lists each item with its cost and description, plus "Leave". At most one purchase per visit.
- Too expensive: says so and asks again.
- `consumable = TRUE`: only added to the inventory. Its stats apply when it is used in a fight (`use_item()`), and then it is removed.
- `consumable = FALSE`: stats apply right away, and the change is printed.
- Cost-0 prep perks already owned are hidden. Paid items can be bought again.

### Prep (i.e., Hill) Phase

Texts & Numbers: Joy

Coding: Joy

The prep phase on the hill is a directory of locations + items. Therefore, we separate defined events (`prep_data.R`) from the prep actor file.

Prep Locations: BPlate, De Neve, BFit, CVS.

### Campus Phase

Texts & Numbers: TBD, TBD

Coding: Michael

The campus phase is a series of random events that pulls from a predefined event library (`campus_data.R`), with 3 modes. The weights are `EVENT_WEIGHTS` = 50/40/10, but the walk rules below change the actual shares. Measured over 10,000 simulated walks of 10 events:

| Type | Weight | Actual share (spd 100) |
| :--- | :---: | :---: |
| Hostile | 50% | 37% fights + 10% shortcuts |
| Choice | 40% | 38% |
| Shop | 10% | 15% |

1) Hostile (`combat.R`): fight() or flee() with round-based, random damage.
        - Win: + the monster's `reward_money` and one random buff, as written (not scaled by luck).
        - Flee: never kills, but gives one random debuff, made smaller by luck.
2) Choice events: each event has 2 buff and 2 debuff options. The player sees 2 (3 with the Fortune Cookie perk). **Exactly one shown option is a debuff**, so the perk raises the chance of a buff from 1/2 to 2/3. Options are shuffled and only their text is shown; the effect is revealed after the choice.
3) Shops: a vendor sells a random `SHOP_ITEMS_SHOWN` of `shop_items` through `run_shop()`.

**Walk length and SPD** (`run_campus()`):

- The walk is always `BASE_EVENTS` (now 10) events long, planned before the first event. The player's stats, the walk length, and an "Event i of n" header are printed.
- Every walk has at least one event of each type, and the first event is never a shop.
- SPD: one hostile event is skipped per `SHORTCUT_SPD` (100) of spd, rounded down. The skipped event prints a random `SHORTCUT_MESSAGES` line instead, and still counts as an event. The last fight is never skipped. SPD changes during the walk do not change the shortcuts.
- Monsters and choice events are dealt without repeats until each has come up once.
- Every intro line (walk, shortcut, monster, choice prompt, shop, finale) waits for Enter. Set `PAUSE_FOR_ENTER <- FALSE` in `main.R` to turn this off.

**NEEDS BALANCING:** A walk currently has about 3.8 choice events, which is a lot for a library of only 5 (they start repeating). Shops also come up more often than their 10% weight, because every walk must have one. Tune `BASE_EVENTS`, `EVENT_WEIGHTS`, and `SHORTCUT_SPD`, or add more `choice_events`.

### Finale is basically a large hostile fight where you fight two people at the same time

Texts & Numbers: TBD

Coding: TBD


### combat.R Behavior for all Fights

How a fight works:

- **Turn order.** Every fighter acts once every `10000 / spd` units of time, so a faster fighter sometimes acts twice in a row. On a tie the player goes first. The order is planned once when the fight starts. Enemies at 0 hp skip their turns.
- **Damage.** One hit is a draw from a normal distribution with median `atk` and standard deviation `DAMAGE_SD * atk`. The defender's `def` percent is then removed. A negative `def` (from a debuff) lets more damage through. A hit never does less than `MIN_DAMAGE`.
- **Crits.** A hit is a crit with chance `CRIT_CHANCE` plus LUCK, and is then multiplied by `CRIT_MULT`. Enemies have no LUCK, so they crit at the base chance.
- **Lucky and unlucky messages.** If the draw is in the lowest or highest 5% of its distribution (`LUCKY_TAIL`), the game prints a message from the player's side. The player's strong hit and an enemy's weak hit are "Lucky!". The reverse are "Unlucky."
- **Status check.** The hp of everyone in the fight is printed after every hit.
- **Several enemies.** `fight()` accepts several enemy rows. With more than one alive, the player picks a target.

What the player can do on their turn:

1. **Attack.** Ends the turn.
2. **Flee.** Works with chance `FLEE_CHANCE` plus LUCK. A failed attempt costs the turn. A successful one ends the fight, and `flee()` gives one random debuff, made smaller by LUCK. Fleeing never takes hp below 1.
3. **Use item.** Shows the inventory and lets the player use one consumable item. This does not end the turn, but only one item can be used per turn. Items cannot be used on an enemy's turn.

In the finale there is nowhere to flee: the game says so once and the Flee option is hidden. `run_finale()` does this by calling `fight(player, boss, can_flee = FALSE)`.

Changes to shared code in `main.R`:

- `ask_choice(options, show)` has a new optional argument. `show` is one TRUE or FALSE per option, and only the TRUE ones are printed. It returns the position in the full list, so the meaning of each number stays the same when an option is hidden. Calls without `show` work as before.
- `apply_effect()`, `luck_scale()`, and `luck_check()` are now written. They were stubs, and combat needs them.
- New setting `LUCK_STEP`: what one point of LUCK is worth. It is added to flee and crit chance, and it changes the size of buffs and debuffs.

#### NOTEWORTHY STUFF:

- A failed flee attempt costs the turn and nothing else. This was listed as a group decision.
- An item's effect is permanent, like every other stat change.
- A `spd` change during a fight (Energy Drink) restarts the turn order. The player finishes the turn they used the item in, then the order is planned again from the start with the current `spd` of both sides, and the new order is printed.

All of these numbers need to be balanced.

| Setting | File | Now | Meaning |
| :--- | :--- | :--- | :--- |
| `DAMAGE_SD` | `campus_data.R` | 0.2 | How much a hit varies, as a share of `atk` |
| `CRIT_MULT` | `campus_data.R` | 1.5 | How many times bigger a crit is |
| `MIN_DAMAGE` | `campus_data.R` | 1 | The least damage one hit can do |
| `LUCKY_TAIL` | `campus_data.R` | 0.05 | Share of hits at each end that get a message |
| `LUCK_STEP` | `main.R` | 0.05 | One LUCK point = 5 percentage points |

With the example numbers, the starting player always beats the Campus Zombie and always loses to both bosses together.

### Finale: The Final Exam of Survival

The player enters MS4000A and confronts Mighty Erik, Yoshua's soldier, and Superhuman Yoshua in a simultaneous battle. Erik is slower and more defensive; Yoshua is faster and deals more damage. Before the fight, the player can answer one randomly selected R question. Answer options are shuffled. A correct answer grants Final Exam Confidence (+20 HP, capped at max_hp, and +4 ATK). A wrong answer or skipping the question does not reduce any stats.

| Boss | HP | ATK | DEF (%) | SPD |
|---|---:|---:|---:|---:|
| Mighty Erik | 65 | 13 | 20 | 85 |
| Superhuman Yoshua | 75 | 18 | 5 | 115 |

`finale_data.R` stores story text, the question bank, the reward, and boss stats. `finale.R` handles the quiz and scene, applies rewards through `apply_effect()`, and calls the existing `fight(player, bosses, can_flee = FALSE)` once. No changes to the shared combat engine or player fields are needed. The function returns the existing fight result with `player` and `outcome`.

The values are provisional and should be tested against the final prep and campus balance. The test script is optional and separate from gameplay. Run `source("test_finale.R")` in the project directory to check the quiz branches, both boss rows, and win/loss outcomes with mocks, then estimate win rates using the actual combat engine. The automated strategy attacks one boss at a time and does not use consumables. The R tests have not yet been executed in RStudio.

## How to Pull This Off

### Use Git

Git is why you are viewing this here.

You need to know:

- Pull: get the folder from github or any git server really.
- Stage change: tell your git you changed these stuff.
- Commit: tell your git to save the current state of the folder. Only changed files will be updated. Previous versions are retained.
- Push: tell your git to upload the committed state to github.
- Merge: combine the changes you & your teammates made at a commit, locally.
- Branch: committing directly to main may conflict with others if they do not merge, so isolate your changes on a dedicated branch. For our purpose, if you only edited your files, this can be skipped, don't do that in your future workplace.
- GitHub Pull Request

Again, for our purpose, Branch and PR are for when you believe you made a significant modification to other people's code that affects previously validated functionality. Otherwise, just commit and push, it won't be a big problem. If you see a new commit by others, merge -> check for errors and bugs when your code interacts with theirs -> commit & push, or branch, or contact team.

To learn git, google or see https://git-scm.com/docs/gittutorial

**READ THESE NOTES:**

1. MAKE A SHORT NOTE WHAT YOU CHANGED IN YOUR COMMIT MESSAGE! REFER TO THE FIRST ONE.
1. Don't forget to stage changes before you commit.
2. Try not to destroy other people's files. You can always revert single files to the last commited state.
3. DO NOT EDIT `.gitignore` unless you have a clear purpose.
4. IT IS STRONGLY RECOMMENDED YOU EDIT THIS FILE AS YOU CODE/DESIGN TEXTS&NUMBERS. It will make everybody's life easier.
5. It is ok to commit & push incomplete changes, just make sure each commit accomplishes something and is not too redundant.

P.S., Michael Mu: I recommend Visual Studio Code recommend over RStudio.

### Splitting the storywriting and the coding

I think texts & numbers is a crucial, low code roles where you make sure the game is playable.

The team members taking charge of Texts & Numbers need to communicate to make sure the game is balanced and every event is plausible (by writing the descriptions of items, etc)

You would want the player to have enough HP, not too much even with buffs, to kill your opponent, and the fight also cannot be too easy (this can be accomplished by suggesting suitable defaults and attainable ranges for the player statistics, definign enemy statistics for coder's reference).

We develop prep and campus first. Texts & Numbers should be one person's job whilst coding another's. This way we can work in 2 teams of 2.

### Workflow for each phase:

**(PUT YOUR NAMES HERE & COMMIT & PUSH if you already have an idea what you want to do!!)**

|Phase|Texts & Numbers|Coder|
| :--- | :---: | ---: |
| Main| — |Junyi|
|prep|Joy|Joy|
|campus-combat|TBD|Michael|
|campus-other|TBD|Michael|
|finale|TBD|TBD|

While the coder wait on texts and numbers, they should start developing what can be developed, leave placeholder texts/numbers so they don't push everything at the last minute.

P.S., eventually, this development document can be easily converted into a report.
