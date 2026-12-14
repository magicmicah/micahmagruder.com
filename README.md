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

## Editor attachments

Post bodies and page content use Action Text direct uploads. Both the JSON request and same-origin Disk PUT require a signed-in editor session. New files may be JPEG, PNG, GIF, WebP or PDF, from 1 byte through 10 MiB. The server ignores client analysis metadata, checks the exact byte count and Marcel signature without filename hints, and uses Disk checksum verification. Signature detection does not guarantee safe or decodable content. Keep an ingress body limit appropriate for these uploads since the web server may buffer requests before Rails runs. Revisit verification before switching away from Disk.

Following [Rails authenticated controllers](https://guides.rubyonrails.org/active_storage_overview.html#authenticated-controllers), the app replaces the default routes. Compare config/routes/storage.rb with the gem when upgrading Rails. Existing attachments retain their URLs and are exempt from new upload limits. Anonymous downloads require a saved embed in a visible post or any page (including pages outside navigation). Draft-only and unattached files require login. A shared file remains public while any public embed exists. This applies to proxies, redirects, variants and Disk reads. Invalidate any previously cached public proxy responses at rollout. Already downloaded copies cannot be revoked.

### Abandoned uploads

Run migrations before enabling cleanup. Schedule `bin/rails storage:cleanup` daily in the deployed app with the production database and persistent storage volume mounted. This requires an external scheduler because the app has no active recurring worker. Review old unattached blobs and back up storage before the first run. Manually pasted URLs without Active Storage attachment rows do not count as references. Convert any such links to saved embeds first.

The task selects unattached blobs older than seven days from creation. Save editor drafts within that window. A locked recheck and the PostgreSQL foreign key preserve committed attachments. If deletion commits first, a late editor save may require reuploading. Pending file deletions are committed with blob removal and retried on the next run, including after interruption. Monitor nonzero exits and the pending_storage_deletions table. Keep Rails-generated keys unique and never reuse deleted keys.
