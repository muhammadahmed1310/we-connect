# frozen_string_literal: true

# config valid for current version and patch releases of Capistrano
lock '~> 3.19.1'
require 'dotenv'
Dotenv.load
set :application, 'we-connect'
set :repo_url, 'https://github.com/muhammadahmed1310/we-connect.git'
set :git_http_username, ENV['GIT_HTTP_USERNAME']
set :git_http_password, ENV['GIT_HTTP_PASSWORD']

set :branch, 'main'

set :deploy_to, '/var/www/wehub'

append :linked_dirs, 'log', 'tmp/pids', 'tmp/cache', 'tmp/sockets', 'public/assets', 'public/system',
       'storage'

set :local_user, -> { 'ubuntu' }
set :ssh_options, { keys: %w[~/.ssh/womenemerging] }

set :keep_releases, 5

# Always compile assets on the server via capistrano-rails
# (`require "capistrano/rails/assets"` in Capfile → deploy:assets:precompile).
# Do not publish a release from a raw git archive/scp — that skips precompile
# and breaks site JS (Actions / Add Filters). Use bin/deploy only.
#
# Extra safety nets live in lib/capistrano/tasks/verify_assets.rake:
#   - after assets:precompile → verify digested files exist
#   - after deploy:finished  → HTTP-check application.js (rollback on failure)

# Tag build disabled for recovery deploy — re-enable after site is back up.
# namespace :deploy do
#   before :starting, :tag_build do
#     run_locally do
#       with rails_env: :development do
#         rake 'builds:tag_build'
#       end
#     end
#   end
# end
