FROM ruby:3.4.13-alpine

RUN apk --no-cache add \
    build-base postgresql-dev nodejs yarn git \
    tzdata vim openssh vips-dev yaml-dev curl

# Russian locale settings
ENV LANG ru_RU.UTF-8
# ENV LANGUAGE ru_RU.UTF-8
# ENV LC_ALL ru_RU.UTF-8

WORKDIR /tmp
RUN gem install bundler --version=2.4.10 --no-doc
COPY Gemfile* .
RUN bundle install

ARG S95_UID=1000
ARG S95_GID=1000
RUN set -eu; \
    case "$S95_UID" in ''|*[!0-9]*) exit 1 ;; esac; \
    case "$S95_GID" in ''|*[!0-9]*) exit 1 ;; esac; \
    test "$S95_UID" -gt 0; test "$S95_GID" -gt 0; \
    group="$(getent group "$S95_GID" | cut -d: -f1)"; \
    if [ -z "$group" ]; then group=app; addgroup -g "$S95_GID" "$group"; fi; \
    adduser -D -u "$S95_UID" -G "$group" app

WORKDIR /usr/src
COPY . .
RUN mkdir -p node_modules && touch node_modules/.keep && chown "app:$S95_GID" node_modules node_modules/.keep

ENV HOME=/home/app
USER app

EXPOSE 3000

HEALTHCHECK --interval=600s --timeout=30s --start-period=30s --retries=3 \
  CMD curl -f http://localhost:3000/up || exit 1

CMD ["rails", "server", "-b", "0.0.0.0", "-p", "3000"]
