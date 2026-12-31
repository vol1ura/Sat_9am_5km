# S95 — Saturday 9 AM 5 km run events system

S95 is a web application for managing community 5 km run events. It covers event schedules, athlete profiles and results, ratings, clubs, achievements, volunteering, and related content.

## Local development

This project runs in Docker. Do not run Ruby, Bundler, Rails, Node, or Yarn directly on the host. Use the `Makefile` targets, or run commands inside the `web` container.

- First-time setup: follow [README.md](README.md), including creating `deploy/.env` and preparing the test database. `make build` rebuilds the image.
- Run specs inside the container: `docker compose exec -T web bundle exec rspec`.

Before finishing a task, run the relevant specs and `make checkup` with the services running.

## Coding principles

- Less code is better code. No code is best code. Prefer simpler solutions and removing unnecessary code.
- If you see how to reduce code (DRY, abstract, simplify), suggest it. Do not make unrelated refactors unless asked.
- Comments are meant to hide bad code; write self-documenting code instead. Don't add comments that merely restate the code — prefer clear naming over explanatory comments.
- Do not overengineer code to compensate for configuration mistakes. Manage configuration and environment variables wisely.

## Localization

- Keep all translations in sync. When adding, changing, or removing localized text, update every locale file under `config/locales/` for every supported locale, including `active_admin.*` and `devise.*` files when applicable.
- Keep the same keys and structure across locale files.
