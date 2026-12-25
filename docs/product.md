# Ferrily: product brief

## Who it is for
Adults who were told to take oral iron (mostly women 18–50: heavy periods, pregnancy and after, vegetarians,
runners, restless legs). A course lasts 3–6 months or longer, often every other day, with a ferritin retest every
8–12 weeks. Markets: US, UK, Germany, Japan first; 19 languages.

## The daily problem
Iron has to stay about 2 hours away from coffee, tea, dairy, calcium and several medicines, and many people take it
every other day. They forget whether today is an iron day, whether coffee is "allowed" yet, and they see no progress
for months because ferritin moves slowly. Many stop because of constipation or nausea.

## Hard rules
- No advice on whether to take iron, how much, how often, or what a lab value means. The user copies the plan from
  their prescription. Gaps are editable starting points taken from public leaflets.
- Data on the phone only (no iCloud, see below). No account, no server. Nothing is ever locked behind the paywall
  once logged; export stays free.
- No guilt: no red, no "overdue", no streak that resets on a doctor's rest day.

## Main screen
A 24-hour dial. The glowing arc is the time to keep clear around iron. Centre: the one answer for right now
("Coffee from 12:10", "Take your iron", "No iron today"). One main button. Below: "Can I have it now?" chips for
coffee, dairy, calcium and the medicines the user turned on.

## Decided after the review (24 Dec 2026)

Three reviewers read the draft: growth and pricing, a person on iron tablets, App Store rules and medical-device law.

### Free, for good

The dial and the gap answers, schedules (every day, every other day, chosen days, up to three times), logging with undo,
all reminders including the last call, the Lock Screen countdown, widgets, the Control Center button, Siri, side effects,
every blood marker with its chart, the weekly check-in and its trend, the calendar with full history, course numbers and
milestones, tablets left, the blood-test date, the 30-day text summary, questions for the doctor, backup file, daily
copies on the phone, the spreadsheet export, recently deleted.

Why so much: reviews of pill reminders are angry about basics behind a paywall, and a person's own health log must never
be held back.

### Ferrily Plus

- Fit iron into my day: the planner that finds the times keeping every gap the user set.
- The report as a PDF, for 90 days or since the last visit.
- Patterns in the log: counts side by side, never a cause.
- Three more dial colors, in the app and on widgets.

Proposed prices, not approved by Igor: $4.99 a month, $24.99 a year with a free week, $34.99 once.
The paywall opens only when the user taps a Plus feature or the Plus row in Plan.

### Retention

- The answer without opening the app: widgets, Lock Screen countdown, Control Center button, "I took it" on the reminder.
- The course: day number, doses taken (a count that never resets, no streaks), days to the next blood test.
- The weekly check-in: five ratings in ten seconds, a trend the user can show the doctor. One notification a week.
- Milestones at the first dose and at 7, 30, 60, 90, 120 and 180 doses.
- The visit loop: questions list, the next-test date, a reminder the evening before, the summary ready to share.
- Tablets left, with a reminder about a week before they run out.
- No guilt: a day is "not logged", never "missed"; nothing resets.

### Left out on purpose

- iCloud sync. App Store guideline 5.1.3(ii) says apps may not store personal health information in iCloud. The models
  stay CloudKit-compatible; the backup file and the daily copies cover a lost phone.
- Analytics. Nothing leaves the phone in 1.0.
- A "pause iron before your test" prompt, reference ranges, any dose suggestion: these would be medical advice.
- Apple Health: nothing to read or write for iron tablets that is visible to the user.

### Wording rules from the legal review

The app times intervals the user set. It says "the gap you set ends at 12:10", never "you can have coffee now".
Patterns are "counts from your own log". Blood tests are "your entered results". Every screen with numbers from a
leaflet names them as starting points to change, and Sources lists where they come from.

### Before release

- Re-read every leaflet source line by line and update the date in Sources.
- Declare "not a regulated medical device" in App Store Connect.
- Submit at least two weeks apart from the thyroid app, with different screenshots, icon and listing (guideline 4.3).
- Trademark search for the name Ferrily.

## Known competitors
Ferruna (free + A$49.99/yr, English only, ads and tracking, no ratings), Feratrack (pharma, free, 2 ratings),
Monere (camera "anemia score", $119.99/yr), My Iron Health (2 ratings), generic pill reminders (Medisafe).
