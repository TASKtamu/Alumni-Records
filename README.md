# TASK Alumni Directory

An alumni record-keeping web application for TASK Consulting, a student consulting organization at Texas A&M University.

## Table of Contents

- [Description](#description)
- [Features](#features)
- [Usage](#usage)
- [Requirements](#requirements)
  - [Internal Requirements](#internal-requirements)
  - [External Dependencies](#external-dependencies)
  - [Third-Party Libraries](#third-party-libraries)
- [Environment Variables and Required Files](#environment-variables-and-required-files)
- [Installation and Setup](#installation-and-setup)
- [Running the Application](#running-the-application)
- [Tests](#tests)
- [Branch Workflow](#branch-workflow)
- [Deployment](#deployment)
- [CI/CD](#cicd)
- [Configuration Inventory](#configuration-inventory)
- [Known Limitations](#known-limitations)
- [Documentation](#documentation)
- [Support](#support)
- [Contact](#contact)
- [Credits and Acknowledgements](#credits-and-acknowledgements)

## Description

TASK Consulting keeps in touch with its graduates so current members can find alumni working in
fields they are interested in. Before this application that list lived in a spreadsheet that only
a few officers could find or edit.

The TASK Alumni Directory replaces that spreadsheet. Members browse and search the directory
without signing in. TASK executives sign in with a Texas A&M Google account to add, edit and
remove records, organize alumni with tags, define their own record fields, and load records in
bulk from a spreadsheet.

## Features

- **Alumni directory** — browse every alumnus with name, email, LinkedIn, company, role and years involved.
- **Search and filter** — search across name, email, company and role, then narrow by name, company, role or tag.
- **Sorting** — click a column heading to sort the directory alphabetically.
- **Google sign-in** — executives authenticate with a Google account; only `tamu.edu` addresses are accepted.
- **Record management** — signed-in executives create, edit and delete alumni records.
- **Tags** — group alumni by career archetype and filter the directory by tag.
- **Custom fields** — executives add their own fields, such as Phone Number, without a developer, a database migration or a redeploy. Each field can be visible to all members or restricted to executives.
- **CSV import** — upload a spreadsheet, map its columns to fields, preview the result, and resolve duplicates before anything is saved.
- **In-app help** — separate help and training pages for members and for executives.

## Usage

**Members (no sign-in required)**

1. Open the application in a browser. The alumni directory is the landing page.
2. Use the search box to find an alumnus, or the filters to narrow by name, company, role or tag.
3. Click a column heading to sort.
4. Click an alumnus's LinkedIn address to open their profile in a new tab.

**Executives (sign-in required)**

1. Click **Admin Login** and sign in with your `tamu.edu` Google account.
2. Use **New Alumnus** to add a record, or **Edit** and **Delete** on any row.
3. Use **Manage Tags** to create tags and attach them to alumni.
4. Use **Manage Fields** to add a field to every alumni record. Choose its type and whether members can see it.
5. Use **Import CSV** to load records from a spreadsheet. You will map each column, review a preview, and choose what to do about rows that match an existing alumnus before anything is written.

Both roles can open the in-app **Help** menu in the bottom-right corner for step-by-step guides.

## Requirements

### Internal Requirements

This code has been run and tested on:

| Component | Version |
|---|---|
| Ruby | 3.4.6 |
| Rails | 8.1.4.1 |
| PostgreSQL | Heroku Postgres (production), class Docker image (local) |
| Puma | 8.0.2 |
| Ruby gems | Listed in `Gemfile` and pinned in `Gemfile.lock` |

JavaScript is delivered with importmaps, so there is no Node.js, Yarn or npm requirement and no
build step for assets.

### External Dependencies

| Dependency | Purpose | Download |
|---|---|---|
| Docker Desktop | Containerized development environment | https://www.docker.com/products/docker-desktop |
| Git | Version control | https://git-scm.com/book/en/v2/Getting-Started-Installing-Git |
| Google Cloud Console | OAuth 2.0 client credentials for sign-in | https://console.cloud.google.com/apis/credentials |
| Heroku | Hosting and database | https://signup.heroku.com/ |

The class Docker image `paulinewade/csce431:sp26v1` already contains Ruby, PostgreSQL and the
system packages the application needs, so nothing else has to be installed locally.

### Third-Party Libraries

Main libraries used by the application. The full list with exact versions is in `Gemfile.lock`.

| Library | Version | Purpose |
|---|---|---|
| `rails` | 8.1.4.1 | Web application framework |
| `pg` | 1.6.3 | PostgreSQL adapter |
| `puma` | 8.0.2 | Web server |
| `omniauth-google-oauth2` | 1.2.3 | Google OAuth 2.0 sign-in |
| `propshaft` | 1.3.2 | Asset pipeline |
| `importmap-rails` | 2.2.3 | JavaScript delivery without a bundler |
| `turbo-rails` | 2.0.23 | Page updates without full reloads |
| `stimulus-rails` | 1.3.4 | JavaScript controllers for the import screens |
| `csv` | 3.3.7 | CSV parsing for the import feature |
| `dotenv-rails` | 3.2.0 | Loads `.env` in development and test |
| `yaml_db` | 0.7.0 | Database export and import as YAML |
| `rspec-rails` | 8.0.4 | Test framework |
| `simplecov` | 1.3.1 | Test coverage reporting |
| `rubocop-rails-omakase` | 1.1.0 | Linter and style rules |
| `brakeman` | 8.0.6 | Security static analysis |

**AI libraries:** This application does not use any AI or machine learning libraries, models or
APIs at runtime. See [AI Use](#ai-use) for how AI tools were used during development.

## Environment Variables and Required Files

Google sign-in requires two values: a Client ID and a Client Secret. Create an OAuth 2.0 Client ID
for a **Web application** in the Google Cloud Console to obtain them.

| Variable | Where it is needed | Description |
|---|---|---|
| `GOOGLE_CLIENT_ID` | Local and Heroku | OAuth 2.0 client ID from the Google Cloud Console |
| `GOOGLE_CLIENT_SECRET` | Local and Heroku | OAuth 2.0 client secret from the same client. Treat it like a password |
| `DATABASE_URL` | Heroku only | Set automatically by the Heroku Postgres add-on. Do not edit it by hand |
| `SECRET_KEY_BASE` | Heroku only | Signs session cookies. Generated automatically on the first deploy |
| `DATABASE_USER` | Local only | PostgreSQL username inside the development container |
| `DATABASE_PASSWORD` | Local only | PostgreSQL password inside the development container |

**Required file for local development:** `.env` in the project root, next to the `Gemfile`. Create
it with the following structure, replacing the placeholders with your own values:

```
GOOGLE_CLIENT_ID=your-client-id
GOOGLE_CLIENT_SECRET=your-client-secret
```

> **Do not commit this file.** `.env` is listed in `.gitignore`. Never put real secret values in
> the README, in the repository, or in a Teams message.

`dotenv-rails` loads this file automatically in development and test, so no extra step is needed
after creating it. Restart the Rails server after changing it.

**Registering your callback URL.** Sign-in fails until the exact address you use is listed as an
authorized redirect URI on the OAuth client. Add every address you use:

- Local: `http://localhost:3000/auth/google_oauth2/callback`
- Local via loopback IP: `http://127.0.0.1:3000/auth/google_oauth2/callback`
- Staging: `https://task-staging-d0b090ab9d94.herokuapp.com/auth/google_oauth2/callback`
- Production: `https://task-alumni-records-192215e708c5.herokuapp.com/auth/google_oauth2/callback`

Both Heroku addresses must be listed, not just one. A deployed, running application still refuses
every sign-in attempt until its own callback URL is on this list.

These are matched as exact strings. `localhost` and `127.0.0.1` are not interchangeable, the port
matters, and there is no trailing slash.

**Who can sign in.** While the Google OAuth app's publishing status is *Testing*, only accounts on
the client's test user list can sign in, and everyone else sees a Google error page before the
application is ever reached. Publishing the app removes that restriction. The limit to `tamu.edu`
addresses is enforced by the application in `User.from_omniauth`, not by any Google setting.

## Installation and Setup

Everyone runs the application inside the class Docker image, so Ruby and PostgreSQL do not need to
be installed on your own machine.

**Already have a container from an earlier Docker lab?** You do not need a new one. Mount this
repository's parent folder into it, or confirm it is already mounted, then skip to step 4. Run
`docker ps -a` to find your container's name. It is probably a random two-word name such as
`ecstatic_keldysh` rather than `task501`. Use your own container's name everywhere below.

Starting fresh:

1. Install [Docker Desktop](https://www.docker.com/products/docker-desktop/) and make sure it is running.

2. Clone this repository, for example to `C:\csce431\TASK-501`:

   ```bash
   git clone https://github.com/FA26-CSCE431-software-engineering/TASK-501.git
   ```

3. Pull the class image and start a container, mounting the folder that *contains* your clone:

   ```bash
   docker pull paulinewade/csce431:sp26v1
   docker run -d -p 3000:3000 -v <path-to-your-csce431-folder>:/csce431 --name task501 paulinewade/csce431:sp26v1
   ```

   Replace `<path-to-your-csce431-folder>` with the parent folder, for example `C:\csce431`, not
   the `TASK-501` folder itself. `--name task501` is only a label; name it whatever you like.

4. Create your `.env` file as described in [Environment Variables and Required Files](#environment-variables-and-required-files).

5. Open a shell inside the container and set up the database:

   ```bash
   docker exec -it <container name> bash
   cd /csce431/TASK-501
   bundle install
   bundle exec rails db:create db:migrate db:seed
   ```

   If the container is not running, start it first with `docker start <container name>`.

> `db:seed` replaces the sample data in your local database. It is safe locally, where each
> teammate's database is their own, but it must never be run against the production application.

## Running the Application

Inside the container:

```bash
cd /csce431/TASK-501
bundle exec rails server -b 0.0.0.0
```

Then open http://localhost:3000 in a browser.

- `-b 0.0.0.0` is required. Without it the server only accepts connections from inside the
  container and your browser cannot reach it.
- Always use `bundle exec rails`, not `rails` or `bin/rails`. The container has more than one
  Rails version installed, and `bundle exec` selects the one `Gemfile.lock` expects.
- Run `bundle exec rails db:migrate db:seed` again whenever you pull new migrations. Open a second
  shell with `docker exec -it <container name> bash` to do this while the server is running.
- If the site looks unstyled or out of date, check for a stale `public/assets` folder. Files there
  are served ahead of the live asset pipeline. Remove it with `rm -rf public/assets` and restart
  the server.

## Tests

The project uses RSpec. Inside the container:

```bash
bundle exec rspec                             # full suite
bundle exec rspec spec/models                 # one directory
bundle exec rspec spec/models/user_spec.rb    # one file
```

Coverage is reported by SimpleCov and written to `coverage/index.html` after each run.

The linter and the security scanner run the same way they do in CI:

```bash
bundle exec rubocop
bundle exec brakeman --no-pager
```

## Branch Workflow

- Branch off `main` using the Jira story key, for example `T5-26-add-new-columns-field-functionality`.
- Open a pull request into `main` when the story is ready for review.
- Fill in the maintainability PR template, get at least one teammate's review, and wait for a
  passing CI check before merging.
- Prefer **Squash and merge** so `main` keeps one clear commit per story.

## Deployment

The application is hosted on Heroku and deploys from this repository.

**Deploying an update**

1. Confirm the change is merged into `main` and that its CI checks passed.
2. Open the Heroku dashboard, select the app, then the **Deploy** tab.
3. Under **Manual deploy**, confirm the branch is `main` and choose **Deploy Branch**.
4. Watch the build log for the release phase. Database changes appear as `migrated` lines.
5. Open the site and confirm it loads and that the change is present.

`Procfile` runs `rails db:migrate` in the release phase, before the new version goes live. If a
migration fails, Heroku cancels the release and keeps the previous version running, so the site
stays up but still runs the old code. Always confirm the deploy actually succeeded rather than
assuming the deployed commit matches `main`.

**Setting up a new Heroku app**

1. Create the app and attach the **Heroku Postgres** add-on. `DATABASE_URL` is set automatically.
2. Under **Settings → Reveal Config Vars**, add `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`.
3. Add the new app's callback URL to the Google OAuth client as an authorized redirect URI.
4. Connect the app to this GitHub repository and deploy `main`.
5. Restart the dynos after any config var change (**More → Restart all dynos**). A new value does
   not always take effect until the application restarts, and sign-in keeps failing with an
   `invalid_client` error until it does.

No code change is required for a new database. All four database configurations in
`config/database.yml` read from `DATABASE_URL`.

**Recovering the application**

- **Alumni records lost or wrong:** stop further edits, open **Resources → Heroku Postgres →
  Durability**, find a backup from before the problem, and restore it with Heroku PGBackups. This
  replaces current data, including anything entered after that backup was taken. Check the record
  count before telling anyone the directory is usable again.
- **Site down or a deploy broke it:** open the **Activity** tab, find the last release that
  worked, and choose **Roll back to here**. If it is still down, open **More → View logs**.

Take a manual backup before any bulk change, including a large CSV import. Rolling back code is
quick; data that was never backed up cannot be recovered.

## CI/CD

**Continuous integration.** A GitHub Actions workflow (`.github/workflows/ci.yml`) runs on every
push and every pull request:

| Job | Command |
|---|---|
| Security scan (Ruby) | `bundle exec brakeman --no-pager` |
| Security scan (JavaScript) | `bin/importmap audit` |
| Lint | `bin/rubocop -f github` |
| Tests | `bin/rails db:test:prepare` then `bundle exec rspec` |

The test job runs against a PostgreSQL service container.

> **GitHub Actions is currently disabled for the course organization, so this workflow does not
> run.** Until it is re-enabled, the four checks above are run locally before a merge, and their
> results are recorded with the release evidence.

**Continuous deployment.** Deploys are performed manually from the Heroku **Deploy** tab so that a
release is always a deliberate action. Database migrations run automatically in the release phase.

## Configuration Inventory

| Component | Value | Where to check |
|---|---|---|
| Staging app | https://task-staging-d0b090ab9d94.herokuapp.com/ | Heroku dashboard |
| Production app | https://task-alumni-records-192215e708c5.herokuapp.com/ | Heroku dashboard |
| Ruby | 3.4.6 | `.ruby-version` |
| Rails | 8.1.4.1 | `Gemfile.lock` |
| Database | Heroku Postgres | Heroku, Resources tab |
| Web server | Puma | `Procfile` |
| Sign-in | Google OAuth 2.0, `tamu.edu` only | Google Cloud Console |
| Source repository | `FA26-CSCE431-software-engineering/TASK-501` | GitHub |

Authorized owners for each item, and the status of transferring them to TASK, are recorded in the
maintenance documentation listed under [Documentation](#documentation). No passwords, keys or
secret values are stored in this repository; they live only in the Heroku config vars and the
Google Cloud Console.

## Known Limitations

- **Sign-in depends on a Google Cloud project that TASK does not own.** The OAuth client lives in
  a personal Google Cloud project. If that account closes or the credentials are revoked, nobody
  can sign in to either application until a new OAuth client is registered under a
  TASK-controlled account and `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` are replaced. Public
  browsing keeps working; administrative access does not. Transfer is tracked and outstanding.
- **The source repository is not owned by TASK.** The code is held in the course GitHub
  organization, which TASK cannot access. Transferring it, or creating a TASK-owned repository
  and reconnecting Heroku, is outstanding.
- **The TASK organizational address cannot sign in.** `tasktamu@tamu.edu` owns the Heroku
  application but has no Google identity, so administrative access is held by approved individual
  `tamu.edu` accounts. Add an incoming officer at `/admin_emails` before removing an outgoing
  one; the application refuses to remove the last remaining administrator.
- **Custom field types are not validated on the server.** A field whose type is Number selects a
  numeric input in the browser, but a request that bypasses the browser can store text in it.
- **Custom fields cannot be searched or sorted** the way the built-in columns can.

## Documentation

Project documentation is kept in the team's Microsoft Teams channel, in the **Turnover** folder:

https://tamucs.sharepoint.com/:f:/r/teams/Team-FA26CSCE431500SOFTWAREENGINEERING-TASK-501/Shared%20Documents/Turnover

Teams is the authoritative location. Working copies may exist elsewhere, but do not link to them
from this README or from any handoff document; the customer should only ever be pointed at Teams.

- Maintenance and configuration documentation (deployment, recovery, ownership): Turnover folder
- Project Turnover Notebook: Turnover folder
- Deployment Support Plan: Turnover folder
- In-app help: available from the **Help** menu on any page, with separate guides for members and executives

Access to the Turnover folder requires membership in the course Teams channel. A TASK officer who
is not in the channel should be sent a copy of the documents directly rather than the link above.

External references:

- Ruby on Rails Guides: https://guides.rubyonrails.org/
- RSpec Rails: https://rspec.info/
- OmniAuth Google OAuth2: https://github.com/zquestz/omniauth-google-oauth2
- Dotenv: https://github.com/bkeepers/dotenv
- Heroku Config Vars: https://devcenter.heroku.com/articles/config-vars
- Heroku PGBackups: https://devcenter.heroku.com/articles/heroku-postgres-backups
- Docker documentation: https://docs.docker.com/

## Support

Members and executives should first open the in-app **Help** menu, which has step-by-step guides
for both roles.

Problems with the application should be reported by email to the maintainer named under
[Contact](#contact). Note what you were doing, what you expected, what happened instead, and the
time it happened. For an outage, the Heroku **Activity** tab shows whether a recent release caused
it.

While the repository is held in the course GitHub organization, TASK cannot open its issue
tracker, so email is the supported reporting channel.

**Course support for this project ends on November 23, 2026.** Until that date, the team named
below is available to answer questions, fix defects, and walk a TASK officer through any procedure
in the maintenance documentation. After that date the application and its documentation are
TASK's responsibility, and the team should not be relied on for configuration changes,
deployments, or recovery. Anything TASK needs explained in person should be scheduled before
November 23.

## Contact

| Name | Role | Email |
|---|---|---|
| Alfredo Jimenez | Scrum Master, maintainer | ajimenez2004@tamu.edu |
| Nicole Weiss | Developer | nweiss1208@tamu.edu |
| Daniel Trinh | Developer | danielbaowen@tamu.edu |
| Minh Nguyen | Developer | mhnguyen@tamu.edu |
| Grant Gallun | Developer | grant.gallun@tamu.edu |

**Customer:** Mayra Luna, Executive Director, TASK Consulting — luna1007@tamu.edu, tasktamu@tamu.edu

## Credits and Acknowledgements

- **Development team:** Alfredo Jimenez, Nicole Weiss, Daniel Trinh, Minh Nguyen, Grant Gallun
- **Client:** TASK Consulting, Texas A&M University
- **Course:** CSCE 431 Software Engineering, Texas A&M University
- **Docker image:** `paulinewade/csce431:sp26v1`

### AI Use

- Claude (Anthropic) was used during development to assist with code review, test design,
  documentation and debugging. All generated code and documentation was reviewed, tested and
  accepted by the team before being merged.
- *(Team: add any other AI tools used, such as code completion assistants, and what they were used
  for, or state that none were used.)*
