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
