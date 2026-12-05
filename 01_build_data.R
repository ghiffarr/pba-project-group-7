# 01_build_data.R
# Builds data/player_seasons.csv: one row per player per season,
# top five European leagues, 2015/16 to 2024/25.
# Source: transfermarkt-datasets (github.com/dcaribou/transfermarkt-datasets), CC0.
# Raw files go to data_raw/ (ignored by git). Run from the project folder.

library(tidyverse)

# Settings
first_season <- 2015   # 2015/16 season
last_season  <- 2024   # 2024/25 season. 2025/26 is excluded (Milestone 3): source
                       # valuations stop on 12 June 2026, so its Jan-Jul window is incomplete
min_minutes  <- 900    # keep players with at least 10 full games of league play

top5 <- tribble(
  ~competition_id, ~league,
  "GB1",           "Premier League",
  "ES1",           "La Liga",
  "IT1",           "Serie A",
  "L1",            "Bundesliga",
  "FR1",           "Ligue 1"
)

# download the raw tables (only if they are not in data_raw/ yet)
raw_dir  <- "data_raw"
base_url <- "https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/"
tables   <- c("players", "player_valuations", "appearances", "games")

dir.create(raw_dir, showWarnings = FALSE)
dir.create("data",  showWarnings = FALSE)
options(timeout = 900)

for (t in tables) {
  dest <- file.path(raw_dir, paste0(t, ".csv.gz"))
  if (!file.exists(dest)) {
    download.file(paste0(base_url, t, ".csv.gz"), dest, mode = "wb")
  }
}

players     <- read_csv(file.path(raw_dir, "players.csv.gz"),           show_col_types = FALSE)
valuations  <- read_csv(file.path(raw_dir, "player_valuations.csv.gz"), show_col_types = FALSE)
appearances <- read_csv(file.path(raw_dir, "appearances.csv.gz"),       show_col_types = FALSE)
games       <- read_csv(file.path(raw_dir, "games.csv.gz"),             show_col_types = FALSE)

# league games in the top five leagues
league_games <- games |>
  filter(competition_id %in% top5$competition_id,
         season >= first_season, season <= last_season) |>
  select(game_id, season, competition_id)

# each player's league performance per season
perf <- appearances |>
  select(game_id, player_id, goals, assists, minutes_played) |>
  inner_join(league_games, by = "game_id") |>
  group_by(player_id, season, competition_id) |>
  summarise(
    games   = n(),
    minutes = sum(minutes_played, na.rm = TRUE),
    goals   = sum(goals,          na.rm = TRUE),
    assists = sum(assists,        na.rm = TRUE),
    .groups = "drop"
  ) |>
  # some players move between two top-five leagues mid-season, so
  # we keep the league where they played the most minutes
  # (exact ties go to the first league code alphabetically)
  arrange(player_id, season, desc(minutes), competition_id) |>
  distinct(player_id, season, .keep_all = TRUE)

# end-of-season market value
# we use the last valuation recorded between 1 January and 31 July at the end of
# the season, so it reflects that season's performance.
# Example: valuations dated Jan-Jul 2024 belong to the 2023/24 season (= 2023).
end_values <- valuations |>
  mutate(date = as.Date(date)) |>
  filter(month(date) <= 7) |>
  mutate(season = year(date) - 1) |>
  arrange(player_id, season, desc(date)) |>
  distinct(player_id, season, .keep_all = TRUE) |>
  select(player_id, season, value_date = date, market_value_eur = market_value_in_eur)

# player characteristics
player_info <- players |>
  select(player_id,
         player_name = name,
         date_of_birth,
         position,
         sub_position) |>
  mutate(date_of_birth = as.Date(date_of_birth))

# combine it into one player-season table
player_seasons <- perf |>
  inner_join(end_values, by = c("player_id", "season")) |>
  left_join(player_info, by = "player_id") |>
  left_join(top5,        by = "competition_id") |>
  mutate(
    season_label   = paste0(season, "/", str_sub(season + 1, 3, 4)),
    age            = as.numeric(make_date(season + 1, 1, 1) - date_of_birth) / 365.25,
    premier_league = as.integer(league == "Premier League"),
    goals_per90    = goals   / minutes * 90,
    assists_per90  = assists / minutes * 90,
    value_m_eur    = market_value_eur / 1e6,
    log_value      = log(market_value_eur)
  ) |>
  filter(
    minutes >= min_minutes,
    market_value_eur > 0,
    !is.na(age),
    !is.na(position), position != "Missing"
  ) |>
  select(player_id, player_name, season, season_label, league, competition_id,
         premier_league, position, sub_position, age, games, minutes, goals,
         assists, goals_per90, assists_per90, market_value_eur, value_m_eur,
         log_value, value_date) |>
  arrange(season, league, desc(market_value_eur))

write_csv(player_seasons, "data/player_seasons.csv")

# data overview (should print 15945 rows, 4976 players, 2015/16 to 2024/25)
cat("\ndata overview\n")
cat("Rows (player-seasons):", nrow(player_seasons), "\n")
cat("Distinct players:     ", n_distinct(player_seasons$player_id), "\n")
cat("Seasons:              ", min(player_seasons$season_label), "to",
                              max(player_seasons$season_label), "\n")
print(count(player_seasons, league))
print(count(player_seasons, position))
