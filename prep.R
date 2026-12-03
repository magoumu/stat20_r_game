# prep.R: The prep phase on the Hill.
# Reads PREP_ROUNDS, prep_locations, and prep_perks from prep_data.R.
# Uses ask_choice(), show_status(), and run_shop() from main.R.

# prep.R: Run the whole prep phase.
# Input: player. Return: the updated player list.
run_prep <- function(player) {
  
  cat("\nWelcome to our text-based adventure game, UCLA Halloween Horror Night!\n")
  cat("\nYou are a UCLA student living in the dorm. However, your campus is flooded with monsters!\n")
  cat("\nCRAZYYYYYY... How can we survive in this case?\n")
  cat("\nLet us prepare to defeat the monsters! You will have 3 rounds to prepare.\n")
  cat("\nHere is your status before the prep rounds:\n")
  
  #show status
  show_status(player)
  
  cat("\nLet's start preparing! You start on the Hill.\n")
  
  #Repeat for player to prepare
  for (i in seq_len(PREP_ROUNDS)){
    cat("Prep round", i, "of", PREP_ROUNDS, "\n")
    choices <- c(prep_locations$location, "Head straight to campus.")
    choice <- ask_choice(choices)
    
    if(choice == length(choices)){
      break
    }
    
    location <- prep_locations$location[choice]
    
    player <- visit_location(player, location)
  }

  cat("Your preparation is complete. Time to head to campus! \n")

  player
}

# prep.R: Visit one prep location and offer its perks.
# Input: player. location = one value of prep_locations$location.
# Return: the updated player list.
visit_location <- function(player, location) {
  #Find the related description
  location_info <- prep_locations[prep_locations$location == location]
  
  #print the location
  cat(location_info$description)
  
  #Find items available at that location
  available_items <- prep_perks[prep_perks$location == location, ]
  cat(available_items)
  
  #Let the player shop
  player <- run_shop(player, available_items)
  player
  
  cat("\nYour current status:\n")
  show_status(player)
}
