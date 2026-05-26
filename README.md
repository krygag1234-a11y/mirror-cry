# mirror-cry

Зеркало источников, которые не открываются из России без VPN, для нужд [Olc-cost-l](https://github.com/krygag1234-a11y/Olc-cost-l):

| Источник | Что зеркалится | Где брать |
|----------|----------------|-----------|
| [gitlab.torproject.org/.../webtunnel](https://gitlab.torproject.org/tpo/anti-censorship/pluggable-transports/webtunnel) | исходники + prebuilt `webtunnel-client` для linux-amd64 | [Releases / latest](https://github.com/krygag1234-a11y/mirror-cry/releases/latest) |

Зеркалирование — через GitHub Actions, cron еженедельно + по запросу. Никаких форков, никакой модификации кода; tar.gz + sha256.

## Использование на RU VPS

```bash
# Прямая загрузка готового бинарника (не зависит от gitlab.torproject.org)
curl -fsSL -o /usr/bin/webtunnel-client \
  https://github.com/krygag1234-a11y/mirror-cry/releases/latest/download/webtunnel-client-linux-amd64
chmod 755 /usr/bin/webtunnel-client

# Sha256
curl -fsSL https://github.com/krygag1234-a11y/mirror-cry/releases/latest/download/webtunnel-client-linux-amd64.sha256
```

В скриптах Olc-cost-l (`scripts/lib-webtunnel-build.sh`) этот url — **первая** попытка, дальше fallback на gitlab tarball, затем git clone.

## Принцип

- Никакого приватного / специфичного для проекта кода — только дублирование общедоступных upstream.
- Лицензии исходных проектов сохраняются (см. их `LICENSE`).
- Worker автоматически вытягивает новые версии и публикует релиз `webtunnel-YYYYMMDD-<short_sha>`.
