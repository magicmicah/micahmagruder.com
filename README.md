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

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

kamal proxy boot_config set --http-port 4444 --https-port 4445
kamal setup
kamal deploy

* ...
