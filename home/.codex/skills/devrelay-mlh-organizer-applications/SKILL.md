---
name: devrelay-mlh-organizer-applications
description: Apply to run an MLH event — a hackathon in a season or a Hack Day — through the DevRelay MCP gateway (list_mlh_series, list_my_event_applications, get_event_application, start_event_application, update_event_application_schedule, update_event_application_step, submit_event_application, withdraw_event_application). Use when the user wants to organize or host an MLH event, has an MLH application link (mlh.com/application/<series>/new), asks about the status of their organizer application, or needs to revise one MLH sent back for changes. For participating in an event (registering, submitting a project), use devrelay-mlh-submissions.
---

# DevRelay MLH Organizer Applications

An organizer applies to run an MLH event on the MLH website, and these tools act as
the MLH account connected to DevRelay on the same application, under the same rules.
MLH reviews the application; nothing here approves it.

## The flow

1. `list_my_event_applications` (or `get_event_application` for a known application id)
   — the user's applications with their `status` (`draft`, `submitted`, `approved`,
   `rejected` means sent back for changes, `withdrawn`). Start here when the user asks
   where an application stands, and before starting a new one so you do not duplicate a
   draft. Use `list_mlh_series` with `accepting_applications: true` when the user does
   not yet know which season slug to apply under.
2. `start_event_application` with the event's name and the series, the slug in the
   MLH application link (`mlh.com/application/<series>/new`); the link itself works.
   Confirm the event name with the user first. The answer carries the empty form:
   `schedule`, and `steps`, each a questionnaire with its `questions`.
3. Fill the schedule and steps:
   - `update_event_application_schedule` saves the local schedule (`start_date`,
     `start_time`, `end_date`, `end_time`, and IANA `time_zone` — all 5 required).
   - `update_event_application_step` saves answers for one questionnaire step
     (`step_id` and `answers` keyed by question `id`). Ask the user for every
     `required` answer, using each question's `label`, `help_text` and `options`;
     never invent one. Answer values follow the same table as
     [[devrelay-mlh-submissions]] ("Custom questions"). An omitted question keeps its
     answer, a blank one clears it, and a refusal `Invalid answers: <question id>:
     <error>` saved nothing: ask for exactly those and send the step again.
4. `submit_event_application` once `submittable` is true. MLH refuses while the
   schedule or a step is incomplete ("Complete every step before submitting."); each
   step's `answer_errors` names what is missing. Confirm with the user first:
   organizers at MLH read what is submitted.

An application MLH sent back (`rejected`, with a `rejection_reason`) is editable
again: revise it with `update_event_application_schedule` or
`update_event_application_step` and submit it again. Once submitted or approved,
every edit is refused ("This application has been submitted and can no longer be
edited.").

`withdraw_event_application` closes a draft, submitted, or sent-back application
with a reason ("Withdrawn by applicant" when the user gives none); an approved or
closed one cannot be withdrawn. Confirm before withdrawing.

An application with a `manage_url` or `ohq_application_url` is managed on that
site, not through these tools; give the user the link.

Talk about it as the website does: the event, its application, what is still
missing, and what MLH will do next, without ids or raw statuses unless asked. Any
refusal not covered above is final for this turn: relay MLH's reason and do not
retry with another id.
