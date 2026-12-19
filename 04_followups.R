# Final report follow-up analyses. Needs data_raw/ from 01_build_data.R.

library(tidyverse)
library(sandwich)
library(lmtest)
library(fixest)
library(quantreg)

dir.create("output", showWarnings = FALSE)
teal <- "#087F8C"; grey <- "#8094A5"
pct  <- \(x) 100 * (exp(x) - 1)

# same rules as 01_build_data.R, so robustness checks can change them
top5 <- tribble(~competition_id, ~league,
  "GB1", "Premier League", "ES1", "La Liga", "IT1", "Serie A",
  "L1",  "Bundesliga",     "FR1", "Ligue 1")
raw <- \(t) read_csv(file.path("data_raw", paste0(t, ".csv.gz")), show_col_types = FALSE)
players <- raw("players"); valuations <- raw("player_valuations")
appearances <- raw("appearances"); games <- raw("games")

build <- function(first_season = 2015, last_season = 2024, min_minutes = 900) {
  league_games <- games |>
    filter(competition_id %in% top5$competition_id,
           season >= first_season, season <= last_season) |>
    select(game_id, season, competition_id)
  perf <- appearances |>
    select(game_id, player_id, goals, assists, minutes_played) |>
    inner_join(league_games, by = "game_id") |>
    group_by(player_id, season, competition_id) |>
    summarise(games = n(), minutes = sum(minutes_played, na.rm = TRUE),
              goals = sum(goals, na.rm = TRUE), assists = sum(assists, na.rm = TRUE),
              .groups = "drop") |>
    arrange(player_id, season, desc(minutes), competition_id) |>
    distinct(player_id, season, .keep_all = TRUE)
  end_values <- valuations |>
    mutate(date = as.Date(date)) |>
    filter(month(date) <= 7) |>
    mutate(season = year(date) - 1) |>
    arrange(player_id, season, desc(date)) |>
    distinct(player_id, season, .keep_all = TRUE) |>
    select(player_id, season, market_value_eur = market_value_in_eur)
  info <- players |>
    select(player_id, date_of_birth, position, sub_position) |>
    mutate(date_of_birth = as.Date(date_of_birth))
  perf |>
    inner_join(end_values, by = c("player_id", "season")) |>
    left_join(info, by = "player_id") |>
    left_join(top5, by = "competition_id") |>
    mutate(age = as.numeric(make_date(season + 1, 1, 1) - date_of_birth) / 365.25,
           premier_league = as.integer(league == "Premier League"),
           goals_per90 = goals / minutes * 90, assists_per90 = assists / minutes * 90,
           value_m_eur = market_value_eur / 1e6, log_value = log(market_value_eur),
           minutes_k = minutes / 1000) |>
    filter(minutes >= min_minutes, market_value_eur > 0, !is.na(age),
           !is.na(position), position != "Missing")
}

ps <- build()
stopifnot(nrow(ps) == 15945)

controls <- "age + I(age^2) + position + minutes_k + goals_per90 + assists_per90 + factor(season)"
f_main   <- as.formula(paste("log_value ~ premier_league +", controls))

# Premier League coefficient with a player-clustered 95% CI
fit_pl <- function(data, formula, label, term = "premier_league") {
  model <- lm(formula, data = data)
  V  <- vcovCL(model, cluster = data$player_id)
  b  <- coef(model)[[term]]; se <- sqrt(V[term, term])
  tibble(check = label, estimate = b, se = se, ci_low = b - 1.96 * se,
         ci_high = b + 1.96 * se, n = nobs(model))
}

# 1. Descriptives (Table 1) and outcome over time (Figure 3)
desc <- ps |>
  mutate(group = if_else(premier_league == 1, "Premier League", "Other four leagues")) |>
  group_by(group) |>
  summarise(player_seasons = n(), players = n_distinct(player_id),
            median_value_m = median(value_m_eur), mean_value_m = mean(value_m_eur),
            mean_age = mean(age), mean_minutes = mean(minutes),
            goals_per90 = mean(goals_per90), assists_per90 = mean(assists_per90),
            share_attack = mean(position == "Attack"), share_defender = mean(position == "Defender"),
            share_midfield = mean(position == "Midfield"), share_goalkeeper = mean(position == "Goalkeeper"))
write_csv(desc, "output/table1_descriptives.csv")

trend <- ps |>
  mutate(group = if_else(premier_league == 1, "Premier League", "Other four leagues pooled")) |>
  group_by(season, group) |>
  summarise(median_value = median(value_m_eur), .groups = "drop")
write_csv(trend, "output/figure3_data.csv")

fig3 <- ggplot(trend, aes(season, median_value, colour = group)) +
  geom_line(linewidth = 1) + geom_point(size = 2) +
  scale_colour_manual(values = c(`Premier League` = teal, `Other four leagues pooled` = grey)) +
  scale_x_continuous(breaks = 2015:2024, labels = paste0(2015:2024, "/", 16:25)) +
  labs(title = "Figure 3. Median market value by season",
       x = NULL, y = "Median market value (EUR millions)", colour = NULL,
       caption = "Player-seasons with 900+ league minutes. Source: transfermarkt-datasets (CC0).") +
  theme_minimal(base_size = 11) + theme(legend.position = "top", panel.grid.minor = element_blank())
ggsave("output/figure3_median_trend.png", fig3, width = 8, height = 4.5, dpi = 200)

# 2. Inference and diagnostics (Table 3, Figure A1)
m4 <- lm(f_main, data = ps)
b  <- coef(m4)[["premier_league"]]
se_types <- tibble(
  standard_error = c("Conventional (assumes independent, equal-variance errors)",
                     "Heteroskedasticity-robust (HC2)",
                     "Clustered by player"),
  se = c(sqrt(vcov(m4)["premier_league", "premier_league"]),
         sqrt(vcovHC(m4, type = "HC2")["premier_league", "premier_league"]),
         sqrt(vcovCL(m4, cluster = ps$player_id)["premier_league", "premier_league"]))) |>
  mutate(estimate = b, t = b / se, p_value = 2 * pt(-abs(t), df = df.residual(m4)),
         pct = pct(b), pct_low = pct(b - 1.96 * se), pct_high = pct(b + 1.96 * se))
bp <- bptest(m4)

# permutation test on the raw gap
set.seed(2026)
obs_diff  <- with(ps, mean(log_value[premier_league == 1]) - mean(log_value[premier_league == 0]))
perm_diff <- replicate(1000, {
  s <- sample(ps$premier_league)
  mean(ps$log_value[s == 1]) - mean(ps$log_value[s == 0])
})
inference <- list(se_types = se_types,
                  breusch_pagan = tibble(statistic = unname(bp$statistic), df = unname(bp$parameter),
                                         p_value = bp$p.value),
                  permutation = tibble(observed_diff = obs_diff, max_abs_permuted = max(abs(perm_diff)),
                                       p_value = mean(abs(perm_diff) >= abs(obs_diff))))
write_csv(se_types, "output/table3_standard_errors.csv")
write_csv(bind_cols(inference$breusch_pagan |> rename_with(~ paste0("bp_", .x)),
                    inference$permutation |> rename_with(~ paste0("perm_", .x))),
          "output/table3_tests.csv")

figA1 <- tibble(fitted = fitted(m4), residual = resid(m4)) |>
  ggplot(aes(fitted, residual)) +
  geom_point(alpha = 0.08, size = 0.6) +
  geom_hline(yintercept = 0, colour = teal) +
  geom_smooth(method = "gam", formula = y ~ s(x, bs = "cs"), se = FALSE, colour = "black", linewidth = 0.6) +
  labs(title = "Figure A1. Residuals versus fitted values, headline model",
       x = "Fitted log market value", y = "Residual") +
  theme_minimal(base_size = 11)
ggsave("output/figureA1_residuals.png", figA1, width = 7, height = 4.5, dpi = 200)

# 3. Robustness (Table 5, Figure A2)
rob <- bind_rows(
  fit_pl(ps, f_main, "Baseline (Table 2, column 4)"),
  fit_pl(build(min_minutes = 450),  f_main, "At least 450 minutes"),
  fit_pl(build(min_minutes = 1800), f_main, "At least 1,800 minutes"),
  fit_pl(build(last_season = 2025), f_main, "Add 2025/26 season"),
  fit_pl(filter(ps, !is.na(sub_position)), update(f_main, . ~ . - position + sub_position),
         "Detailed positions (13 roles)")
)

# quantile regressions
qr <- map_dfr(c(0.25, 0.5, 0.75, 0.9), \(tau) {
  s <- summary(rq(f_main, tau = tau, data = ps, method = "fn"), se = "nid")$coefficients
  tibble(check = paste0("Quantile regression, ", 100 * tau, "th percentile"),
         estimate = s["premier_league", 1], se = s["premier_league", 2],
         ci_low = estimate - 1.96 * se, ci_high = estimate + 1.96 * se, n = nrow(ps))
})

# each league separately
ps   <- ps |> mutate(league_f = relevel(factor(league), ref = "Premier League"))
m_lg <- lm(as.formula(paste("log_value ~ league_f +", controls)), data = ps)
V_lg <- vcovCL(m_lg, cluster = ps$player_id)
leagues <- map_dfr(c("Bundesliga", "La Liga", "Ligue 1", "Serie A"), \(L) {
  term <- paste0("league_f", L)
  tibble(check = paste("Premier League vs.", L), estimate = -coef(m_lg)[[term]],
         se = sqrt(V_lg[term, term])) |>
    mutate(ci_low = estimate - 1.96 * se, ci_high = estimate + 1.96 * se, n = nobs(m_lg))
})

# 4. The same player inside and outside the Premier League (Table 4)
fe <- feols(log_value ~ premier_league + age + I(age^2) + minutes_k + goals_per90 +
              assists_per90 | player_id + season, data = ps, cluster = ~player_id)
movers <- ps |> group_by(player_id) |>
  summarise(both = any(premier_league == 1) & any(premier_league == 0)) |> filter(both)
fe_row <- tibble(check = "Same player: player fixed effects",
                 estimate = coef(fe)[["premier_league"]], se = se(fe)[["premier_league"]]) |>
  mutate(ci_low = estimate - 1.96 * se, ci_high = estimate + 1.96 * se, n = nobs(fe))

robustness <- bind_rows(rob, qr, leagues, fe_row) |>
  mutate(pct = pct(estimate), pct_low = pct(ci_low), pct_high = pct(ci_high))
write_csv(robustness, "output/table5_robustness.csv")

# season-to-season change for movers and stayers
moves <- ps |>
  arrange(player_id, season) |>
  group_by(player_id) |>
  mutate(prev_pl = lag(premier_league), prev_value = lag(log_value), prev_season = lag(season)) |>
  ungroup() |>
  filter(season - prev_season == 1) |>
  mutate(move = case_when(prev_pl == 0 & premier_league == 1 ~ "Moved into the Premier League",
                          prev_pl == 1 & premier_league == 0 ~ "Moved out of the Premier League",
                          prev_pl == 0 & premier_league == 0 ~ "Stayed outside the Premier League",
                          TRUE ~ "Stayed in the Premier League")) |>
  group_by(move) |>
  summarise(n = n(), mean_change_log = mean(log_value - prev_value),
            median_change_log = median(log_value - prev_value)) |>
  mutate(mean_change_pct = pct(mean_change_log))
write_csv(moves, "output/table4_movers.csv")

# Figure A2
fig5_data <- robustness |>
  mutate(group = case_when(str_detect(check, "Quantile") ~ "By value level",
                           str_detect(check, "vs\\.") ~ "Each league",
                           str_detect(check, "Same player") ~ "Same player",
                           TRUE ~ "Sample and model"),
         group = factor(group, levels = c("Sample and model", "Each league", "By value level", "Same player")),
         check = fct_rev(fct_inorder(check)))
fig5 <- ggplot(fig5_data, aes(pct, check)) +
  geom_vline(xintercept = 0, colour = "grey60") +
  geom_errorbar(aes(xmin = pct_low, xmax = pct_high), width = 0.25, colour = teal, orientation = "y") +
  geom_point(colour = teal, size = 2) +
  facet_grid(group ~ ., scales = "free_y", space = "free_y") +
  labs(title = "Figure A2. The Premier League premium under different checks",
       x = "Premium over comparable players (%, 95% CI)", y = NULL,
       caption = "CIs: player-clustered standard errors; quantile regressions: 'nid' standard errors.") +
  theme_minimal(base_size = 10) + theme(strip.text.y = element_text(angle = 0, hjust = 0))
ggsave("output/figureA2_robustness.png", fig5, width = 8.5, height = 6, dpi = 200)

# 5. Subgroups (Figure 4)
ps <- ps |> mutate(age_group = cut(age, c(-Inf, 24, 29, Inf), right = FALSE,
                                   labels = c("Under 24", "24-28", "29 and over")))
sub_age <- map_dfr(levels(ps$age_group), \(g)
  fit_pl(filter(ps, age_group == g), f_main, paste("Age", g)))
sub_pos <- map_dfr(c("Attack", "Midfield", "Defender", "Goalkeeper"), \(p)
  fit_pl(filter(ps, position == p), update(f_main, . ~ . - position), p))
subgroups <- bind_rows(sub_age |> mutate(group = "Age"),
                       sub_pos |> mutate(group = "Position")) |>
  mutate(pct = pct(estimate), pct_low = pct(ci_low), pct_high = pct(ci_high))
write_csv(subgroups, "output/subgroups.csv")

fig6 <- subgroups |>
  mutate(check = fct_rev(fct_inorder(check))) |>
  ggplot(aes(pct, check)) +
  geom_vline(xintercept = pct(coef(m4)[["premier_league"]]), linetype = "dashed", colour = "grey50") +
  geom_errorbar(aes(xmin = pct_low, xmax = pct_high), width = 0.25, colour = teal, orientation = "y") +
  geom_point(colour = teal, size = 2) +
  geom_text(aes(label = paste0("n = ", scales::comma(n))), x = -Inf, hjust = -0.1, size = 3, colour = "grey40") +
  facet_grid(group ~ ., scales = "free_y", space = "free_y") +
  scale_x_continuous(limits = c(0, NA)) +
  labs(title = "Figure 4. The premium by age group and position",
       subtitle = "Dashed line = all players (+123%)",
       x = "Premium over comparable players (%, 95% CI)", y = NULL,
       caption = "Each estimate is the headline model fitted within the subgroup. Player-clustered CIs.") +
  theme_minimal(base_size = 10) + theme(strip.text.y = element_text(angle = 0, hjust = 0))
ggsave("output/figure4_subgroups.png", fig6, width = 8, height = 4.5, dpi = 200)

# 6. The premium season by season (Figure 5)
m_season <- lm(as.formula(paste("log_value ~", controls, "+ factor(season):premier_league")), data = ps)
V_s <- vcovCL(m_season, cluster = ps$player_id)
by_season <- map_dfr(2015:2024, \(s) {
  term <- paste0("factor(season)", s, ":premier_league")
  tibble(season = s, estimate = coef(m_season)[[term]], se = sqrt(V_s[term, term]))
}) |>
  mutate(pct = pct(estimate), pct_low = pct(estimate - 1.96 * se), pct_high = pct(estimate + 1.96 * se))
write_csv(by_season, "output/figure5_data.csv")

fig4 <- ggplot(by_season, aes(season, pct)) +
  geom_hline(yintercept = pct(coef(m4)[["premier_league"]]), linetype = "dashed", colour = "grey50") +
  geom_errorbar(aes(ymin = pct_low, ymax = pct_high), width = 0.2, colour = teal) +
  geom_line(colour = teal) + geom_point(colour = teal, size = 2) +
  scale_x_continuous(breaks = 2015:2024, labels = paste0(2015:2024, "/", 16:25)) +
  scale_y_continuous(limits = c(0, NA)) +
  labs(title = "Figure 5. The Premier League premium season by season",
       subtitle = "Headline model with a separate premium for each season; dashed line = all seasons (+123%)",
       x = NULL, y = "Premium over comparable players (%, 95% CI)",
       caption = "Player-clustered 95% confidence intervals.") +
  theme_minimal(base_size = 11) + theme(panel.grid.minor = element_blank())
ggsave("output/figure5_premium_by_season.png", fig4, width = 8, height = 4.5, dpi = 200)

# print results
options(pillar.sigfig = 4, width = 120)
cat("\n== Table 1: descriptives ==\n");            print(desc, width = Inf)
cat("\n== Table 3: standard errors ==\n");         print(se_types, width = Inf)
cat("\n== Breusch-Pagan ==\n");                   print(inference$breusch_pagan)
cat("\n== Permutation test ==\n");                print(inference$permutation)
cat("\n== Table 5: robustness ==\n");             print(robustness, n = Inf, width = Inf)
cat("\nPlayers observed both in and outside the Premier League:", nrow(movers), "\n")
cat("\n== Table 4: movers ==\n");                 print(moves, width = Inf)
cat("\n== Subgroups ==\n");                       print(subgroups, n = Inf, width = Inf)
cat("\n== Premium by season ==\n");               print(by_season, n = Inf, width = Inf)
