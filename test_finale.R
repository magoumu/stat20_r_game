# Optional test script: run from the shared project folder after replacing
# finale.R and finale_data.R. Do not source it from main.R.
source("main.R")

# Test quiz branches and fight integration with temporary mock helpers.
test_finale <- function() {
  old_choice <- ask_choice
  old_fight <- fight
  old_pause <- PAUSE_FOR_ENTER
  on.exit({
    assign("ask_choice", old_choice, envir = .GlobalEnv)
    assign("fight", old_fight, envir = .GlobalEnv)
    assign("PAUSE_FOR_ENTER", old_pause, envir = .GlobalEnv)
  })
  assign("PAUSE_FOR_ENTER", FALSE, envir = .GlobalEnv)
  p <- new_player()
  p$hp <- 70L
  p$inventory <- "First Aid Kit"
  assign("ask_choice", function(options, ...) 2L, envir = .GlobalEnv)
  stopifnot(identical(run_finale_quiz(p), p))

  # Recover the shuffled answer using the same seed and sampling sequence.
  set.seed(20)
  q <- sample(seq_len(nrow(finale_quiz)), 1L)
  shuffled <- sample(seq_len(3L))
  correct <- match(finale_quiz$correct[q], shuffled)
  make_choice <- function(answer) {
    n <- 0L
    function(options, ...) {
      n <<- n + 1L
      if (n == 1L) 1L else answer
    }
  }
  assign("ask_choice", make_choice(correct), envir = .GlobalEnv)
  set.seed(20)
  bonus <- run_finale_quiz(p)
  stopifnot(bonus$hp == 90L, bonus$atk == p$atk + 4L,
            identical(bonus$inventory, p$inventory),
            finale_reward$name %in% bonus$buffs)
  assign("ask_choice", make_choice(which(seq_len(3L) != correct)[1L]),
         envir = .GlobalEnv)
  set.seed(20)
  stopifnot(identical(run_finale_quiz(p), p))

  # Verify both enemies are passed in one call and fleeing is disabled.
  assign("ask_choice", function(options, ...) 2L, envir = .GlobalEnv)
  for (outcome in c("win", "loss")) {
    mock <- function(player, enemy, can_flee = TRUE) {
      stopifnot(nrow(enemy) == 2L, identical(enemy, bosses), !can_flee)
      if (outcome == "loss") player$hp <- 0L
      list(player = player, outcome = outcome)
    }
    assign("fight", mock, envir = .GlobalEnv)
    result <- run_finale(p)
    stopifnot(result$outcome == outcome)
  }
  cat("\nAll finale integration checks passed.\n")
}
test_finale()

# Monte Carlo using the real combat engine, with automated attack choices.
# No consumables; focus on one boss at a time. Set n lower for a quick check.
simulate_finale <- function(player, n = 500L, yoshua_first = TRUE) {
  old_choice <- ask_choice
  on.exit(assign("ask_choice", old_choice, envir = .GlobalEnv))
  automated_choice <- function(options, ...) {
    if (identical(options[1L], "Attack")) return(1L)
    if (yoshua_first) return(length(options))
    1L
  }
  assign("ask_choice", automated_choice, envir = .GlobalEnv)
  wins <- replicate(n, {
    capture.output(result <- fight(player, bosses, can_flee = FALSE))
    result$outcome == "win"
  })
  mean(wins)
}
set.seed(20)
p <- new_player()
p$max_hp <- 120L
p$hp <- 100L
p$atk <- 32L
p$def <- 10L
p$spd <- 110L
p$luck <- 2L
print(c(erik_first = simulate_finale(p, yoshua_first = FALSE),
        yoshua_first = simulate_finale(p),
        yoshua_first_with_bonus = simulate_finale(apply_effect(p, finale_reward))))
