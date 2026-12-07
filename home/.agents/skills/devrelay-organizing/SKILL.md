---
name: devrelay-organizing
description: Run an MLH event the user organizes or staffs through the DevRelay MCP gateway - list or inspect their events, read and export the roster, work the check-in desk, edit the event's settings, custom questions and prize categories, publish, cancel or reopen it, manage submissions and drafts, pick winners, and announce results. Use when an MLH organizer or assigned event staff member asks about their event's registrations, check-ins, settings, forms, publishing, submissions or winners. Attending an event (registering, checking in, submitting a project) is devrelay-navigator and devrelay-mlh-submissions instead.
---

# Organizing an MLH event

The organizer tools act as the MLH account connected to DevRelay and reach only the
events that account organizes or administers (its organization's owners and admins
manage every event under it). Staff MLH assigned to an event use the roster,
check-in and submission tools there too; settings, publishing, canceling, reopening
and the lead are the organizers' alone. Adding or removing organizers and event
staff is done by MLH, not through these tools. They need the organizer scopes
(`organizer:read:event`, `organizer:write:event`, `organizer:read:participation`,
`organizer:write:participation`, `organizer:read:project`); when a call reports
missing scopes, tell the user to reconnect their MLH account and allow organizer
access, then retry.

Every write here changes a live event. Get the user's explicit yes before each one,
after showing exactly what will change. Never guess an event: start with
`list_my_organized_events` or `get_organized_event` (or the event the staff member
names) and confirm it by name and dates.

| You need | Call |
| --- | --- |
| The events the user runs, or one organized event in full | `list_my_organized_events`, `get_organized_event` |
| The registrant roster, searched or filtered by status | `list_event_participants` |
| The registrants CSV, emailed to the user | `export_event_participants` |
| Check an attendee in at the desk (or register and check in a walk-up) | `check_in_participant` |
| Undo a check-in made by mistake | `undo_participant_check_in` |
| Cancel an attendee's registration before they check in | `cancel_participant_registration` |
| Kill a leaked venue check-in code | `rotate_check_in_code` |
| Add, change, archive or reorder a registration or submission question | `add_event_question`, `update_event_question`, `archive_event_question`, `reorder_event_questions` (read first with `get_registration_questions` / `get_submission_questions`) |
| List, add, change, remove or reorder the prize categories at the event | `list_event_prize_categories`, `add_event_prize_category`, `update_event_prize_category`, `remove_event_prize_category`, `reorder_event_prize_categories` |
| Change name, schedule, type, descriptions, URLs or venue | `update_event_settings` |
| Take a draft live | `publish_event` |
| Cancel the event, with a reason | `cancel_event` |
| Send a published upcoming (`pending`) event back to draft before it starts | `reopen_event` |
| Hand the lead to another organizer (the current lead only) | `set_lead_organizer` |
| Submissions by prize category, with statuses and winners | `list_event_submissions` |
| The submissions CSV, emailed to the user | `export_event_submissions` |
| When submissions open and close, and late submissions | `update_submission_window` |
| Drafts teams never submitted, and submitting one for them | `list_event_drafts`, `finalize_event_draft` |
| Pick or take back a winner | `award_submission`, `remove_submission_award` |
| Let anyone browse submissions before results, keeping winners hidden | `publish_event_gallery` |
| Reveal (or hide again) submissions and winners | `announce_event_results` |

## The check-in desk

`check_in_participant` takes an email, plus first name, last name, phone number and
school when the user has them. It checks in a registered attendee, reports one already
checked in, and registers a new attendee before checking them in, creating their MLH
account from the email when it is new. Relay the `message` it returns. It refuses when
the email is on several accounts (ask the attendee for another address on their
account), when the phone number belongs to another account (retry without it), when
the attendee's registration was canceled or rejected, when the event was canceled, and
when MLH does not host the event's registration (its `registration_url` points
elsewhere); say which and stop. `undo_participant_check_in` takes the same email and
returns the attendee to registered; `cancel_participant_registration` takes it too and
withdraws a registration that has not checked in (undo the check-in first for one that
has). `rotate_check_in_code` replaces the venue code at
once, so tell the user to share the new `check_in_code` it returns. Registration and
check-in counts come from `list_my_organized_events` or `get_organized_event`; the
roster from `list_event_participants` (one page at a time; follow `next_page`). The CSV
exports go to the connected user's MLH email within a few minutes rather than into chat.

## Settings and questions

`update_event_settings` changes only the fields it is sent, as the manage page does,
and is refused once the event has ended or was canceled (except that moving an ended
event's schedule ahead resumes it). Send the schedule as `starts_at` and `ends_at`
RFC 3339 instants with an IANA `time_zone`, and the venue as `address` with an ISO
alpha-2 `country`. Pointing `registration_url` at the event's own MLH page hosts
registration on MLH; any other URL sends registrants elsewhere and closes the check-in
desk. A refusal names what is invalid; relay it and ask.

The event question tools (`add_event_question`, `update_event_question`,
`archive_event_question`, `reorder_event_questions`) work on one `form` at a time:
`registration`, or the `project` and `team_member` submission forms of a project-first
event that takes MLH submissions. Registration questions change while the event has not
ended; submission questions while its submission window is open. `add_event_question`
needs `label` and `question_type` (and `options` for a select question);
`update_event_question` and `archive_event_question` need the `question_id` from the
matching `get_*_questions` tool; `reorder_event_questions` needs every active question
id of that form in order. Archiving keeps the answers already given.

`list_event_prize_categories` reads the event's prize categories in order (noting which
are `organizer_created`), and `add_event_prize_category`, `update_event_prize_category`,
`remove_event_prize_category`, and `reorder_event_prize_categories` manage them at an
event that takes submissions on MLH. `add_event_prize_category` needs `name` and
`description`; `ranked_winners` awards 1st to 3rd Place instead of one winner.
`update_event_prize_category` and `remove_event_prize_category` apply only to
organizer-created categories; MLH's own challenges at the event can only be moved with
`reorder_event_prize_categories` (every category id at the event, in order). A category
that already has submissions cannot be removed; say so and stop.

## Publishing, canceling and reopening

`publish_event` takes a draft live, defaulting blank website and registration URLs to
the event's MLH page. A physical event needs its venue first. `cancel_event` needs the
user's reason and works while the event is a draft, upcoming or running.
`reopen_event` sends a published upcoming (`pending`) event back to draft before it
starts, taking its public page down and closing registration until it is published
again: explain that and confirm before calling. Organizers cannot reopen a canceled
event, and an ended event resumes by moving its schedule ahead with
`update_event_settings` instead. `set_lead_organizer` works only for the current lead.

## Submissions and winners

These work where teams submit through MLH. `list_event_submissions` shows each prize
category with its entries (status, winner, winner_tag) and each project once.
`award_submission` names a project the winner of a category, entering it there if it
never did; pass one of the project's entry ids and the category's `challenge_id`, and
a `winner_tag` for the placement. A rejected or withdrawn entry, or a category that
already has that winner, is refused; relay the reason. `remove_submission_award`
takes a win back. `update_submission_window` moves the submission bounds or turns late
submissions on or off. `finalize_event_draft` submits a draft from `list_event_drafts`
for its team, under the event's rules. `announce_event_results` makes the event's
submissions and winners public and closes late submissions; `announced: false` hides
the winners again. `publish_event_gallery` opens the project gallery on its own, for
expo judging or demos, to whoever can view the event: winners stay hidden and the
submission window is unchanged. The two are
independent: the gallery is public while either is on, so making submissions private
again needs both `announced: false` and `publish_event_gallery` with `public: false`.

Talk about the event like its manage page does: names, dates, counts and the next step,
not ids or raw statuses unless asked.
