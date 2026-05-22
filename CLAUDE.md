# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this app does

Hack Club The Game (hctg) is a Rails 8.1 app for tracking AirTag locations during a Hack Club event. It authenticates users via Hack Club Auth (OAuth), cross-references them against an Airtable roster, and displays their locations on a map.

## Development commands

```bash
./bin/dev            # Start Rails + Tailwind CSS watcher (recommended)
bin/rails server     # Rails only (no CSS watching)
npm run build:css    # One-off Tailwind CSS build
npm run build:css:watch  # Watch for CSS changes
bin/rails test       # Run all tests
bin/rails test test/models/user_test.rb  # Run a single test file
bin/rubocop          # Lint
bin/brakeman         # Security scan
```

## Required environment variables

```
HACKCLUB_CLIENT_ID
HACKCLUB_CLIENT_SECRET
HACKCLUB_AUTH_URL       # defaults to https://auth.hackclub.com
AIRTABLE_PAT            # Personal Access Token for Airtable
AIRTABLE_BASE_KEY       # Airtable base ID
MAP_API_URL             # Location data API endpoint
MAP_API_TOKEN           # Bearer token for map API
SLACK_BOT_TOKEN         # Bot token for Slack API
SLACK_ERROR_CHANNEL     # Channel ID/name to post uncaught exceptions (e.g. #errors)
HCA_PROGRAM_KEY         # HCA program key (prgmk.xxx) for server-side identity lookup
```

Use a `.env` file (loaded by `dotenv-rails` in development/test).

## Architecture

### Authentication flow
1. Users click "Sign in with Hack Club" → OmniAuth handles OAuth via `omniauth-hack_club`
2. `SessionsController#create` checks whether the authenticated email exists in Airtable (`AirtableUser.find_by(email:)`) — non-roster users are rejected
3. If approved, `User.find_or_create_from_omniauth` creates/fetches the local `User` record and stores the HCA access token (encrypted via Active Record Encryption)
4. `session[:user_id]` is set; all subsequent requests use `ApplicationController#current_user`

### Dual data models
The app has two separate data layers that are linked by email:
- **`User` (SQLite/ActiveRecord)** — local auth state; stores `hca_id`, encrypted `hca_access_token`, `email`, `name`, `is_admin`
- **`AirtableUser` (Airtable via `airctiverecord`/`norairrecord`)** — event roster data; stores `team`, `number`, `role`

`User#airtable_user` performs the join by email at runtime. Methods like `User#team`, `User#number`, and `User#admin?` delegate to `AirtableUser`.

`AirpplicationRecord` (note the intentional pun) is the base class for Airtable models, equivalent to `ApplicationRecord` for SQLite models.

### Authorization
- All controllers require authentication by default (`before_action :require_authentication!` in `ApplicationController`)
- `StaticPagesController` skips this for `#login`
- `AdminController` has its own `require_admin!` guard that checks `current_user.admin?` (which reads from the Airtable `role` field)
- Pundit is included but `ApplicationPolicy` defaults everything to `false` — extend as needed

### Map
`MapDataService` fetches location data from an external API (configured via `MAP_API_URL`/`MAP_API_TOKEN`) and caches it for 5 minutes using `Rails.cache`. `StaticPagesController#map` passes the result to `gmaps4rails` to build map markers.

### CSS / assets
- Tailwind CSS compiled via npm (`npm run build:css`) into `app/assets/builds/application.css`
- Propshaft is the asset pipeline (not Sprockets)
- Custom Tailwind components: `.btn`, `.btn-primary`, `.btn-secondary`, `.card`, `.form-input`, `.form-label`, `.nav-link`, `.container-custom`

### Views
Phlex (`phlex-rails`) is set up alongside ERB. The base classes are:
- `Components::Base < Phlex::HTML` — for reusable components (`app/components/`)
- `Views::Base < Components::Base` — for page views (`app/views/`) using Phlex

### Public IDs
`PublicIdentifiable` concern generates Stripe-style prefixed IDs (e.g. `usr_<hashid>`) without extra DB columns. Use `set_public_id_prefix :xxx` and `find_by_public_id` / `find_by_public_id!`.
