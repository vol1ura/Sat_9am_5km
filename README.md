[![Quality&Tests](https://github.com/vol1ura/Sat_9am_5km/actions/workflows/rubyonrails.yml/badge.svg)](https://github.com/vol1ura/Sat_9am_5km/actions/workflows/rubyonrails.yml)
[![CodeQL](https://github.com/vol1ura/Sat_9am_5km/actions/workflows/codeql.yml/badge.svg)](https://github.com/vol1ura/Sat_9am_5km/actions/workflows/codeql.yml)
[![Code Coverage](https://qlty.sh/gh/vol1ura/projects/Sat_9am_5km/coverage.svg)](https://qlty.sh/gh/vol1ura/projects/Sat_9am_5km)
[![Maintainability](https://qlty.sh/gh/vol1ura/projects/Sat_9am_5km/maintainability.svg)](https://qlty.sh/gh/vol1ura/projects/Sat_9am_5km)

[![GPLv3 license](https://img.shields.io/badge/License-GPLv3-blue.svg)](http://perso.crans.org/besson/LICENSE.html)
![Contributions](https://img.shields.io/badge/Contributions-Welcome-brightgreen)
![Website](https://img.shields.io/website?down_color=red&down_message=failed&up_color=blue&up_message=online&url=https%3A%2F%2Fs95.ru)

# Sat 9am 5km

Run events system

## Maintenance

Reset Postgres stats with:

```sql
SELECT pg_stat_statements_reset();
```

## Development

Create `deploy/.env` file:
```shell
cp ./deploy/.env.example ./deploy/.env
```

The development web container runs as `app` (UID/GID `1000:1000` by default).
On native Linux with rootful Docker, if your checkout has different IDs, set
them **before** the first build and keep them the same when running Compose:

```sh
export S95_UID="$(id -u)" S95_GID="$(id -g)"
```

When upgrading from the old root container, repair any root-owned generated
files that the app needs to write. A root-owned `log/development.log` can
prevent Rails from booting. For example, on native Linux:

```sh
sudo chown "$(id -u):$(id -g)" log/development.log
```

Only fix files that need it. Check `tmp`, `storage`, and `app/assets/builds`
if a write still fails. Use `make yarn` to populate the shared
`node_modules` volume. If you later change UID/GID, recreate only that JS
cache volume, not the PostgreSQL or Redis volumes.

Keep deployment SSH keys outside the checkout and deploy from the host or CI.
The checkout is mounted into the container, even without a separate SSH mount.

To build project install `Docker` and execute
```shell
make build
make ash
# in docker container
rails credentials:edit --environment test
rails db:prepare
rails db:environment:set RAILS_ENV=test
# run tests
rspec
```

Now you can run it

```shell
make
```

For locale switching functionality set `RAILS_DEVELOPMENT_HOSTS` in `deploy/.env`. For example:
```
RAILS_DEVELOPMENT_HOSTS=local.app.ru,local.app.rs,local.app.by
```
and add these hosts to `/etc/hosts` to bind them to localhost
```
127.0.0.1       local.app.rs
127.0.0.1       local.app.by
127.0.0.1       local.app.ru
```

After that you can access the site with different locales:
- [http://local.app.rs:3000](http://local.app.rs:3000)
- [http://local.app.by:3000](http://local.app.by:3000)
- [http://local.app.ru:3000](http://local.app.ru:3000)

### Additional services
- Admin panel [http://localhost:3000/admin](http://localhost:3000/admin)
- Email previews [http://localhost:3000/rails/mailers](http://localhost:3000/rails/mailers)
- Bug tracker [Rollbar.com](https://app.rollbar.com/a/Urka/fix/items)
- Sidekiq [WebUI](https://s95.ru/sidekiq) for admin users
- Rails Performance [dev](http://localhost:3000/app_performance/) or [prod](https://s95.ru/app_performance/) for admin users
- Postgres Performance [dev](http://localhost:3000/pg_stats) or [prod](https://s95.ru/pg_stats)
- Active Storage Dashboard [dev](http://localhost:3000/storage) or [prod](https://s95.ru/storage)
- Uptime monitor [UptimeRobot](https://dashboard.uptimerobot.com/monitors/797544445)

## Server setup

To install web application on Ubuntu server run

1. Install dependencies:
```
sudo apt-get install -y libyaml-dev
```

2. Install Rust to build Ruby with YJIT on the next step
```
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
rustc --version
```

3. Install `rbenv` using [rbenv-installer](https://github.com/rbenv/rbenv-installer#rbenv-installer)
```
# or just update
git -C ~/.rbenv/plugins/ruby-build pull --ff-only
```

4. Then install Ruby
```
RUBY_CONFIGURE_OPTS="--enable-yjit --disable-install-doc" rbenv install 3.4.13
RBENV_VERSION=3.4.13 rbenv exec ruby --yjit -v
rbenv global 3.4.13
ruby --yjit -e 'p RubyVM::YJIT.enabled?'
```
