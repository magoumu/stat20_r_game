# finale_data.R: Story, quiz and enemy data for the final encounter.
# Keep the enemy columns compatible with combat.R.
finale_intro <- c(
  "You finally reach MS4000A. The doors slam shut behind you.",
  "The projector flickers: STATS 20 - FINAL EXAM OF SURVIVAL.",
  "A voice announces: Two opponents. One final exam. No escape."
)

bosses <- data.frame(
  name = c("Mighty Erik", "Superhuman Yoshua"),
  intro = c(
    "Mighty Erik, Yoshua's soldier, guards the podium with his enchanted shield.",
    "Superhuman Yoshua emerges from the shadows, ready to deliver the final exam."
  ),
  hp = c(65L, 75L),
  atk = c(13L, 18L),
  def = c(20L, 5L),
  spd = c(85L, 115L)
)

# A single optional pre-battle question is drawn from this bank.
# Each correct answer grants the same effect; a wrong answer has no penalty.
finale_quiz <- data.frame(
  question = c(
    "What does length(c(2, 4, 6)) return?",
    "Which function sets the random seed in R?",
    "Which expression selects the second element of a vector x?",
    "Which function repeats an expression to generate simulation results?"
  ),
  option_1 = c("2", "set.seed()", "x[1]", "mean()"),
  option_2 = c("3", "sample()", "x[3]", "replicate()"),
  option_3 = c("6", "rnorm()", "x[2]", "length()"),
  correct = c(2L, 1L, 3L, 2L),
  explanation = c(
    "length() counts elements, not their sum.",
    "set.seed() makes pseudorandom results reproducible.",
    "R uses one-based indexing.",
    "replicate() repeatedly evaluates an expression."
  )
)

# Same stat-change columns as the existing prep and campus effect tables.
finale_reward <- data.frame(
  name = "Final Exam Confidence",
  hp = 20L, max_hp = 0L, atk = 4L, def = 0L, spd = 0L, luck = 0L
)

finale_win <- c(
  "The enchanted shield shatters. The projector goes dark.",
  "The doors unlock, and the first light of dawn reaches the lecture hall.",
  "FINAL EXAM PASSED. You made it through the night!"
)
finale_loss <- c(
  "The lecture hall fades into darkness.",
  "The projector displays: FINAL EXAM FAILED.",
  "Your Halloween adventure ends in MS4000A."
)
