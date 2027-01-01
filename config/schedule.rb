set :bundle_command, '~/.rbenv/shims/bundle exec'
set :path, File.join(ENV['APP_DEPLOY_PATH'], 'current')
set :output, File.join(ENV['APP_DEPLOY_PATH'], 'shared/log/cron.log')

set :chronic_options, hours24: true

# Example:
#
# every 2.hours do
#   command "/usr/bin/some_great_command"
#   runner "MyModel.some_method"
#   rake "some:great:rake:task"
# end
#
# Learn more: http://github.com/javan/whenever

every :sunday, at: '5' do
  rake 'processing:parkzhrun'
end

every :sunday, at: '5:30' do
  rake 'sitemap:create'
end
