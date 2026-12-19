# Builds data/player_seasons.csv from transfermarkt-datasets (CC0).

library(tidyverse)

first_season <- 2015
last_season  <- 2024   # 2025/26 excluded: valuations stop on 12 June 2026
min_minutes  <- 900

top5 <- tribble(
  ~competition_id, ~league,
  "GB1",           "Premier League",
  "ES1",           "La Liga",
  "IT1",           "Serie A",
  "L1",            "Bundesliga",
  "FR1",           "Ligue 1"
)

# download raw tables if missing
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

league_games <- games |>
  filter(competition_id %in% top5$competition_id,
         season >= first_season, season <= last_season) |>
  select(game_id, season, competition_id)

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
  # mid-season movers keep the league where they played most
  arrange(player_id, season, desc(minutes), competition_id) |>
  distinct(player_id, season, .keep_all = TRUE)

# end-of-season value: last valuation from Jan-Jul (Jan-Jul 2024 -> 2023/24)
end_values <- valuations |>
  mutate(date = as.Date(date)) |>
  filter(month(date) <= 7) |>
  mutate(season = year(date) - 1) |>
  arrange(player_id, season, desc(date)) |>
  distinct(player_id, season, .keep_all = TRUE) |>
  select(player_id, season, value_date = date, market_value_eur = market_value_in_eur)

player_info <- players |>
  select(player_id,
         player_name = name,
         date_of_birth,
         position,
         sub_position) |>
  mutate(date_of_birth = as.Date(date_of_birth))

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

cat("\ndata overview\n")
cat("Rows (player-seasons):", nrow(player_seasons), "\n")
cat("Distinct players:     ", n_distinct(player_seasons$player_id), "\n")
cat("Seasons:              ", min(player_seasons$season_label), "to",
                              max(player_seasons$season_label), "\n")
print(count(player_seasons, league))
print(count(player_seasons, position))
