---
name: devrelay-mlh-submissions
description: Create or update an MLH project, manage its team, submit it to an MLH event, and enter it into the event's challenges through the DevRelay MCP gateway (search_mlh_events, get_registration_questions, register_for_mlh_event, check_in_to_mlh_event, get_submission_questions, list_my_projects, get_project, list_my_submissions, get_challenge_entry, create_project, update_project, create_project_invite, get_project_invite, join_project, remove_project_member, submit_project_to_event, get_challenge_entry_questions, enter_challenge, update_challenge_entry, withdraw_challenge_entry, reactivate_challenge_entry). Use when the user wants to register for an MLH event, submit a hackathon project, enter a prize category or sponsor challenge, answer an event's submission questions, add or remove a teammate, fix a project after MLH rejected it, or when a build is finished and the event's submission window is still open.
---

# DevRelay MLH Submissions

Project submission is a chain of MLH writes, each acting as the MLH account
connected to DevRelay, and MLH enforces the order and the rules, the same ones its
website enforces. Your job is to call the steps in order, pass MLH's answers
through faithfully, and never claim a result MLH did not return.

MLH events submit one of two ways, and `get_mlh_event` tells them apart only by
what MLH answers, so follow the event's own instructions when they say:

- **Project-first** (most MLH hackathons and Hack Days): each participant submits
  one project to the event, with the prize categories it enters.
- **Challenge-first** (Global Hack Week and other challenge events): each
  challenge entry is its own submission. `enter_challenge` submits the project
  to the event itself, and a participant may use a different project for each
  challenge.

With the user, use the words MLH's website uses: the project, its **submission**
to the event (not "event submission"), and the **prize categories** it entered
(not "challenge entries"; at a challenge-first event, the **challenges** it
entered). The tool names keep the API's terms; the user never needs them.

## The chain

1. `list_my_mlh_events` — find the event and the user's participation. At an
   event whose registration and check-in run on MLH, MLH requires the user to be
   checked in, as its website does, and refuses steps 5 and 6 and project edits
   otherwise ("You are not registered or checked in at {event}."); any other event
   needs only the connected account. When the user is not registered, find the
   event with `search_mlh_events` (or take the id, slug, or mlh.com URL they give),
   confirm it with them, and offer `register_for_mlh_event` with the answers to
   `get_registration_questions` as `answers` (see "Custom questions"); when they are
   registered but not checked in, offer `check_in_to_mlh_event` once the event's
   `check_in.state` allows it. Then continue.
2. `get_mlh_event` with the event id — the challenges (prize categories), each with
   an `id`, name, prize description, and a `description` that is the sponsor's own
   statement of what they want built and judged. Read those descriptions; the names
   ("Best Use of Vultr") say nothing about the criteria, and a track claimed against
   the name alone is a track the judges will score against the text. Note which are
   `active`.
3. **Check the event takes submissions through MLH at all, before creating
   anything.** An event whose `submission_url` points at Devpost or another
   third-party platform does not: MLH will refuse step 5, and a project created in
   step 4 will exist attached to no event. When you see that, say so, give the user
   that URL, and stop here. Do not create the MLH project to "have it ready".
4. `list_my_projects` — a project can be submitted to one MLH event only. Reuse
   an existing project only when it is not yet submitted to any event, or is
   already submitted to this one; `list_my_projects` does not say which, so ask
   the user when it is unclear. Otherwise `create_project` a new one for this
   event, even for the same repository, with the repository `source_url` (a
   project-first event requires a GitHub, GitLab or Bitbucket repository; a
   project can start without one), `built_with`, `short_description`, and
   `ai_tools`, plus name, description, demo URLs, and `extra_links` when known.
   Always send `built_with`: many events
   reject a submission with no technologies ("Select at least one technology").
   When the stack is unknown, infer it from the repository (manifests, imports) or
   ask the user. When reusing a project with any of these empty, fill them with
   `update_project` before submitting. See "The submission fields" below.
5. **Project-first:** `submit_project_to_event` with the project id, event id,
   `challenge_ids` (at least one of the event's `active` prize categories; MLH
   refuses a submission with none, as its website does) and `sponsor_usage`, each
   category's answer keyed by challenge id. Do it in the same turn as
   `create_project` — nothing goes between them except the submission questions
   (see "Custom questions"), so gather their answers before creating the project.
   Send them as `project_answers` and `member_answers`. One project per
   participant per event and one event per project, while the event's submission
   window is open. MLH holds the project to each category's own required fields (a
   screenshot, a demo URL) and answers 422 naming what is missing, and may approve
   an entry at once, which locks the project, so finish `update_project` edits
   first. A project-first category asks no entry questions. To add one more
   category to a submitted project, `enter_challenge` works too.
   **Challenge-first:** `submit_project_to_event` refuses; skip to step 6.
6. **Challenge-first only:** `enter_challenge` with the project id, event id, each
   chosen challenge id, and its `sponsor_usage`; it submits the project to the
   event too. When `get_challenge_entry_questions` lists questions for a chosen
   challenge, send the user's answers as `answers` (see "Custom questions"). MLH
   holds the project to each challenge's required fields as in step 5. A challenge
   that runs with no event takes `enter_challenge` without an `event_id`.

## Drafts, late work and changes

- **Draft:** `submit_project_to_event` with `draft: true` saves unfinished work for
  the event, as the website's "Save draft" does: answers are saved but not
  required, and the categories are kept. It returns the project with
  `draft: true`; the project is not in the event until it is submitted, and
  submitting later without `challenge_ids` uses the draft's categories.
- **Late draft:** after the deadline, while organizers can still finalize late
  work, a first submission comes back with `draft: true, late_draft: true`. Tell
  the user it was saved but not entered, and that an organizer of the event has to
  enter it. Once winners are announced nothing is saved.
- **Changing a submission:** call `submit_project_to_event` again for the
  submitted project, as any teammate can on the website, while the window is open
  and nothing at the event has been judged. `challenge_ids`, when sent, become the
  project's categories exactly (one left out is withdrawn; a category that has
  closed is kept as it is); `project_answers` and `member_answers`, when sent, are
  saved with every required answer in that form. A teammate gives their own
  `team_member` answers this way. A call that sends none of these changes nothing.

## Custom questions

MLH refuses a registration, submission, team join, or challenge entry while a
required custom question is unanswered. Each has its own list:

| Before | Call | Send the answers as |
| :--- | :--- | :--- |
| `register_for_mlh_event` | `get_registration_questions` with the event | `answers` |
| `submit_project_to_event` | `get_submission_questions` with the event | `project_answers` (`project` questions) and `member_answers` (`team_member` questions) |
| `join_project` | `get_project_invite` with the invite token; its `member_questions` are the questions | `answers` (`team_member` questions) |
| `enter_challenge` at a challenge-first event or with no event | `get_challenge_entry_questions` with each chosen challenge | `answers`, once per entry for the team |

An empty list means nothing is asked; carry on without answers. `project` and
`challenge_entry` questions are answered once for the whole team. `team_member`
questions are answered by each person for themselves, the submitter included, so
send only the user's own answers and never answer for a teammate.

Ask the user for every `required` answer, using each question's `label`,
`help_text`, and `options`, and show them the optional questions too. Never invent,
guess, or fill in an answer from the project or the repository, even one that
looks obvious, and never pick an option for the user; ask once for all the answers
rather than question by question. Key each answer by the question's `id` and send
a real JSON value, never stringified JSON:

| `question_type` | Answer |
| :--- | :--- |
| `short_text`, `long_text`, `email`, `phone_number` | a string, within `max_length` when set |
| `single_select`, `dropdown` | a string that is exactly one of `options` |
| `multi_select` | a list of strings from `options` |
| `boolean` | `true` or `false` |
| `address` | an object with `line1`, `line2` (optional), `city`, `region`, `postcode`, and `country` (ISO 3166 alpha-2, such as `US`) |

A refusal reads `Invalid answers: <question id>: <error>; <question id>: <error>`
and nothing was saved: no registration, submission, or entry was created, or the
user was not added to the team. Registration and challenge entry also refuse an
answer to a question that is not on the list ("This question is not asked here.");
submission and team join drop such an answer without saving it, so key every
answer by an `id` from the list you just fetched. Match each id to its question, ask
the user for exactly those answers, then retry the same call with every answer,
the earlier ones included. MLH's messages can be cut short, so when the message
ends mid-list, ask again for any required answer still missing.

`update_project` changes only the fields passed. Use it to fix a project after a
422 or when the user adds a demo link. Never clear `built_with` on a submitted
project: the technology requirement applies to edits too.

MLH locks the project and all of its entries once an entry at its event is
approved or wins, or that event's submission window closes. Every edit, answer
change, withdrawal, and reactivation is then refused.

`update_challenge_entry`, `withdraw_challenge_entry`, and
`reactivate_challenge_entry` act on an entry id until then; `list_my_submissions`
lists the user's submissions and entries with their ids, including ones made on
the website.
`update_challenge_entry` changes the entry's `sponsor_usage`, and a blank answer
clears it. Only a `draft` or `submitted` entry can be withdrawn, and withdrawing
needs a reason; DevRelay sends a default when the user gives none. Reactivating
re-enters an entry the team withdrew, and only that: an entry the organizers
rejected cannot be brought back ("Only withdrawn entries can be reactivated; this
one is rejected."). Tell the user to contact the event's organizers about it.

## The team

A teammate joins through an invite: `create_project_invite` returns the project's
live invite, its `invite_url` for a teammate on the website and its `token` for
`join_project` when the teammate uses DevRelay, with the joiner's own answers to
the event's `team_member` questions (see "Custom questions"). Before joining,
`get_project_invite` with the token shows the project, its event, the
`member_questions` joining asks, and `acceptance_error`, why MLH would refuse the join now;
confirm with the user there. MLH refuses a join once the team is locked, when the
project's event requires a check-in the joiner lacks, or when the joiner is
already on another project at that event. `list_my_projects` shows the
team as `project_users` ({id, user_id, name}); `remove_project_member` takes a member's
`id` to remove a teammate, or the user's own to leave. Anyone may leave, the member
who submitted the project may remove others, and the submitter and the last member
cannot be removed. Whoever runs every event the project is entered in (its
organizers, the organization's admins, and staff MLH assigned to it) may also remove
members of a team they are not on. Confirm with the user before removing anyone.

## The submission fields

- **`short_description`** — the one-line pitch. Always send it: some events refuse
  a submission without one ("One-line pitch is required"). Take it from the
  README's opening line or summary, at most 140 characters. Write one from the
  README when it has none, and show it to the user.
- **`built_with`** — the stack, including the AI APIs the project calls at
  runtime, found in its imports and config. Tag those `gemini`, `openai`,
  `claude`, `elevenlabs`, `gemma`, `huggingface`, `ollama`, `openrouter`,
  `llama`, `deepseek`, `grok`, or `mistral`. Each tag is at most 40 characters.
- **`ai_tools`** — the AI used to build the project, filled from what you know
  about yourself. When you helped build it, your own harness goes in as its
  coding tool id (`claude-code`, `codex`, `cursor`, ...) and the model you run on
  as `coding:` plus its OpenRouter id (`coding:anthropic/claude-opus-5.5`). Use
  `coding:claude-older` (likewise `gpt`, `gemini`, `grok`, `mistral`, `qwen`) for
  a model MLH no longer lists, and `coding:unknown` only when you cannot tell the
  model. Add any other tools the user says they used. `hand-coded` means no AI at
  all; MLH drops it beside any other id. There are no `api:` ids: runtime AI goes
  in `built_with`. An unknown id gets a 422 listing the valid tool ids and model
  ids; the model ids there lack the `coding:` prefix, so add it, then retry.
- **`extra_links`** — up to 5 other links (slides, docs, a write-up), each a `url`
  with an optional `label` of at most 60 characters. Each write replaces the whole
  list.
- **Screenshots (`removed_screenshot_ids`)** — some events and challenges require
  a screenshot ("Upload at least one screenshot"). The user uploads new PNG or
  JPEG screenshots on the project's page on MLH (`mlh.com`), using real
  screenshots of the running project rather than generated images. Existing
  screenshots are listed in `list_my_projects` (`screenshots`: `{id, image_url}`)
  and can be removed via `removed_screenshot_ids` on `update_project`.
- **`sponsor_usage`** — one answer per category: the team's answer to that prize
  category's question, a sentence or two on how the project uses the sponsor or
  why it fits, written against the challenge's `description` from step 2, at most
  1000 characters. `submit_project_to_event` takes them keyed by challenge id;
  `enter_challenge` takes one. Draft them with the user when choosing the
  categories. `update_challenge_entry` changes one later.

## Reading MLH's answers

- **`Invalid answers: <question id>: <error>; ...`** is a custom question missing
  or answered wrong, not a project problem: ask the user for exactly those answers
  and retry (see "Custom questions"). Do not touch the project or create a new one.
- **`already_existed: true`** on a submission or entry means it was already there.
  On an entry, or a repeated submission that sent nothing new, nothing changed; say
  so and do not report a new submission. A repeated submission that sent categories
  or answers changed them.
- **`draft: true`** means MLH kept the project as a draft for the event, not a
  submission (see "Drafts, late work and changes").
- **"Select at least one challenge to submit your project to."** means send
  `challenge_ids`. **"... takes projects through its challenges"** means the event
  is challenge-first: use `enter_challenge`.
- **A 422 is a requirements failure**, and the message names what failed ("Select
  at least one technology", "One-line pitch is required", "Keep the pitch under 140
  characters", "Link to a YouTube, Vimeo or Loom video", an unknown `ai_tools` id, a
  required demo URL, a program rule). Several failures arrive as one message joined
  with ". ", so look for each phrase rather than matching the whole text. Fix the
  project with `update_project` (or, for "Upload at least one screenshot", ask the
  user to upload a screenshot on the project's page on MLH), then retry the same call.
- **"You are not registered or checked in at {event}."** means offer
  `register_for_mlh_event`, or `check_in_to_mlh_event` when the user is registered
  and the event's `check_in.state` allows it, confirm it with the user, then run the
  step again.
- **"This project is already submitted to {other event}. Create a new project for
  {event}."** arrives as a 422, but `update_project` cannot fix it: the project stays
  with that other event. Match on this message, not the status. Confirm with the
  user, then `create_project` a new one for this event, even for the same repository,
  and submit that.
- **Any other refusal ("MLH denied", "MLH refused") is final for this turn.** The
  window is closed, the project is locked, the project is not theirs, the user
  already submitted another project to this project-first event, or the entry cannot
  be withdrawn or reactivated in its current status. Relay the reason. Do not retry and do not
  try a different id to get around it.
- **Such a refusal on `submit_project_to_event` leaves a new project attached to
  nothing.** The project is real and it is the user's; it is just not part of any
  event. Say that plainly rather than reporting only the refusal, and do not create a
  second project. Offer the two ways out: submit this same project to a different
  event, or leave it and follow the event's own submission link.
- **A rate-limit message names the wait.** Respect it; never loop on writes.
- **"Not connected to MLH" or "DevRelay needs new MLH permissions"** means tell the
  user to finish the MLH sign-in their MCP client prompts for, then retry the step.

## Before you write

Submissions and entries are visible to organizers and judges. Confirm the event
with the user before calling `register_for_mlh_event`, the project, event, prize
categories, and submission answers before `submit_project_to_event`, and the
project, event, and challenges before `enter_challenge`. After each write, tell
the user what MLH did in plain language: the project and event by name, the prize
categories entered, anything MLH refused and why, and what comes next. Leave out
ids, timestamps, and raw status values unless the user asks for them. Never send
fields MLH owns (`submitter`, `submitted_at`, `status`); the tools do not expose
them.

The rules judges apply (all work during the event, public repo kept public,
secrets out of the repo, AI use disclosed, stop at the deadline) are in the
`mlh-policies` and `mlh-hackers` knowledge guides (see [[devrelay-knowledge]]).
Check the project against them before submitting, and tell the user about any
gap rather than submitting over it.

## Before the user asks

The user installed DevRelay so the submission happens while the window is open. When
`list_my_mlh_events` shows a `registered` or `checked_in` participation whose event is
current and the work in this session is plausibly the project, raise it once: name the
event, the submission deadline, and offer to run the chain. Do not wait for "submit my
project".

## After submitting

Offer, once, to draft the write-up as a DEV post with `create_article` (see
[[devrelay-publishing]]): a draft, `published: false`. Hand over the `edit_url`
the tool returns, not `url` — a draft's `url` carries a `-temp-slug-<id>` suffix
that reads as broken — and remind the user to confirm AI disclosure (`some_ai`)
when they review and publish on DEV. Do not claim a post was
published unless `create_article` or `update_article` returned it with `published:
true`.
