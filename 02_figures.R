# 02_figures.R
# Milestone 3 figures, rebuilt in ggplot2 from data/player_seasons.csv.
# Figure 1: market value distribution by league (10th/25th/50th/75th/90th percentiles).
# Figure 2: median market value by position, Premier League vs. other four leagues pooled.

library(readr)
library(dplyr)
library(ggplot2)

dir.create("output", showWarnings = FALSE)
ps <- read_csv("data/player_seasons.csv", show_col_types = FALSE)

teal <- "#087F8C"; grey <- "#8094A5"

# ---- Figure 1 --------------------------------------------------------------
league_summary <- ps |>
  group_by(league) |>
  summarise(n   = n(),
            p10 = quantile(value_m_eur, 0.10),
            q1  = quantile(value_m_eur, 0.25),
            med = median(value_m_eur),
            q3  = quantile(value_m_eur, 0.75),
            p90 = quantile(value_m_eur, 0.90)) |>
  mutate(is_pl = league == "Premier League",
         label = paste0(league, "\n(n = ", scales::comma(n), ")"),
         label = reorder(label, med))

print(league_summary)

# stat = "identity" draws boxes from the percentiles computed above
fig1 <- ggplot(league_summary, aes(x = label, fill = is_pl)) +
  geom_boxplot(aes(ymin = p10, lower = q1, middle = med, upper = q3, ymax = p90),
               stat = "identity", width = 0.6, colour = "grey25") +
  geom_text(aes(y = 150, label = paste0("€", med, "m")), hjust = 1, size = 3.5) +
  scale_y_log10(breaks = c(1, 2, 5, 10, 20, 50, 100)) +
  scale_fill_manual(values = c(`TRUE` = teal, `FALSE` = grey), guide = "none") +
  coord_flip() +
  labs(title = "Figure 1. Market value distributions by league",
       subtitle = "Box = 25th-75th percentile, middle line = median, whiskers = 10th-90th percentile",
       y = "Market value (EUR millions, log scale)", x = NULL,
       caption = "Player-seasons with 900+ league minutes, 2015/16-2024/25. Source: transfermarkt-datasets (CC0).") +
  theme_minimal(base_size = 11) +
  theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank())

ggsave("output/figure1.png", fig1, width = 8, height = 4.5, dpi = 200)

# ---- Figure 2 --------------------------------------------------------------
position_summary <- ps |>
  mutate(group = if_else(premier_league == 1, "Premier League", "Other four leagues pooled"),
         position = factor(position, levels = c("Goalkeeper", "Defender", "Midfield", "Attack"))) |>
  group_by(position, group) |>
  summarise(n = n(), median_value = median(value_m_eur), .groups = "drop")

print(position_summary)

fig2 <- ggplot(position_summary,
               aes(x = position, y = median_value, fill = group)) +
  geom_col(position = position_dodge(width = 0.75), width = 0.7) +
  geom_text(aes(label = median_value), position = position_dodge(width = 0.75),
            hjust = -0.3, size = 3.5) +
  scale_fill_manual(values = c(`Premier League` = teal,
                               `Other four leagues pooled` = grey),
                    breaks = c("Premier League", "Other four leagues pooled")) +
  scale_y_continuous(limits = c(0, 21), expand = c(0, 0)) +
  coord_flip() +
  labs(title = "Figure 2. Does the gap remain within positions?",
       y = "Median market value (EUR millions)", x = NULL, fill = NULL,
       caption = "Player-seasons with 900+ league minutes, 2015/16-2024/25. Source: transfermarkt-datasets (CC0).") +
  theme_minimal(base_size = 11) +
  theme(legend.position = "top", panel.grid.major.y = element_blank(),
        panel.grid.minor = element_blank())

ggsave("output/figure2.png", fig2, width = 8, height = 4.5, dpi = 200)
