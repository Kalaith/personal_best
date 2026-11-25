# Exercise copy: sources and abstractions

Checked 25 November 2026 against public exercise guidance and published
reviews. Each card's "why" text (`data/exercises.json`) is listed with what
supports it and what is a game abstraction. The title screen already says
"Exercise effects are simplified game values. This is not medical or training
advice." Nothing here changes that.

Grades: **Supported** (a review or public body backs the claim), **Convention**
(common coaching practice; no strong study found), **Abstraction** (a game rule
that stands in for something real), **Contested** (the evidence disagrees with
the copy).

## Every number is an abstraction

Attributes (END, PAC, STR, REC, PK), readiness, gains per set, fatigue points,
the green/amber/red signal, push or hold back, and race-day variation are
game models. They are tuned for play (`data/balance.json`, `tools/season_sim.gd`),
not taken from physiology. A real plan would also prescribe distances and
paces, and the game never does.

## Runs

| Exercise | Claim in the copy | Grade | Source |
|---|---|---|---|
| Easy run | Conversational pace; most of a good plan is easy running | Supported | The CDC's talk test: moderate effort still allows conversation ([CDC, measuring intensity](https://www.cdc.gov/physical-activity-basics/measuring/)). Elite endurance athletes do about 80% of training at low intensity ([Seiler, Frontiers in Physiology 2015](https://pmc.ncbi.nlm.nih.gov/articles/PMC4621419/)). Most of that evidence is observational and from elite athletes. |
| Long run | Teaches the body to keep going for hours; the most marathon-specific session | Convention | A standard part of marathon plans. No single review was found that isolates it. "The hardest one to keep someone going through" is the game's framing for the encouragement minigame. |
| Tempo run | "Comfortably hard" raises the pace a runner can hold; matters more for a time goal | Supported | Lactate threshold correlates strongly with endurance-running performance ([Faude et al., Sports Medicine 2009](https://pubmed.ncbi.nlm.nih.gov/19453206/)), and threshold pace sits close to race pace from 10K to marathon ([NSCA](https://dxpprod.nsca.com/education/articles/kinetic-select/using-lactate-threshold-data)). "Less useful for finishing" is the game's goal-fit rule (Abstraction). |
| Intervals | Build speed; the most tiring session and the easiest to overdo | Convention | Broadly accepted. The Stop / Ease off / Continue calls each repeat are the game's effort minigame (Abstraction). |

## Strength and conditioning

| Exercise | Claim | Grade | Source |
|---|---|---|---|
| Goblet squat | Strength work lowers injury risk and holds form late in the race | Supported | Strength training cut sports injuries to under a third in a meta-analysis of randomised trials ([Lauersen et al., BJSM 2014](https://pubmed.ncbi.nlm.nih.gov/24100287/)); higher volume helped more ([Lauersen et al., BJSM 2018](https://pubmed.ncbi.nlm.nih.gov/30131332/)). "Holds form late in the race" is Convention. Faults: knees caving in is a standard squat fault ([NASM goblet squat](https://www.nasm.org/resource-center/exercise-library/goblet-squat)); heels lifting and chest dropping are standard cues (Convention). |
| Lunges | Single-leg strength mirrors running; builds balance | Convention | Common coaching rationale. **Contested fault:** "Front knee drifting past the toes". Restricting forward knee travel lowers knee torque but moves load onto the hips and lower back ([Fry et al., JSCR 2003](https://pubmed.ncbi.nlm.nih.gov/14636100/)), so knees past toes is not a fault on its own. The cue "Longer stride" is still a reasonable coaching choice. The fault should be reworded (for example "Front knee caving inward") when the lunge figure is next redrawn, because its `show` pose draws the knee moving forward. |
| Step-ups | Gentle, joint-friendly; a good first strength exercise | Convention | Widely used as a beginner exercise. No review was found that ranks it as gentler. |
| Barbell squat | Heavier loading builds strength faster than dumbbells once learned | Supported (in part) | High-load strength training improves running economy more clearly than plyometrics ([Sports Medicine - Open 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9653533/)). "Faster than dumbbells" is a simplification (the load matters, not the bar). |
| Core circuit | A stable trunk lets the legs work efficiently when tired; low fatigue | Contested (weak) | Targeted core training gives only marginal benefit to athletic performance ([Reed et al., Sports Medicine 2012](https://pubmed.ncbi.nlm.nih.gov/22784233/)). The game rates it as cheap, low-value work, which fits. The copy should not be read as a strong claim. |
| Skipping | Springy contacts train feet and calves and improve rhythm; high impact, keep it short for new runners | Supported (small effect) | Plyometric training improves running economy slightly, mainly at lower speeds ([Sports Medicine - Open 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9653533/); [2024 review](https://pmc.ncbi.nlm.nih.gov/articles/PMC11052887)). "High impact, keep it short" is Convention. |
| Rowing | Low-impact aerobic work; endurance without the pounding of running | Convention | Recommended as cross-training by coaching sources ([Active.com](https://www.active.com/running/articles/why-runners-should-be-rowers)), not by controlled studies found here. |

## Recovery

| Exercise | Claim | Grade | Source |
|---|---|---|---|
| Foam rolling | Helps tired legs feel fresher; removes fatigue instead of adding it | **Abstraction** | Rolling after exercise slightly reduces muscle pain and the drop in sprint and strength performance. The effects are small, and it is better supported as a warm-up ([Wiewelhove et al., Frontiers in Physiology 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6465761/)). "Removes fatigue" is a game rule (negative fatigue) standing in for "feels fresher". |
| Taper (block rule) | Hard sessions are unsuitable in the taper | Supported | The best-supported taper is about two weeks with volume cut by 41-60% and intensity kept ([Bosquet et al., MSSE 2007](https://pubmed.ncbi.nlm.nih.gov/17762369/)). **Note:** the evidence says to keep intensity and cut volume, while the game forbids hard *load* in the taper. That is a deliberate simplification (Abstraction). |

## Coaching signals

The green, amber and red signals, the body-language lines and "hold back on
red" are a game model of reading effort (in the spirit of the talk test and
perceived exertion scales, [CDC](https://www.cdc.gov/physical-activity-basics/measuring/)).
They are not a clinical rule. Real overreaching is judged over days and weeks,
not in one stride.

## Follow-ups

- Reword the lunge fault "Front knee drifting past the toes" (see above).
  This needs a new `show` pose, so it waits for an art pass.
- Foam rolling and the taper rule are flagged as abstractions here. If
  players read them as advice, add a short "game rule" line to their cards.
