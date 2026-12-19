# pba-project-group-7: The Premier League Tax

Team: Group 7
Team leader: Ghiffar 111006223

Team members:

1. Kelvin Claudio 112006266
2. Kenzion Ciang 112006228
3. Jevann Alden Lioe 112006438
4. Ryosei Inagaki 112006263

**Research question.** Do Premier League players have higher market values than comparable players in La Liga, Serie A, the Bundesliga and Ligue 1, after accounting for age, position and on-pitch performance?

## How to reproduce

Open `pba-project-group-7.Rproj` in RStudio and run the scripts in order. Requires the packages `tidyverse`, `sandwich`, `lmtest`, `fixest` and `quantreg`.

| Script                               | What it does                                                                                                                                       | Output                                                               |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| [`01_build_data.R`](01_build_data.R) | Downloads the raw Transfermarkt tables into `data_raw/` (not in the repo, ~62 MB) and builds the player-season dataset                             | [`data/player_seasons.csv`](data/player_seasons.csv)                 |
| [`02_figures.R`](02_figures.R)       | Milestone 3 figures in ggplot2                                                                                                                     | `output/figure1.png`, `output/figure2.png`                           |
| [`03_analysis.R`](03_analysis.R)     | Milestone 4 regressions and player-level bootstrap (final report Table 2)                                                                          | `output/m4_coefficients.csv`, `output/m4_premier_league_ci.csv`      |
| [`04_followups.R`](04_followups.R)   | Final report follow-ups: descriptives, inference and diagnostics, robustness, same-player (fixed effects) comparison, subgroups, premium by season | `output/table*.csv`, `output/figure3*`–`figure5*`, `output/figureA*` |

`data/player_seasons.csv` is committed, so scripts 02 and 03 run without downloading anything. Script 04 rebuilds alternative samples, so it needs `data_raw/` (created by script 01). Variables and sample rules are in the [codebook](codebook.md). Sample: 15,945 player-seasons, 4,976 players, 2015/16 to 2024/25.

## Milestone 2

[Proposal](Group7_Milestone2.pdf)

## Milestone 3

[Report](milestone3/output/Group7_Milestone3.pdf) · [Original Python code and reproduction instructions](milestone3/README.md)

The `milestone3/` folder keeps the code exactly as submitted for Milestone 3. The same figures are now rebuilt in R by `02_figures.R`, from the same sample.

## Milestone 4

[Report](milestone4/Group7_Milestone4.pdf) · [Analysis script](03_analysis.R)

Headline result: after comparing players of the same age, position, minutes, goals and assists per 90, and season, Premier League players are valued about 2.2 times (+123%) as much as comparable players in the other four leagues (95% bootstrap CI: +113% to +134%).

## Final report

[Report](final_report/Group7_Final_Report.pdf) · [Follow-up analysis script](04_followups.R)

Headline: Premier League players are valued about 2.2 times (+123%) as much as comparable players in the other four leagues. Comparing the same player inside and outside England, the premium is about +39%. It is largest for ordinary squad players, largest at peak age (24–28), and rose from 2022/23.

## Changes since Milestone 2

- 2025/26 is excluded because source valuations stop on 12 June 2026, so its January–July valuation window is incomplete. This reduces the sample from 17,529 to 15,945 player-seasons.
- The variables `foot`, `height_in_cm` and `citizenship` were dropped from the dataset because the analysis does not use them.

## AI use

We used Claude (Anthropic) throughout the project: to choose and refine the research question, find the data source, write the base R scripts (01_build_data.R, 02_figures.R, 03_analysis.R, 04_followups.R), and draft the milestone write-ups and this report. We used ChatGPT for the first version of the Milestone 3 figures and write-up.
What we did ourselves: we refined the base R scripts for all milestones, and wrote the codebook, find and check earlier studies chose among the topics suggested, decided to drop the 2025/26 season, ran every script on our own computers, checked each number in this report against the script output, and edited the text.

## Team contributions

Each member contributed about 20% of the project. The base R scripts were drafted with AI assistance (see AI use); the roles below describe who refined, ran and checked each part.

| Member | Main contributions |
| --- | --- |
| Ghiffar Tabina Muhammad (leader) | Data pipeline: refined and ran `01_build_data.R` and checked the sample rules against the codebook. Milestone 3 figures and report, the reproducible player-season data, `02_figures.R`, and the repository structure and README. |
| Ryosei Inagaki | Headline analysis: refined and ran `03_analysis.R` (the Milestone 4 regressions and player-level bootstrap), and the robustness checks in `04_followups.R` (minutes cut-offs, 2025/26, detailed positions, league-by-league, quantile regressions). |
| Kelvin Claudio | Follow-up analysis: refined and ran the rest of `04_followups.R` (standard errors and tests, the same-player fixed-effects comparison, subgroups and the premium by season), and coordinated the milestone submissions. |
| Kenzion Ciang | Figures and checks: refined and ran the ggplot2 code in `04_followups.R` for Figures 3–5 and the appendix figures (median trend, subgroups, premium by season, residuals and robustness plots), checked every number in the final report against the script output, and prepared the showcase presentation. |
| Jevann Alden Lioe | Writing and literature: reviewed the earlier studies and references, wrote and edited the introduction and discussion, reviewed the codebook, and proofread the final report. |