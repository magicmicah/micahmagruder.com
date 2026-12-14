# README

This README would normally document whatever steps are necessary to get the application up and running.

Things you may want to cover:

* Ruby version
Install Ruby 4.0.10 and run `bundle install` with Bundler 4.0.20. The Gemfile, CI and Kamal Deploy read `.ruby-version`. Keep the Dockerfile default in sync when upgrading Ruby.

* System dependencies
Need postgres installed

* Configuration

* Database creation

* Database initialization

## Running the tests

Install PostgreSQL and libvips. Use a local PostgreSQL role with permission to
create databases. Rails uses the dedicated database `mmsite_test` and ignores
`DATABASE_URL` for tests. The default connection uses your local socket and
OS username. For a different local setup, set `PGHOST`, `PGPORT`, `PGUSER`
and `PGPASSWORD` as needed. Check these point to a disposable local cluster
before preparing the test database.

```sh
RAILS_ENV=test bin/rails db:test:prepare test
```

## CI and deployment

The `ci` job checks Kamal, Brakeman, Ruby and importmap advisories, RuboCop
and Rails against PostgreSQL 17. Pull requests test GitHub's merge commit.
Main pushes and manual runs on the main branch deploy only after that run's
`ci` succeeds. Both jobs check out the event SHA. Manual runs on other
refs run CI only.

After the workflow has run on main, add a main ruleset requiring pull requests
and the GitHub Actions status check `ci` from **CI and Kamal Deploy**.
Require branches to be up to date, block force pushes and deletions, and
restrict bypasses. Leave `deploy` and the path-filtered Docker check
`production` optional because they don't run on every PR.

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

kamal proxy boot_config set --http-port 4444 --https-port 4445
kamal setup
kamal deploy

* ...
