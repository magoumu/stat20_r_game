# UCLA Halloween Horror - STATS 20 Group 49
# Seongwoo Choi, Joy Rui Xi Lim, Junyi Li, and Michael Mu
# In RStudio, source this file and enter play_game() in the Console.

# ---- main.R ----
# main.R: Stat names shared by the player and the data tables.
# In prep_perks, campus_buffs, and shop_items these columns are changes
# that apply_effect() adds to the player.
# In monsters and bosses, hp, atk, def, and spd are the enemy's own stats.
# Every stat is a whole number (integer) at all times.
STAT_COLS <- c("hp", "max_hp", "atk", "def", "spd", "luck")

# main.R: What one point of LUCK is worth. It is added to the chance in
# luck_check() and to the size of an effect in luck_scale(): 0.05 means
# 5 percentage points more flee and crit chance, and buffs 5% bigger.
# A placeholder for Texts & Numbers to set.
LUCK_STEP <- 0.05

# main.R: Whether pause() waits for Enter after a scene-setting line, so the
# text does not all arrive at once. Set it to FALSE to skip every pause.
PAUSE_FOR_ENTER <- TRUE

# main.R: Wait until the player presses Enter. Outside an interactive
# session readline() returns at once, so Rscript runs are not held up.
# Return: nothing.
pause <- function() {
  if (PAUSE_FOR_ENTER) {
    readline("Press Enter to continue...")
  }
  invisible(NULL)
}

# main.R: Shared player state. Agree on new fields as a group.
# The starting numbers are placeholders for Texts & Numbers to set.
new_player <- function() {
  list(
    hp = 100L,                 # Current hp. run_campus() resets it to max_hp
    max_hp = 100L,             # Range 100 to 1000
    atk = 20L,                 # Median of the random damage of one hit
    def = 0L,                  # Percent of incoming damage blocked
    spd = 100L,                # Turn order in fights, length of the campus walk
    luck = 0L,                 # Flee success, crit rate, size of event effects
    money = 10L,               # Mostly for prep perks. Campus shops are rare
    inventory = character(0),  # Item and perk names
    buffs = character(0)       # Buff and debuff names
  )
}

# main.R: Show a numbered menu and return a valid choice.
# Input: options = every option of the menu. show = one TRUE or FALSE per
#        option. Only the TRUE ones are printed, numbered from 1.
# Return: the position of the chosen option in options, hidden ones counted.
#         So ask_choice(c("Attack", "Flee", "Use item"), c(TRUE, FALSE, TRUE))
#         prints "1. Attack" and "2. Use item" and returns 3 for "Use item".
ask_choice <- function(options, show = rep(TRUE, length(options))) {
  shown <- which(show)
  numbers <- seq_along(shown)
  cat(paste0(numbers, ". ", options[shown]), sep = "\n")

  repeat {
    answer <- trimws(readline("Choose a number: "))
    choice <- match(answer, as.character(numbers))

    if (!is.na(choice)) {
      return(shown[choice])
    }

    cat("Please enter one of the listed numbers.\n")
  }
}

# main.R: Print the player's current stats and money.
# Input: player. Return: nothing, it only prints.
show_status <- function(player) {
  # Empty lists print as "none" instead of a blank.
  list_or_none <- function(x) if (length(x) > 0L) paste(x, collapse = ", ") else "none"

  cat("\nHP ", player$hp, "/", player$max_hp,
      " | ATK ", player$atk, " | DEF ", player$def,
      " | SPD ", player$spd, " | LUCK ", player$luck,
      " | $", player$money, "\n", sep = "")
  cat("Inventory: ", list_or_none(player$inventory), "\n", sep = "")
  cat("Buffs: ", list_or_none(player$buffs), "\n", sep = "")

  invisible(NULL)
}

# main.R: Add one row of stat changes to the player.
# Input: player. effect = one row of prep_perks, campus_buffs, or shop_items.
#        scale = multiplier for the size of the change. 1 means as written
#        in the table. See luck_scale().
# Return: the updated player list.
apply_effect <- function(player, effect, scale = 1) {
  for (stat in STAT_COLS) {
    player[[stat]] <- player[[stat]] + as.integer(round(effect[[stat]] * scale))
  }
  player$hp <- min(max(player$hp, 0L), player$max_hp)

  player
}

# main.R: How much LUCK changes the size of a buff or debuff.
# Used for choice events (campus.R) and the flee debuff (combat.R).
# Input: player. type = "+" (buff) or "-" (debuff), as in campus_buffs$type.
# Return: one number to pass to apply_effect() as scale.
luck_scale <- function(player, type) {
  shift <- LUCK_STEP * player$luck
  if (type == "-") {
    shift <- -shift
  }

  max(0, 1 + shift)
}

# main.R: LUCK-based yes or no, shared by flee attempts and crits.
# Input: player. base_chance = chance of success (0 to 1) when luck is 0.
# Return: TRUE or FALSE.
luck_check <- function(player, base_chance) {
  chance <- min(1, max(0, base_chance + LUCK_STEP * player$luck))

  runif(1) < chance
}

# main.R: One shop visit, shared by prep locations and campus shop events.
# Input: player. items = rows of prep_perks or shop_items to put on sale.
# At most one purchase per call: return after a purchase or after Leave.
# Cost-0 prep perks are paid for with the prep round, so they must not repeat.
# Return: the updated player list.
run_shop <- function(player, items) {
  # Hide cost-0 perks the player already has. Everything else can be bought
  # again, for example a second First Aid Kit.
  owned_free <- items$cost == 0L & items$name %in% player$inventory
  options <- c(paste0(items$name, " ($", items$cost, "): ", items$description),
               "Leave")
  show <- c(!owned_free, TRUE)

  cat("You have $", player$money, ".\n", sep = "")

  repeat {
    choice <- ask_choice(options, show)
    if (choice == length(options)) {
      return(player)
    }

    item <- items[choice, ]
    if (item$cost > player$money) {
      cat("You cannot afford ", item$name, ". You have $", player$money,
          ".\n", sep = "")
      next
    }

    player$money <- player$money - item$cost
    player$inventory <- c(player$inventory, item$name)

    # Consumable rows are used later, in a fight, by use_item() in combat.R,
    # so their stats are not added now.
    if (item$consumable) {
      cat("You bought ", item$name, ". It is in your inventory.\n", sep = "")
    } else {
      before <- player
      player <- apply_effect(player, item)
      cat("You bought ", item$name, ".\n", sep = "")
      show_stat_change(before, player)
    }
    cat("You have $", player$money, " left.\n", sep = "")

    return(player)
  }
}

# main.R: Connect the phases and pass the updated player forward.
# run_campus() and run_finale() both return list(player = , outcome = ).
play_game <- function() {
  cat("UCLA Halloween Horror\n")
  player <- run_prep(new_player())

  result <- run_campus(player)

  if (result$outcome == "win") {
    result <- run_finale(result$player)
  }

  if (result$outcome == "win") {
    cat("\nYou survived UCLA Halloween Horror!\n")
  } else {
    cat("\nGame over.\n")
  }

  invisible(result)
}

# ---- prep_data.R ----
# prep_data.R: Level data for the prep phase. No functions in this file.
# prep.R reads these tables. Add or rebalance content here, not in prep.R.
# All rows below are EXAMPLE ROWS to show the columns. Replace them.

# MICHAEL's NOTE: If you want to store prep data in a different format, you can do that. Just make sure to change prep.R to read it correctly.

# How many prep actions the player gets before heading to campus.
PREP_ROUNDS <- 3L

# One row per place the player can visit on the Hill.
prep_locations <- data.frame(
  location    = c("Bruin Plate", "De Neve", "BFit", "CVS"),
  description = c(
    "Dining hall. Clean food that builds you up.",
    "Dining hall. Comfort food that toughens you up.",
    "Gym. Workouts that make you hit harder and move faster.",
    "Convenience store. Buy medicines that helps you to recover from attacks or snacks that builds you up."
  )
)

# One row per perk on offer.
# location must match a value in prep_locations$location.
# cost is paid from player$money. Use 0 for perks that only cost a prep round.
# The STAT_COLS columns are changes added to the player by apply_effect().
# Leave hp at 0 here: current hp is set to max_hp when the campus walk starts,
# so raise max_hp instead. def is a percent.
# A perk can also unlock something without changing stats: "Fortune Cookie"
# is the EXTRA_CHOICE_PERK named in campus_data.R.
prep_perks <- data.frame(
  name        = c("Protein Bowl", "Late Night Burger", "Fortune Cookie", "Leg Day", "Treadmill Sprint", "First Aid Kit", "Pain Relievers", "Energy Drink"),
  location    = c("Bruin Plate",  "De Neve",           "De Neve",        "BFit",    "BFit",             "CVS",           "CVS",             "CVS"),
  cost        = c(3L,             2L,                  4L,               0L,        0L,                  4L,              3L,               3L),
  # TRUE = used during a fight, see use_item() in
  # combat.R. FALSE = takes effect when bought.
  consumable  = c(FALSE,          FALSE,               FALSE,            FALSE,     FALSE,               TRUE,            TRUE,             TRUE),
  description = c(
    "A bigger health bar.",
    "Greasy armor.",
    "You will see one more option in campus choice events.",
    "Stronger hits.",
    "Faster feet.",
    "Basic medical supplies useful for injuries.",
    "Faster recovery from attack.",
    "A drink that boosts your energy."
  ),
  hp          = c(0L,             0L,                  0L,               0L,        0L,                   40L,            0L,               0L),
  max_hp      = c(20L,            0L,                  0L,               0L,        0L,                   0L,             0L,               0L),
  atk         = c(0L,             0L,                  0L,               8L,        0L,                   0L,             0L,               0L),
  def         = c(0L,             5L,                  0L,               0L,        0L,                   0L,            10L,               0L),
  spd         = c(0L,             0L,                  0L,               0L,        10L,                  0L,             0L,               10L),
  luck        = c(0L,             0L,                  0L,               0L,        0L,                   0L,             0L,               0L)
)

# Stop when this file is sourced if a perk names a location that is not
# in prep_locations.
stopifnot(prep_perks$location %in% prep_locations$location)

# ---- campus_data.R ----
# campus_data.R: Level data for the campus walk. No functions in this file.
# campus.R and combat.R read these. Add or rebalance content here, not there.
# All rows and numbers below are EXAMPLES to show the format. Replace them.

# How many events the walk has. Must be at least length(EVENT_TYPES), since
# every walk has one event of each type. See pick_event_type().
BASE_EVENTS <- 10L

# The three event types and how likely each one is. See pick_event_type().
EVENT_TYPES   <- c("hostile", "choice", "shop")
EVENT_WEIGHTS <- c(0.5,       0.4,      0.1)

# One hostile event is skipped for every SHORTCUT_SPD of the player's spd,
# but never the last one. A skipped event prints one of SHORTCUT_MESSAGES
# instead. See campus_shortcuts() and add_shortcuts().
SHORTCUT_SPD <- 100L
SHORTCUT_MESSAGES <- c(
  "You found a shortcut behind the Court of Sciences. Nothing in sight.",
  "A staff member in a golf cart offered you a ride past the monsters.",
  "You cut through the Life Sciences building while the hallway was empty.",
  "A Bruin Bus pulled up just in time. You rode past the danger.",
  "You moved so fast the monster on Bruin Walk never noticed you.",
  "You took the bridge over Westwood Plaza and avoided the crowd below."
)

# Chance that a flee attempt works, before LUCK. See fight() in combat.R.
FLEE_CHANCE <- 0.5

# Chance that a hit is a crit, before LUCK, and how many times bigger a crit
# is. See calc_damage() in combat.R.
CRIT_CHANCE <- 0.1
CRIT_MULT   <- 1.5

# How much one hit varies: the standard deviation of its normal distribution,
# as a share of the attacker's atk. 0.2 with atk 20 means most hits land
# between 13 and 27. See calc_damage() in combat.R.
DAMAGE_SD <- 0.2

# The least damage one hit can do, however high the defender's def is.
MIN_DAMAGE <- 1L

# A hit drawn from the lowest or the highest LUCKY_TAIL of its distribution
# gets an unlucky or lucky message. See report_hit() in combat.R.
LUCKY_TAIL <- 0.05

# How many options of a choice event the player normally sees, and the
# prep perk (a prep_perks$name) that shows one more. See event_choice().
CHOICES_SHOWN     <- 2L
EXTRA_CHOICE_PERK <- "Fortune Cookie"

# One row per monster. hp, atk, def, and spd are the monster's own stats.
# def is a percent of incoming damage blocked.
# One row of this table is passed to fight() as the enemy.
monsters <- data.frame(
  name         = c("Campus Zombie", "Bruin Walk Ghoul", "Joel Bruin"),
  intro        = c(
    "A zombie staggers out of Powell Library.",
    "A ghoul drifts through the flyer crowd on Bruin Walk.",
    "A fake mascot shape-shifted from the Bruin Bear Statue."
  ),
  hp           = c(40L, 60L,  80L),
  atk          = c(12L, 16L,  20L),
  def          = c(0L,  10L,  15L),
  spd          = c(90L, 110L, 120L),
  reward_money = c(3L,  5L,   10L)
)

# The buff and debuff table for campus events.
# type is "+" for a buff or "-" for a debuff. Won fights give a random buff,
# fleeing gives a random debuff, and choice events name their effects in
# choice_events.
# The STAT_COLS columns are changes added to the player by apply_effect().
# LUCK changes their size for choice events and fleeing. See luck_scale().
campus_buffs <- data.frame(
  name        = c("Adrenaline Rush", "Lucky Penny", "Twisted Ankle", "Midterm Dread", "Free Food", "Sudden Rain"),
  type        = c("+",               "+",           "-",             "-",             "+",         "-"),
  description = c(
    "Your heart is pounding. You hit harder.",
    "Heads up on Bruin Walk. Things go your way.",
    "You landed badly. You move slower.",
    "You remembered the midterm. Your guard drops.",
    "You got food. You have more energy.",
    "You didn't bring an umbrella. You need to move slower to avoid the puddles."
  ),
  hp          = c(0L,                0L,            0L,              0L,                5L,           0L),
  max_hp      = c(0L,                0L,            0L,              0L,                0L,           0L),
  atk         = c(4L,                0L,            0L,              0L,                2L,           0L),
  def         = c(0L,                0L,            0L,              -5L,               0L,           0L),
  spd         = c(0L,                0L,            -10L,            0L,                0L,           -5L),
  luck        = c(0L,                2L,            0L,              0L,                0L,           0L)
)

# One row per choice event. Each event has four options: two whose effect
# is a buff and two whose effect is a debuff. The player sees only some of
# them, see CHOICES_SHOWN. effect_1 is what option_1 does, and so on.
# Every effect must match a campus_buffs$name.
choice_events <- data.frame(
  prompt   = c(
    "A cloaked figure blocks Bruin Walk and holds out a flyer.",
    "The food truck line by Ackerman wraps around the building.",
    "Dark clouds roll over Royce Hall. A student drops a stack of textbooks.",
    "Something is howling at the bottom of the Janss Steps.",
    "A study group in Kerckhoff waves you over."
  ),
  option_1 = c(
    "Walk around them",
    "Grab a free sample",
    "Help them pick up the books",
    "Take the steps two at a time",
    "Join them for a minute"
  ),
  option_2 = c(
    "Ask what the club does",
    "Hop the planter to skip the line",
    "Ask what they are studying for",
    "Shout back at it",
    "Take the leftover pizza they offer"
  ),
  option_3 = c(
    "Sprint past",
    "Check your phone while you wait",
    "Keep walking, it probably won't rain",
    "Stop for a snack from your bag",
    "Call heads or tails on their coin flip"
  ),
  option_4 = c(
    "Take the flyer and read it",
    "Pick up the coin by the trash can",
    "Race the storm to the next building",
    "Stop to look at the view",
    "Slip out the side door"
  ),
  effect_1 = c("Lucky Penny",     "Free Food",     "Lucky Penny",     "Twisted Ankle",   "Midterm Dread"),
  effect_2 = c("Adrenaline Rush", "Twisted Ankle", "Midterm Dread",   "Adrenaline Rush", "Free Food"),
  effect_3 = c("Twisted Ankle",   "Midterm Dread", "Sudden Rain",     "Free Food",       "Lucky Penny"),
  effect_4 = c("Midterm Dread",   "Lucky Penny",   "Adrenaline Rush", "Sudden Rain",     "Sudden Rain")
)

# Stop when this file is sourced if an event names an effect that is not
# in campus_buffs. A typo here would otherwise break the player later.
stopifnot(choice_events$effect_1 %in% campus_buffs$name,
          choice_events$effect_2 %in% campus_buffs$name,
          choice_events$effect_3 %in% campus_buffs$name,
          choice_events$effect_4 %in% campus_buffs$name)

# event_choice() shows exactly one debuff and the rest buffs, so every
# event needs two buffs and two debuffs, in any order.
for (i in seq_len(nrow(choice_events))) {
  effects <- unlist(choice_events[i, paste0("effect_", 1:4)])
  types <- campus_buffs$type[match(effects, campus_buffs$name)]
  if (sum(types == "+") != 2L || sum(types == "-") != 2L) {
    stop("choice_events row ", i, " needs two buffs and two debuffs.")
  }
}
rm(i, effects, types)

# How many random shop_items rows one campus shop puts on sale. See
# event_shop().
SHOP_ITEMS_SHOWN <- 3L

# One row per item a campus shop can sell. cost is paid from player$money.
# The STAT_COLS columns are changes added to the player by apply_effect().
shop_items <- data.frame(
  name        = c("First Aid Kit", "Energy Drink", "Running Shoes", "Pain Reliever"),
  cost        = c(4L,              3L,             3L,              3L),
  # TRUE = kept in the inventory and used during a fight, see use_item() in
  # combat.R. FALSE = takes effect when bought.
  consumable  = c(TRUE,            TRUE,           FALSE,           TRUE),
  description = c(
    "Patch yourself up.",
    "Wings, briefly.",
    "Speed you up.",
    "Pain pain go away."
  ),
  hp          = c(40L,             0L,             0L,              0L),
  max_hp      = c(0L,              0L,             0L,              0L),
  atk         = c(0L,              0L,             0L,              0L),
  def         = c(0L,              0L,             0L,              10L),
  spd         = c(0L,              10L,            10L,             0L),
  luck        = c(0L,              0L,             0L,              0L)
)

# ---- finale_data.R ----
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

# ---- prep.R ----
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
  location_info <- prep_locations[prep_locations$location == location, ]
  
  #print the location
  cat(location_info$description)
  
  #Find items available at that location
  available_items <- prep_perks[prep_perks$location == location, ]
  
  #Let the player shop
  player <- run_shop(player, available_items)
 
  
  cat("\nYour current status:\n")
  show_status(player)
  player
}

# ---- combat.R ----
# combat.R: One hostile encounter: fight() or flee().
# Used by event_hostile() in campus.R and by run_finale().
# Uses ask_choice(), luck_check(), luck_scale(), apply_effect(), and STAT_COLS
# from main.R, and FLEE_CHANCE, CRIT_CHANCE, CRIT_MULT, DAMAGE_SD, MIN_DAMAGE,
# LUCKY_TAIL, and campus_buffs from campus_data.R.

# combat.R: Fight until one side drops or the player flees.
# Input: player. enemy = rows of monsters or bosses: one row for a campus
#        monster, several rows for enemies fought at the same time (finale).
#        Any list with name, hp, atk, def, and spd also works as one enemy.
#        can_flee = FALSE bans fleeing (the finale): the player is told once
#        that there is nowhere to flee and the Flee option is hidden.
# On each of their turns the player may also use one item. That does not
# use up the turn, see use_item(). Items cannot be used on an enemy's turn:
# the menu only appears on the player's turn.
# If an item changes the player's spd, the turn order starts over from the
# current spd of both sides as soon as that turn ends.
# Return: list(player = updated player, outcome = "win", "loss", or "fled").
#         "win" means every enemy row is at 0 hp.
#         On "loss" the returned player has hp 0.
#         On "fled" the caller applies flee() to the returned player.
#         "fled" never happens when can_flee is FALSE.
fight <- function(player, enemy, can_flee = TRUE) {
  # fighters[id + 1] is the name that goes with a turn_order() id.
  fighters <- c("You", enemy$name)
  enemy_max_hp <- enemy$hp

  cat("\nEncounter:", paste(enemy$name, collapse = " and "), "\n")
  cat("  You: atk ", player$atk, " | def ", player$def, " | spd ", player$spd,
      "\n", sep = "")
  for (i in seq_along(enemy$hp)) {
    cat("  ", enemy$name[i], ": atk ", enemy$atk[i], " | def ", enemy$def[i],
        " | spd ", enemy$spd[i], "\n", sep = "")
  }
  show_fight_hp(player, enemy, enemy_max_hp)
  if (!can_flee) {
    cat("There is nowhere to flee!\n")
  }

  # Plan the turns once. If the fight outlasts the plan, plan twice as many:
  # turn_order() always counts from the start of the fight, so the turns
  # already played stay the same.
  order <- turn_order(player$spd, enemy$spd, 50L)
  cat("Turn order:", paste(fighters[order[1:8] + 1L], collapse = " > "),
      "> ...\n")
  turn <- 0L
  planned_spd <- player$spd

  repeat {
    # If an item changed the player's spd, the turn they used it in has now
    # ended. Start the order over from the current spd of both sides.
    if (player$spd != planned_spd) {
      planned_spd <- player$spd
      order <- turn_order(player$spd, enemy$spd, 50L)
      turn <- 0L
      cat("\nYour spd is now ", player$spd, ". New turn order: ",
          paste(fighters[order[1:8] + 1L], collapse = " > "), " > ...\n",
          sep = "")
    }

    turn <- turn + 1L
    if (turn > length(order)) {
      order <- turn_order(player$spd, enemy$spd, 2L * length(order))
    }
    actor <- order[turn]

    if (actor == 0L) {
      # The player's turn: attack one enemy or try to run.
      cat("\nYour turn.\n")
      # Flee is hidden when it is banned, and Use item once an item has been
      # used this turn. Using an item comes back to this menu: the turn only
      # ends with Attack or Flee.
      item_used <- FALSE
      repeat {
        choice <- ask_choice(c("Attack", "Flee", "Use item"),
                             show = c(TRUE, can_flee, !item_used))
        if (choice != 3L) {
          break
        }

        result <- use_item(player)
        player <- result$player
        item_used <- result$used
        if (item_used) {
          show_fight_hp(player, enemy, enemy_max_hp)
        }
      }

      if (choice == 2L) {
        if (luck_check(player, FLEE_CHANCE)) {
          cat("You got away.\n")
          return(list(player = player, outcome = "fled"))
        }
        # GROUP DECISION: what a failed flee attempt costs. For now it costs
        # this turn and nothing else, so the enemies simply keep their turns.
        cat("You could not get away. You lose this turn.\n")
        next
      }

      alive <- which(enemy$hp > 0L)
      target <- alive[1]
      if (length(alive) > 1L) {
        cat("Who do you attack?\n")
        picked <- ask_choice(paste0(enemy$name[alive], " (", enemy$hp[alive],
                                    " hp)"))
        target <- alive[picked]
      }

      hit <- calc_damage(player$atk, enemy$def[target], player$luck)
      enemy$hp[target] <- max(0L, enemy$hp[target] - hit$damage)
      report_hit(hit, enemy$name[target], by_player = TRUE)
      show_fight_hp(player, enemy, enemy_max_hp)

      if (enemy$hp[target] == 0L) {
        cat(enemy$name[target], "is down.\n")
      }
      if (all(enemy$hp == 0L)) {
        cat("You defeated", paste(enemy$name, collapse = " and "), "\n")
        return(list(player = player, outcome = "win"))
      }
    } else {
      # An enemy's turn. An enemy at 0 hp has turns in the plan but skips them.
      if (enemy$hp[actor] == 0L) {
        next
      }

      # Enemies have no luck, so calc_damage() keeps its default of 0.
      hit <- calc_damage(enemy$atk[actor], player$def)
      player$hp <- max(0L, player$hp - hit$damage)
      cat("\n")
      report_hit(hit, enemy$name[actor], by_player = FALSE)
      show_fight_hp(player, enemy, enemy_max_hp)

      if (player$hp == 0L) {
        cat("You were defeated by", enemy$name[actor], "\n")
        return(list(player = player, outcome = "loss"))
      }
    }
  }
}

# combat.R: The price of a successful flee.
# The player never dies from fleeing but always gets one random debuff.
# Input: player who just fled. Return: the updated player list.
flee <- function(player) {
  debuffs <- campus_buffs[campus_buffs$type == "-", ]
  debuff <- debuffs[sample(nrow(debuffs), 1), ]

  before <- player
  player <- apply_effect(player, debuff, luck_scale(player, "-"))
  # Fleeing never kills, whatever the debuff does to hp.
  player$hp <- max(1L, player$hp)
  player$buffs <- c(player$buffs, debuff$name)

  cat("Fleeing cost you: ", debuff$name, ". ", debuff$description, "\n",
      sep = "")
  # Show what the debuff really changed. LUCK can shrink it, see luck_scale().
  show_stat_change(before, player)

  player
}

# combat.R: The "Use item" option of a fight. Shows the whole inventory and
# lets the player use one consumable item from it, or go back.
# An item is consumable if its row in prep_perks or shop_items says so.
# Using it applies its row with apply_effect() and removes it from the
# inventory. fight() only calls this on the player's turn, and restarts the
# turn order after that turn if the item changed spd.
# Input: player.
# Return: list(player = updated player, used = TRUE if an item was used).
use_item <- function(player) {
  inventory <- player$inventory
  cat("Inventory:",
      if (length(inventory) > 0L) paste(inventory, collapse = ", ") else "empty",
      "\n")

  # One table of every item in the game, to look the inventory names up in.
  cols <- c("name", "description", "consumable", STAT_COLS)
  items <- rbind(prep_perks[cols], shop_items[cols])
  rows <- match(inventory, items$name)
  usable <- !is.na(rows) & items$consumable[rows]

  if (!any(usable)) {
    cat("Nothing here can be used in a fight.\n")
    return(list(player = player, used = FALSE))
  }

  # Offer only the consumable entries, plus a way out.
  options <- c(paste0(inventory, ": ", items$description[rows]), "Back")
  picked <- ask_choice(options, show = c(usable, TRUE))
  if (picked == length(options)) {
    return(list(player = player, used = FALSE))
  }

  before <- player
  player <- apply_effect(player, items[rows[picked], ])
  player$inventory <- inventory[-picked]
  cat("You used ", inventory[picked], ".\n", sep = "")
  show_stat_change(before, player)

  list(player = player, used = TRUE)
}

# combat.R: Print which stats changed between two versions of the player,
# for example "  hp +40, spd -10". Prints nothing if none did.
# Input: before and after = the player list. Return: nothing.
show_stat_change <- function(before, after) {
  change <- unlist(after[STAT_COLS]) - unlist(before[STAT_COLS])
  changed <- change != 0
  if (any(changed)) {
    cat("  ", paste0(STAT_COLS[changed], " ", sprintf("%+d", change[changed]),
                     collapse = ", "), "\n", sep = "")
  }

  invisible(NULL)
}

# combat.R: Damage of one hit.
# The hit is drawn from a normal distribution whose median is atk and whose
# standard deviation is DAMAGE_SD * atk. The defender's def then blocks a
# percent of it.
# Input: atk of the attacker, def of the defender (a percent), and the
#        attacker's luck. Enemies have no luck, so leave it at 0 for them.
# Return: list(damage = whole number, never less than MIN_DAMAGE,
#              p      = cdf of the draw, between 0 and 1: the share of this
#                       attacker's hits that would have been weaker,
#              crit   = TRUE or FALSE).
calc_damage <- function(atk, def, luck = 0L) {
  z <- rnorm(1)                      # one standard normal draw
  p <- pnorm(z)                      # where that draw sits in the distribution
  roll <- atk * (1 + DAMAGE_SD * z)  # the same draw on the damage scale

  # A crit comes on top of the draw, so p still describes the draw alone.
  crit <- luck_check(list(luck = luck), CRIT_CHANCE)
  if (crit) {
    roll <- roll * CRIT_MULT
  }

  # A negative def (a debuff) lets more damage through. More than 100 would
  # turn a hit into healing, so it stops there.
  blocked <- min(def, 100) / 100
  damage <- max(MIN_DAMAGE, as.integer(round(roll * (1 - blocked))))

  list(damage = damage, p = p, crit = crit)
}

# combat.R: Who acts in each of the first n_turns turns of a fight, based on SPD.
# Honkai: Star Rail style. A fighter acts once every 10000 / spd units of
# time, so a faster one sometimes acts twice in a row. When two fighters act
# at the same time the player goes first, then the enemies in row order.
# It always counts from the start of the fight, so call it once per fight,
# not once per turn.
# Input: player_spd. enemy_spd = one spd per enemy row. n_turns.
# Return: whole-number vector of length n_turns. 0 means the player acts,
#         1 means the first enemy row acts, 2 the second, and so on.
turn_order <- function(player_spd, enemy_spd, n_turns) {
  # A spd of 0 or less would never act, so treat it as the slowest possible.
  spd <- pmax(c(player_spd, enemy_spd), 1L)
  ids <- c(0L, seq_along(enemy_spd))

  # The first n_turns action times of every fighter, one fighter after the
  # other. No fighter can need more than n_turns of them.
  times <- as.vector(outer(seq_len(n_turns), 10000 / spd))
  who <- rep(ids, each = n_turns)

  # Rounding keeps tiny decimal errors from deciding a tie the wrong way.
  who[order(round(times, 6), who)][seq_len(n_turns)]
}

# combat.R: Print one hit: the damage, a crit note, and a lucky or unlucky
# note when the draw landed in the lowest or highest LUCKY_TAIL of its
# distribution. Lucky and unlucky are from the player's side: the player's
# strong hit and an enemy's weak hit are both lucky.
# Input: hit = what calc_damage() returned. enemy_name = the enemy hit or
#        hitting. by_player = TRUE if the player dealt the hit.
# Return: nothing, it only prints.
report_hit <- function(hit, enemy_name, by_player) {
  if (by_player) {
    cat("You hit", enemy_name, "for", hit$damage, "damage.")
    whose <- "your"
  } else {
    cat(enemy_name, "hits you for", hit$damage, "damage.")
    whose <- paste0(enemy_name, "'s")
  }
  cat(if (hit$crit) " Critical hit!\n" else "\n")

  strong <- hit$p > 1 - LUCKY_TAIL
  weak <- hit$p < LUCKY_TAIL
  if (strong || weak) {
    cat(if (strong == by_player) "Lucky!" else "Unlucky.",
        "That was one of", whose, if (strong) "hardest" else "weakest",
        "hits.\n")
  }

  invisible(NULL)
}

# combat.R: Print the current hp of everyone in the fight on one line.
# Input: player. enemy = the enemy rows. enemy_max_hp = their hp when the
#        fight started. Return: nothing, it only prints.
show_fight_hp <- function(player, enemy, enemy_max_hp) {
  cat("  HP: You ", player$hp, "/", player$max_hp,
      paste0(" | ", enemy$name, " ", enemy$hp, "/", enemy_max_hp,
             collapse = ""),
      "\n", sep = "")

  invisible(NULL)
}

# ---- campus.R ----
# campus.R: The walk from the Hill to MS4000A, one random event at a time.
# Reads the settings and tables in campus_data.R.
# Uses fight() and flee() from combat.R and ask_choice(), apply_effect(),
# luck_scale(), and run_shop() from main.R.

# campus.R: Run the whole campus walk.
# Input: player after prep.
# Return: list(player = updated player, outcome = "win" or "loss").
#         "win" means the player reached MS4000A alive.
run_campus <- function(player) {
  # Current hp starts here, at whatever max_hp the prep phase built up.
  player$hp <- player$max_hp

  # The whole walk is planned here, before the first event. SPD changes
  # during the walk do not add or remove shortcuts.
  types <- pick_event_type(BASE_EVENTS)
  types <- add_shortcuts(types, campus_shortcuts(player))
  n_events <- length(types)

  show_status(player)
  cat("\nYou walk down from the Hill. Campus is crawling with monsters.\n")
  cat("MS4000A is ", n_events, " events away.\n", sep = "")
  pause()

  # Which monsters and choice_events row each event uses, dealt without
  # repeats.
  monster_rows <- draw_rows(nrow(monsters), sum(types == "hostile"))
  choice_rows <- draw_rows(nrow(choice_events), sum(types == "choice"))
  n_hostile <- 0L
  n_choice <- 0L

  for (i in seq_len(n_events)) {
    type <- types[i]
    cat("\n--- Event ", i, " of ", n_events, " ---\n", sep = "")

    if (type == "hostile") {
      n_hostile <- n_hostile + 1L
      player <- event_hostile(player, monsters[monster_rows[n_hostile], ])
    } else if (type == "choice") {
      n_choice <- n_choice + 1L
      player <- event_choice(player, choice_events[choice_rows[n_choice], ])
    } else if (type == "shop") {
      player <- event_shop(player)
    } else if (type == "shortcut") {
      event_shortcut()
    } else {
      stop("Unknown event type: ", type)
    }

    # Every event returns the player. A player at 0 hp ends the game.
    if (player$hp <= 0L) {
      return(list(player = player, outcome = "loss"))
    }
  }

  list(player = player, outcome = "win")
}

# campus.R: How many hostile events a fast player gets to skip.
# One per SHORTCUT_SPD of spd. add_shortcuts() may use fewer.
# Input: player. Return: a whole number, 0 or more.
campus_shortcuts <- function(player) {
  max(0L, player$spd %/% SHORTCUT_SPD)
}

# campus.R: Plan the type of every event of the walk.
# Each event is drawn from EVENT_TYPES with EVENT_WEIGHTS, and the plan is
# drawn again until it has at least one event of every type and does not
# start with a shop. So the weights hold, given those two rules.
# Input: n = number of events, at least length(EVENT_TYPES).
# Return: n values of EVENT_TYPES, in walk order.
pick_event_type <- function(n) {
  if (n < length(EVENT_TYPES)) {
    stop("A walk needs at least ", length(EVENT_TYPES), " events, one of each type.")
  }

  repeat {
    types <- sample(EVENT_TYPES, n, replace = TRUE, prob = EVENT_WEIGHTS)
    if (all(EVENT_TYPES %in% types) && types[1] != "shop") {
      return(types)
    }
  }
}

# campus.R: Turn up to n_skip random hostile events into shortcuts.
# The last hostile event is never skipped, so every walk has a fight.
# Input: types from pick_event_type(). n_skip from campus_shortcuts().
# Return: types, with some "hostile" changed to "shortcut".
add_shortcuts <- function(types, n_skip) {
  hostile_pos <- which(types == "hostile")
  n_skip <- min(n_skip, length(hostile_pos) - 1L)

  # Index hostile_pos instead of sample(hostile_pos, ...): sample() reads a
  # single number x as 1:x.
  skipped <- hostile_pos[sample(length(hostile_pos), n_skip)]
  types[skipped] <- "shortcut"

  types
}

# campus.R: Deal n row numbers from a table of n_rows rows, like cards from
# a shuffled deck: no row comes up twice until every row has come up once.
# If n is more than n_rows, the deck is shuffled again, and a row is never
# dealt twice in a row across the reshuffle.
# Input: n_rows = rows in the table. n = how many to deal.
# Return: n row numbers.
draw_rows <- function(n_rows, n) {
  rows <- integer(0)

  while (length(rows) < n) {
    deck <- sample(n_rows)
    # Move a repeat of the last dealt row from the top of the new deck to
    # the bottom. Not possible with one row, so that row just repeats.
    if (length(rows) > 0L && n_rows > 1L && deck[1] == rows[length(rows)]) {
      deck <- c(deck[-1], deck[1])
    }
    rows <- c(rows, deck)
  }

  rows[seq_len(n)]
}

# campus.R: A skipped hostile event. Prints one SHORTCUT_MESSAGES line.
# Return: nothing. A shortcut does not change the player.
event_shortcut <- function() {
  cat("\n", SHORTCUT_MESSAGES[sample(length(SHORTCUT_MESSAGES), 1)], "\n",
      sep = "")
  pause()
  invisible(NULL)
}

# campus.R: Event type 1, a monster blocks the way. Fight or flee.
# A win pays the monster's reward_money and one random buff, as written
# (LUCK does not scale it). Fleeing gives a debuff, see flee() in combat.R.
# A loss needs nothing here: run_campus() sees hp at 0.
# Input: player. enemy = one monsters row. run_campus() passes rows from
#        draw_rows() so monsters do not repeat. Left out, it is random.
# Return: the updated player list.
event_hostile <- function(player,
                          enemy = monsters[sample(nrow(monsters), 1), ]) {
  cat("\n", enemy$intro, "\n", sep = "")
  pause()
  result <- fight(player, enemy)
  player <- result$player

  if (result$outcome == "win") {
    player$money <- player$money + enemy$reward_money
    cat("You picked up $", enemy$reward_money, ". You have $", player$money,
        ".\n", sep = "")

    buffs <- campus_buffs[campus_buffs$type == "+", ]
    buff <- buffs[sample(nrow(buffs), 1), ]
    before <- player
    player <- apply_effect(player, buff)
    player$buffs <- c(player$buffs, buff$name)
    cat("Buff: ", buff$name, ". ", buff$description, "\n", sep = "")
    show_stat_change(before, player)
  } else if (result$outcome == "fled") {
    player <- flee(player)
  }

  player
}

# campus.R: Event type 2, a prompt with buff options and debuff options.
# The player sees CHOICES_SHOWN of the event's four options, or one more
# with EXTRA_CHOICE_PERK. Exactly one shown option is a debuff and the rest
# are buffs, so a third option raises the odds of a buff from 1/2 to 2/3.
# Options are shuffled and only their text is shown, so the player cannot
# tell which one is the debuff. The effect is revealed after the choice.
# Input: player. event = one choice_events row. run_campus() passes rows
#        from draw_rows() so events do not repeat. Left out, it is random.
# Return: the updated player list.
event_choice <- function(player,
                         event = choice_events[sample(nrow(choice_events), 1), ]) {
  cat("\n", event$prompt, "\n", sep = "")
  pause()

  n_shown <- CHOICES_SHOWN
  if (EXTRA_CHOICE_PERK %in% player$inventory) {
    n_shown <- n_shown + 1L
  }

  # The four options and their effects, in the order of the table.
  options <- unlist(event[paste0("option_", 1:4)], use.names = FALSE)
  effects <- unlist(event[paste0("effect_", 1:4)], use.names = FALSE)
  types <- campus_buffs$type[match(effects, campus_buffs$name)]

  # One debuff and n_shown - 1 buffs. sample_one() avoids the sample(x)
  # trap where a single number x means 1:x.
  sample_one <- function(x) x[sample(length(x), 1)]
  buff_pos <- which(types == "+")
  debuff_pos <- sample_one(which(types == "-"))
  n_buffs <- min(n_shown - 1L, length(buff_pos))
  buff_pos <- buff_pos[sample(length(buff_pos), n_buffs)]

  # Shuffle so the debuff is not always in the same place on the menu.
  shown <- c(buff_pos, debuff_pos)
  shown <- shown[sample(length(shown))]

  picked <- shown[ask_choice(options[shown])]
  effect <- campus_buffs[campus_buffs$name == effects[picked], ]

  before <- player
  player <- apply_effect(player, effect, luck_scale(player, effect$type))
  player$buffs <- c(player$buffs, effect$name)

  label <- if (effect$type == "+") "Buff" else "Debuff"
  cat(label, ": ", effect$name, ". ", effect$description, "\n", sep = "")
  # Show what the effect really changed. LUCK scales it, see luck_scale().
  show_stat_change(before, player)

  player
}

# campus.R: Event type 3, a rare shop appears.
# Input: player. Return: the updated player list.
event_shop <- function(player) {
  cat("\nA vendor has set up a stall on Bruin Walk, somehow still open for business.\n")
  pause()

  # A random SHOP_ITEMS_SHOWN of shop_items, in table order.
  n_items <- min(SHOP_ITEMS_SHOWN, nrow(shop_items))
  on_sale <- shop_items[sort(sample(nrow(shop_items), n_items)), ]

  run_shop(player, on_sale)
}

# ---- finale.R ----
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
