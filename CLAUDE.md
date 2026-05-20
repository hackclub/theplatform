# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this app does

Hack Club The Game (hctg) is a Rails 8.1 app running an event-wide capture-the-zone game for a Hack Club event. Teams compete to claim geographic zones and complete challenges, earning points. It handles OAuth login via Hack Club Auth, real-time location tracking (AirTags + browser), zone claim mechanics, media submission review, Slack and in-app notifications, a Google Calendar schedule view, and a comprehensive admin panel.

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

Use a `.env` file (loaded by `dotenv-rails` in development/test).

```
HACKCLUB_CLIENT_ID
HACKCLUB_CLIENT_SECRET
HACKCLUB_AUTH_URL           # defaults to https://auth.hackclub.com
MAP_API_URL                 # AirTag location data API endpoint
MAP_API_TOKEN               # Bearer token for map API
SLACK_BOT_TOKEN             # Slack bot for notifications
GOOGLE_CALENDAR_ID          # For schedule page
GOOGLE_CALENDAR_API_KEY
```

## Architecture

### Authentication flow
1. OmniAuth handles OAuth via `omniauth-hack_club` — requested scopes include `slack_id` and `verification_status`
2. `SessionsController#create` checks `game_authorized_at` on the User — users must be authorized to play
3. `User.find_or_create_from_omniauth` creates/fetches the local record; `hca_access_token` is stored encrypted via Active Record Encryption
4. `session[:user_id]` is set; all subsequent requests use `ApplicationController#current_user`
5. `ApplicationController` also runs `refresh_slack_profile` on each request (24-hour cache, via `SlackProfileService`)

### Data model
All primary data is in PostgreSQL (ActiveRecord). There is no longer an Airtable dependency for the core game — `AirpplicationRecord` (the intentional pun) exists as a base class but the Airtable roster sync is vestigial.

Key model relationships:
- `House` has many `Team`s; optionally has a `head_of_house` (admin User)
- `Team` belongs to `House`, optionally has a `captain` (User); has many `User`s, `LocationPing`s, `Submission`s, `Zone::Claim`s
- `User` belongs to `Team` (optional); `admin?` checks the `role` column directly on `User`
- `Challenge` has many `Zone`s (zone-based challenges) or is standalone (`general: true`)
- `Zone` belongs to a `Challenge` (optional); tracks `status` (unclaimed/pending/claimed/challenged) and `coordinates` (JSON polygon)
- `Submission` links a `User`+`Team` to a `Zone` or `Challenge`; has `status` (pending/approved/rejected) and an attached media file
- `Zone::Claim` is created on submission approval; tracks zone ownership and earns points over time with decay
- `Notification` is polymorphic (notifiable), stored per-user; auto-posts to Slack on create if user has a `slack_id`

### Game mechanics
**Zone claiming:**
1. Team submits photo proof from within a zone → `Submission` created (pending), `Zone` status → pending/challenged
2. Admin approves → `Zone::Claim` created, zone status → claimed
3. Points decay: `Zone#effective_points_per_hour(claim_index)` applies `0.8^index` per concurrent claim
4. A second team can steal by submitting proof; approval creates a new claim that references the stolen one

**General challenges:** Single submission per team, full point value on approval, no decay.

**Points:** `Team#points` sums `Zone::Claim` time-based earnings plus approved general `Submission` values.

### Authorization
- `require_authentication!` runs by default in `ApplicationController`; skipped only on `StaticPagesController#login`
- `Admin::BaseController` adds `require_admin!`, which checks `current_user.admin?` (reads `role` on `User`)
- Head-of-house users (`current_user.head_of_house?`) see a restricted submission review view (their house only) unless `review_all=true`
- Pundit is included; `ApplicationPolicy` defaults to deny-all — extend as needed

### Location tracking
- `MapDataService` polls an external AirTag API, caches 1 minute, persists `LocationPing` records matched by `team.airtag_slug`
- Browser pings: `LocationPingsController#create` (POST `/location_pings`)
- After a new `LocationPing`: zone entry detection (point-in-polygon via `Zone.from_location_ping`), Slack alerts if a user is far from their team's AirTag

### Services
- `HCAService` — Hack Club Auth API calls (`/api/v1/me`, verification check)
- `SlackProfileService` — Fetches and caches Slack display name + avatar
- `MapDataService` — AirTag API polling + LocationPing persistence
- `ExifService` — Extracts GPS/metadata from uploaded images
- `GoogleCalendarService` — Fetches events, computes pixel positions for timeline rendering, caches 30s

### Jobs
- `GcalNotificationJob` — Sends 30-minute-before notifications for upcoming calendar events to all users

### CSS / assets
- Tailwind CSS compiled via npm into `app/assets/builds/application.css`
- Propshaft is the asset pipeline (not Sprockets)
- Custom Tailwind components: `.btn`, `.btn-primary`, `.btn-secondary`, `.card`, `.form-input`, `.form-label`, `.nav-link`, `.container-custom`

### Views
Phlex (`phlex-rails`) is used alongside ERB. Base classes:
- `Components::Base < Phlex::HTML` — reusable components (`app/components/`)
- `Views::Base < Components::Base` — page views using Phlex

The main layout (`application.html.erb`) has a desktop sidebar and a mobile tab bar + profile sheet.

### Public IDs
`PublicIdentifiable` concern generates Stripe-style prefixed IDs (e.g. `usr_<hashid>`) without extra DB columns. Use `set_public_id_prefix :xxx` and `find_by_public_id` / `find_by_public_id!`.

### Audit trail
PaperTrail tracks changes to User, Team, House, Challenge, Zone, and Submission. `whodunnit` is set to `current_user.id` in `Admin::BaseController`. Viewable via `Admin::VersionsController`.
