### Finale: The Final Exam of Survival

The player enters MS4000A and confronts Mighty Erik, Yoshua's soldier, and Superhuman Yoshua in a simultaneous battle. Erik is slower and more defensive; Yoshua is faster and deals more damage. Before the fight, the player can answer one randomly selected R question. Answer options are shuffled. A correct answer grants Final Exam Confidence (+20 HP, capped at max_hp, and +4 ATK). A wrong answer or skipping the question does not reduce any stats.

| Boss | HP | ATK | DEF (%) | SPD |
|---|---:|---:|---:|---:|
| Mighty Erik | 65 | 13 | 20 | 85 |
| Superhuman Yoshua | 75 | 18 | 5 | 115 |

`finale_data.R` stores story text, the question bank, the reward, and boss stats. `finale.R` handles the quiz and scene, applies rewards through `apply_effect()`, and calls the existing `fight(player, bosses, can_flee = FALSE)` once. No changes to the shared combat engine or player fields are needed. The function returns the existing fight result with `player` and `outcome`.

The values are provisional and should be tested against the final prep and campus balance. The test script is optional and separate from gameplay. Run `source("test_finale.R")` in the project directory to check the quiz branches, both boss rows, and win/loss outcomes with mocks, then estimate win rates using the actual combat engine. The automated strategy attacks one boss at a time and does not use consumables. The R tests have not yet been executed in RStudio.
