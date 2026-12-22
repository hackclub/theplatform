# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this app does

Hack Club The Game (hctg) is a Rails 8.1 app for a Hack Club event. It authenticates users via Hack Club Auth (OAuth), checks them against an allowlist, and lets teams compete by completing challenges and claiming zones.

## Development commands

```bash
./bin/dev            # Start Rails + Tailwind CSS watcher (recommended)
bin/rails server     # Rails only (no CSS watching)
bun run build:css    # One-off Tailwind CSS build
bun run build:css:watch  # Watch for CSS changes
bun run lint         # oxlint
bun run format       # oxfmt
bun run knip         # unused JS files and deps
bin/rails test       # Run all tests
bin/rails test test/models/user_test.rb  # Run a single test file
bin/rubocop          # Lint
bin/brakeman         # Security scan
```

## Required environment variables

```
DATABASE_URL            # PostgreSQL connection URL
HACKCLUB_CLIENT_ID
HACKCLUB_CLIENT_SECRET
HACKCLUB_AUTH_URL       # defaults to https://auth.hackclub.com
AIRTABLE_PAT            # Personal Access Token for Airtable
AIRTABLE_BASE_KEY       # Airtable base ID
SLACK_BOT_TOKEN         # Bot token for Slack API
SLACK_ERROR_CHANNEL     # Channel ID/name to post uncaught exceptions (e.g. #errors)
```

Use a `.env` file (loaded by `dotenv-rails` in development/test).

## Architecture

### Authentication flow
1. Users click "Sign in with Hack Club" → OmniAuth handles OAuth via `omniauth-hack_club`
2. `SessionsController#create` checks authorization: the email must exist in the `allowed_emails` table (`AllowedEmail.allows?(email)`) OR the user already has `game_authorized_at` set on their record — non-authorized users are rejected
3. If approved, `User.find_or_create_from_omniauth` creates/fetches the local `User` record and stores the HCA access token (encrypted via Active Record Encryption)
4. `session[:user_id]` is set; all subsequent requests use `ApplicationController#current_user`

### Data model
- **`User` (PostgreSQL/ActiveRecord)** — stores `hca_id`, encrypted `hca_access_token`, `email`, `name`, `role` (default `"member"`), `team_id`, `game_authorized_at`, `slack_id`, `phone_number`
- **`AllowedEmail` (PostgreSQL)** — the pre-approved email allowlist; `AllowedEmail.allows?(email)` is the authorization check
- Airtable integration (`AirpplicationRecord` base class via `airctiverecord`/`norairrecord`) exists but is largely unused — `User#airtable_user` references a `AirtableUser` class that has no model file and should be considered dead code

### Authorization
- All controllers require authentication by default (`before_action :require_authentication!` in `ApplicationController`)
- `StaticPagesController` skips this for `#login`
- `AdminController` has its own `require_admin!` guard that checks `current_user.admin?` (which checks `role == "admin"` on the `User` record or `AllowedEmail.allows?`)
- Pundit is included but `ApplicationPolicy` defaults everything to `false` — extend as needed

### Map
`StaticPagesController#map` renders zones, map pins and each team's last stored `LocationPing` with Leaflet. The AirTag API integration was removed after the event; live team markers stay behind `SHOW_LIVE_LOCATIONS`.

### CSS / assets
- Tailwind CSS 4 compiled via bun (`bun run build:css`) into `app/assets/builds/application.css`
- Propshaft is the asset pipeline (not Sprockets)
- Custom Tailwind components: `.btn`, `.btn-primary`, `.btn-secondary`, `.card`, `.form-input`, `.form-label`, `.nav-link`, `.container-custom`

### Views
Phlex (`phlex-rails`) is set up alongside ERB. The base classes are:
- `Components::Base < Phlex::HTML` — for reusable components (`app/components/`)
- `Views::Base < Components::Base` — for page views (`app/views/`) using Phlex

### Public IDs
`PublicIdentifiable` concern generates Stripe-style prefixed IDs (e.g. `usr_<hashid>`) without extra DB columns. Use `set_public_id_prefix :xxx` and `find_by_public_id` / `find_by_public_id!`.
