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

## Bookmark URLs

Bookmarks require an absolute HTTP or HTTPS URL with a valid DNS hostname,
localhost name, or IPv4/IPv6 address. ASCII hostname labels, including punycode,
may contain internal hyphens; a trailing DNS dot is accepted. Raw whitespace and
ASCII control characters are rejected, and values are stored without trimming
or rewriting. Browser and JSON writes share the model validator.

Existing rows are not rewritten. A legacy URL that fails validation is displayed
as text, and its URL must be corrected before saving edits. The repository's
bookmark seeds use ordinary HTTPS URLs; production rows should be checked on a
protected database copy before rollout, without logging their URLs:

```ruby
Link.find_each { |link| puts link.id unless link.http_url }
```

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

Before rollout, use a protected database copy with matching signing configuration and a backup of the storage volume. Run `bin/rails storage:inventory` against that copy. This read-only scan lists record IDs and fields, omitting signed URLs. It checks Action Text bodies, legacy post/page HTML and link URLs/comments for standard blob, representation and Disk paths. Normal signed Trix embeds are excluded. Review static templates, external links, custom paths and encoded URLs separately. The scan cannot establish whether every reference outside these fields is safe.

Review each result before changing access or enabling cleanup. In a copy, replace standalone links with uploaded embeds in the appropriate editor, respecting draft visibility. For a bookmark, link to the containing public page or post. Recover originals from backup if the link has expired. Save and reopen each edit, check the embed and its preview as an editor, then verify signed-out access to public content and denial for draft-only files. Rerun the inventory and resolve or account for every remaining hit, including obsolete HTML. Apply reviewed conversions through the normal release process before enabling the new routes. A standalone URL alone neither authorizes anonymous access nor protects a blob from cleanup.

Run migrations before cleanup. Schedule `bin/rails storage:cleanup` daily in the deployed app with the production database and persistent storage volume mounted. This requires an external scheduler because the app has no active recurring worker. Monitor nonzero exits and pending_storage_deletions. Keep Rails-generated keys unique and never reuse deleted keys.

The task selects unattached blobs older than seven days from creation. Save editor drafts within that window. Clearing a body detaches stale rows without purging shared files. The sweep also rechecks old empty bodies under lock. Downloads verify signed embeds in the current body and cleanup checks for saved references even if an embed row is missing. Nonempty inconsistent bodies should be reviewed and resaved. A locked recheck and the PostgreSQL foreign key preserve committed attachments. If deletion commits first, a late editor save may require reuploading.

Disk writes stage at most the declared size plus one byte alongside the final file under the blob lock. Only a verified upload is renamed into place. A retry replaces an incomplete file and reuses an identical valid one. A crash can leave a staging file until retry or cleanup. Cleanup records pending file deletions in the same transaction as blob removal. Failed variant directory removal keeps that record for another pass. Detached tracked previews and variants become eligible for their own retention sweep.

Run `bin/rails test` with PostgreSQL and libvips, then `bin/rails test test/system/editor_uploads_test.rb` with Chrome and ChromeDriver to exercise Trix. The browser test loads the normal import map, including its external highlight.js dependency.
