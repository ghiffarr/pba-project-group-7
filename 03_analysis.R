# Milestone 4: headline regressions and player-level bootstrap.

library(tidyverse)

dir.create("output", showWarnings = FALSE)
ps <- read_csv("data/player_seasons.csv", show_col_types = FALSE) |>
  mutate(minutes_k = minutes / 1000,
         position  = factor(position),
         season    = factor(season))

# Models
formulas <- list(
  m1 = log_value ~ premier_league,
  m2 = log_value ~ premier_league + age + I(age^2) + position,
  m3 = log_value ~ premier_league + age + I(age^2) + position +
                   minutes_k + goals_per90 + assists_per90,
  m4 = log_value ~ premier_league + age + I(age^2) + position +
                   minutes_k + goals_per90 + assists_per90 + season
)
models <- map(formulas, \(f) lm(f, data = ps))

# Bootstrap: resample whole players, since rows of one player are not independent
set.seed(2026)
reps    <- 1000
ids     <- unique(ps$player_id)
rows_of <- split(seq_len(nrow(ps)), ps$player_id)

boot <- map_dfr(1:reps, \(r) {
  picked <- sample(ids, length(ids), replace = TRUE)
  b      <- ps[unlist(rows_of[as.character(picked)], use.names = FALSE), ]
  map_dbl(formulas, \(f) coef(lm(f, data = b))[["premier_league"]])
})

ci <- map_dfr(names(formulas), \(m) tibble(
  model    = m,
  estimate = coef(models[[m]])[["premier_league"]],
  ci_low   = quantile(boot[[m]], 0.025),
  ci_high  = quantile(boot[[m]], 0.975),
  r2       = summary(models[[m]])$r.squared,
  n        = nobs(models[[m]])
)) |>
  mutate(pct      = 100 * (exp(estimate) - 1),
         pct_low  = 100 * (exp(ci_low)   - 1),
         pct_high = 100 * (exp(ci_high)  - 1))

# Headline table
keep <- c("premier_league", "age", "I(age^2)", "positionDefender",
          "positionGoalkeeper", "positionMidfield", "minutes_k",
          "goals_per90", "assists_per90")

coef_table <- map_dfr(names(models), \(m) {
  co <- coef(models[[m]])
  tibble(model = m, term = keep, estimate = unname(co[keep]))
}) |>
  pivot_wider(names_from = model, values_from = estimate)

write_csv(coef_table, "output/m4_coefficients.csv")
write_csv(ci,         "output/m4_premier_league_ci.csv")

cat("\nPremier League coefficient by model (log points, % difference, 95% bootstrap CI)\n")
print(ci |> mutate(across(where(is.numeric), \(x) round(x, 3))))

cat("\nCoefficients (blank = not in model)\n")
print(coef_table |> mutate(across(where(is.numeric), \(x) round(x, 4))))
