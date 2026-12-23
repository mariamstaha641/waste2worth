# Results – User feedback survey

*(ready to paste into the Phase 3 report, Feedback / Results chapter)*

## Method
We built a bilingual (English / Egyptian Arabic) Google Form with 15 questions on 4 pages, which takes about 2 minutes. Team members shared it on social media and in university groups and collected **80 anonymous responses**. Analysis: `feedback/survey_analysis.ipynb`. Charts: `feedback/results/`.

| Group | n | % |
|---|---|---|
| Students | 56 | 70% |
| Other users | 14 | 17.5% |
| Doctors / healthcare | 5 | 6.3% |
| Software engineers / IT | 3 | 3.8% |
| Food business | 1 | 1.3% |
| Charity / volunteer | 1 | 1.3% |

Age: 61 respondents were 18–24, 10 were 45+, and 9 were in other age groups.

## Findings

**1. Food waste is a frequent, everyday problem.**
- 70% throw food away at least once a week (16% daily, 41% a few times a week, 13% weekly).
- The top reasons are *nobody ate it / low demand* (50%), *cooked or bought too much* (41%) and *expired before use* (39%). These map directly to demand forecasting (FR 2) and expiry alerts (FR 1).
- 62.5% do not always track expiry dates, and 21% say extra edible food is simply thrown away.

**2. People want the solution.**
- Usefulness of the app was rated **4.1 / 5**, and 72.5% gave it 4 or 5.
- The most wanted features are **expiry alerts (62.5%)**, **demand forecasting (57.5%)** and **matching surplus with nearby charities (52.5%)**. These are the three core features of Waste2Worth.
- **77.5% would donate surplus food if pickup is organised**, and 97.5% would donate or might donate. This supports the delivery workflow (FR 6).
- The importance of seeing the environmental (CO₂) impact was rated 4.0 / 5 (FR 7).

**3. Trust and safety must be earned.**
- Trust in AI suggestions is moderate at **3.4 / 5**, with 44% rating it 4 or 5. This justifies the explainability features (NFR 6): the "why this match" text, the AI risk level with expected leftover, and the feature importance.
- The biggest concern is **food safety of donated food (57.5%)**, followed by time needed to use the app (25%), privacy (24%) and cost (24%).

**4. Differences between groups.** Professionals (doctors, engineers, food business, charity; n = 10) rated usefulness highest (4.6 / 5), and 90% of them would donate. Students rated it 4.0, and 79% would donate.

## How the feedback changed the system
| Feedback | Change in Waste2Worth |
|---|---|
| Food-safety concern (57.5%) | Database rule that blocks donating expired food or food that expires before pickup; mandatory food-safety check (temperature, packaging, condition) before a driver can pick up; the chatbot reminds users to check food and never suggests expired items |
| Moderate trust in AI (3.4 / 5) | Every AI output is explained: the AI waste risk shows the expected leftover, the charity match shows its reason and score, and forecasts show their test error |
| "Takes too much time" (25%) | Record waste in one bottom sheet, one-tap "Donate" from an inventory card, and quick example chips in the chatbot |
| Expiry alerts are the top feature | Expiry alerts are the first section on the Home screen and in Inventory, plus waste-spike notifications |
| Respondents write in Egyptian Arabic | Full Arabic (Egyptian dialect) interface with right-to-left layout |

## Limitations
- The sample is a convenience sample: 70% are students aged 18–24.
- Food businesses (n = 1) and charities (n = 1) are under-represented, so business-side results (daily surplus, how quantities are decided) cannot be generalised. A follow-up survey or interviews with restaurants and supermarkets should be part of the pilot.
- Some free-text answers were jokes or off-topic. They are kept in the data but not used in the analysis. One answer was negative ("فاشل شوف حاجه غيره" – "a failure, find something else"), which is a reminder that not everyone sees value in the idea.
