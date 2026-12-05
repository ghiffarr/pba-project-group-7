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

Open `pba-project-group-7.Rproj` in RStudio and run the scripts in order. Requires the `tidyverse` package.

| Script | What it does | Output |
|---|---|---|
| [`01_build_data.R`](01_build_data.R) | Downloads the raw Transfermarkt tables into `data_raw/` (not in the repo, ~62 MB) and builds the player-season dataset | [`data/player_seasons.csv`](data/player_seasons.csv) |
| [`02_figures.R`](02_figures.R) | Milestone 3 figures in ggplot2 | `output/figure1.png`, `output/figure2.png` |
| [`03_analysis.R`](03_analysis.R) | Milestone 4 regressions and player-level bootstrap | `output/m4_coefficients.csv`, `output/m4_premier_league_ci.csv` |

`data/player_seasons.csv` is committed, so scripts 02 and 03 run without downloading anything. Variables and sample rules are in the [codebook](codebook.md). Sample: 15,945 player-seasons, 4,976 players, 2015/16 to 2024/25.

## Milestone 2

[Proposal](Group7_Milestone2.pdf)

## Milestone 3

[Report](milestone3/output/Group7_Milestone3.pdf) · [Original Python code and reproduction instructions](milestone3/README.md)

The `milestone3/` folder keeps the code exactly as submitted for Milestone 3. The same figures are now rebuilt in R by `02_figures.R`, from the same sample.

## Milestone 4

[Report](milestone4/Group7_Milestone4.pdf) · [Analysis script](03_analysis.R)

Headline result: after comparing players of the same age, position, minutes, goals and assists per 90, and season, Premier League players are valued about 2.2 times (+123%) as much as comparable players in the other four leagues (95% bootstrap CI: +113% to +134%).

## Changes since Milestone 2

- 2025/26 is excluded because source valuations stop on 12 June 2026, so its January–July valuation window is incomplete. This reduces the sample from 17,529 to 15,945 player-seasons.
- The variables `foot`, `height_in_cm` and `citizenship` were dropped from the dataset because the analysis does not use them.

## AI use

We used Claude (Anthropic) to help choose and refine the research question, find the data source, write the R scripts (`01_build_data.R`, `02_figures.R`, `03_analysis.R`) and the codebook, check results against the data, and draft the Milestone 2 and 4 write-ups. We used ChatGPT for the Milestone 3 Python code, figures and write-up. We ran the scripts ourselves and checked the reported numbers against their output. The original AI conversations will be submitted with the final report.

## My contribution — Ghiffar Tabina Muhammad

I added the Milestone 3 figures, report, and reproducible player-season data, revised the report text, and linked the Milestone 2 proposal and analysis files from this README.
