# Feedback – Questionnaire / Survey

**Share this link:** https://docs.google.com/forms/d/e/1FAIpQLSemjeU8ecFIVsPYX6Q0xWnqPmEDrqixYUcuRmDpw-0ifRfdCA/viewform

- Form editor (owner only): https://docs.google.com/forms/d/1FX-nIr7abzlqvbTejRes9ex2zZRrDrE7GHbegB_91Yc/edit
- Responses sheet (owner only): https://docs.google.com/spreadsheets/d/1ICm4yejWP-0xSvc1kwm8_YQPUkqIt74Qe6NU7HCAd-c/edit
- Created by `create_form.gs` (Google Apps Script)

## Design
15 bilingual (English/Arabic) questions in 4 pages, ~2 minutes:
1. **Profile:** target group (students, food businesses, doctors/healthcare, software engineers, charities, other users) and age
2. **Food waste today:** frequency, reasons, expiry tracking, what happens to surplus food
3. **The app idea:** usefulness, wanted features, willingness to donate, trust in AI, concerns, importance of CO₂ impact
4. **Food businesses only:** daily surplus, how quantities are decided today
5. Open suggestions

Question → requirement mapping: Q4/Q5 → FR 1, Q14 → FR 2, Q8 → FR 1–7 priorities, Q9 → FR 5, Q10 → NFR 6 (explainable AI), Q11 → NFR 2 / food-safety constraint, Q12 → FR 7.

## Analysis (80 responses)
- `responses.csv` – anonymous answers (no timestamps, names or e-mails)
- `survey_analysis.ipynb` – charts in `results/`, key numbers in `results/key_findings.json`
- Write-up for the report: `../docs/phase3/results_survey.md`

Headline: 70% waste food weekly or more · usefulness 4.1/5 · 77.5% would donate if pickup is organised · top features: expiry alerts, demand forecasting, charity matching · top concern: food safety (57.5%).
