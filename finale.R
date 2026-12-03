# finale.R: Run the final scene, optional quiz, and simultaneous boss fight.
# Uses shared helpers from main.R and fight() from combat.R.

# Randomize one question and the order of its answer choices.
# Return the updated player list, preserving all existing inventory and stats.
run_finale_quiz <- function(player) {
  cat("\nA question appears on the projector. Answer it for a bonus?\n")
  choice <- ask_choice(c("Answer the question", "Skip the question"))
  if (choice == 2L) {
    return(player)
  }

  row <- sample(seq_len(nrow(finale_quiz)), 1L)
  question <- finale_quiz[row, ]
  options <- unlist(question[c("option_1", "option_2", "option_3")],
                    use.names = FALSE)
  order <- sample(seq_along(options))
  cat("\n", question$question, "\n", sep = "")
  picked <- ask_choice(options[order])

  if (order[picked] == question$correct) {
    before <- player
    player <- apply_effect(player, finale_reward)
    player$buffs <- c(player$buffs, finale_reward$name)
    cat("Correct! You gain Final Exam Confidence.\n")
    show_stat_change(before, player)
  } else {
    cat("Incorrect. No bonus, but you can still fight.\n")
  }
  cat(question$explanation, "\n")
  player
}

#Add a final chance for using items before the final-Junyi
run_final_preparation <- function(player) {
  cat("\n--- OUTSIDE MS4000A ---\n")
  cat("The hallway lights go out behind you, one by one.\n")
  cat("Under the door, the projector flickers. The clock inside ticks twice, then stops.\n")
  cat("You have a bad feeling about this. You stop to check your supplies.\n")
  show_status(player)

  consumables <- c(
    prep_perks$name[prep_perks$consumable],
    shop_items$name[shop_items$consumable]
  )

  if (!any(player$inventory %in% consumables)) {
    cat("There is nothing to use. You take a breath and reach for the door.\n")
    pause()
    return(player)
  }

  cat("You have time to use one item before you go in.\n")

  repeat {
    choice <- ask_choice(c("Use an item", "Save your supplies and go in"))

    if (choice == 2L) {
      cat("You zip up your bag and push open the door.\n")
      return(player)
    }

    result <- use_item(player)

    if (result$used) {
      cat("You put your bag away and push open the door.\n")
      return(result$player)
    }
  }
}
# Input: player returned by run_campus().
# Output: the existing fight() result, list(player = ..., outcome = ...).
run_finale <- function(player) {
  player <- run_final_preparation(player)  #Added line-Junyi
  cat("\n--- FINALE: THE FINAL EXAM OF SURVIVAL ---\n")
  for (line in finale_intro) {
    cat(line, "\n")
    pause()
  }

  player <- run_finale_quiz(player)
  show_status(player)

  for (i in seq_len(nrow(bosses))) {
    cat("\n", bosses$intro[i], "\n", sep = "")
    pause()
  }
  cat("Both bosses attack together. Choose your targets carefully!\n")
  result <- fight(player, bosses, can_flee = FALSE)

  if (result$outcome == "win") {
    cat("\n", paste(finale_win, collapse = "\n"), "\n", sep = "")
  } else {
    cat("\n", paste(finale_loss, collapse = "\n"), "\n", sep = "")
  }
  result
}
