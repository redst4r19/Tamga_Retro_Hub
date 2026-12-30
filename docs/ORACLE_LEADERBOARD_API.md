# Tanga Retro Hub — Oracle Cloud Leaderboard API Specification

This document defines the REST API contract implemented by `OracleCloudLeaderboardClient` (`lib/core/network/leaderboard_api.dart`) to power **Global (Worldwide)** and **Country (National)** rankings across Tanga Retro Hub games (starting with `canyon_strike`).

---

## 1. Security & Request Signing

Every request must include HMAC-SHA256 authentication headers (and optional JWT Bearer token):

| Header | Description |
| --- | --- |
| `Content-Type` | `application/json` |
| `Authorization` | `Bearer <jwt>` (optional/recommended per-player token) |
| `X-Tamga-Timestamp` | UTC Unix epoch timestamp in seconds (reject if drift > 300s) |
| `X-Tamga-Nonce` | 32-char random hex nonce (reject replays within 5 min window) |
| `X-Tamga-Signature` | Lowercase hex HMAC-SHA256 of canonical string |

### Canonical String Format

```text
METHOD\n
PATH\n
TIMESTAMP\n
NONCE\n
SHA256_HEX(UTF8(BODY))
```

- `PATH` is the URL path **without** the query string (e.g., `/v1/games/canyon_strike/leaderboard`).
- For `GET` requests, `BODY` is the empty string `""`.
- Flutter build-time flags to enable live cloud sync:

```bash
flutter build appbundle --release \
  --dart-define=TAMGA_API_BASE_URL=https://api.example.com \
  --dart-define=TAMGA_HMAC_SECRET=<secret> \
  --dart-define=TAMGA_API_JWT=<optional_jwt>
```

---

## 2. Endpoints

### `GET /v1/games/{gameId}/leaderboard`

Returns ranked pilot scores scoped worldwide or filtered by country.

**Query Parameters:**

| Name | Required | Example | Description |
| --- | --- | --- | --- |
| `scope` | Yes | `global` or `country` | Ranking scope |
| `country` | If `scope=country` | `TR` | Uppercase ISO 3166-1 alpha-2 country code |
| `limit` | No | `50` | Max leaderboard rows (default `50`, cap `100`) |
| `playerId` | No | `a1b2c3...` | Anonymous installation/player ID used to populate `playerEntry` |

**Response (`200 OK`):**

```json
{
  "scores": [
    {
      "gameId": "canyon_strike",
      "playerId": "9f8e7d6c5b4a3210",
      "playerName": "ACE",
      "countryCode": "TR",
      "score": 14800,
      "sector": 4,
      "rank": 1,
      "achievedAt": "2026-12-30T21:15:00.000Z"
    }
  ],
  "playerEntry": {
    "gameId": "canyon_strike",
    "playerId": "0123456789abcdef",
    "playerName": "VIPER",
    "countryCode": "TR",
    "score": 9200,
    "sector": 3,
    "rank": 14,
    "achievedAt": "2026-12-30T21:18:00.000Z"
  },
  "totalPlayers": 1248
}
```

*(A bare JSON array `[...]` of `ScoreEntry` objects is also accepted by the Flutter client.)*

---

### `POST /v1/games/{gameId}/scores`

Submits a completed run score for verification and persistence.

**Request Body:**

```json
{
  "gameId": "canyon_strike",
  "playerId": "0123456789abcdef",
  "playerName": "VIPER",
  "countryCode": "TR",
  "score": 9200,
  "sector": 3,
  "achievedAt": "2026-12-30T21:18:00.000Z",
  "synced": false
}
```

**Response (`200 OK` / `201 Created`):**

Returns the persisted `ScoreEntry` JSON including the server-computed `rank`.

---

## 3. Recommended Database Schema (PostgreSQL / Oracle Autonomous DB)

```sql
CREATE TABLE leaderboard_scores (
  id           BIGSERIAL PRIMARY KEY,
  game_id      VARCHAR(48)  NOT NULL,
  player_id    VARCHAR(64)  NOT NULL,
  player_name  VARCHAR(24)  NOT NULL,
  country_code CHAR(2)      NOT NULL,
  score        INTEGER      NOT NULL CHECK (score >= 0),
  sector       INTEGER      NOT NULL CHECK (sector >= 1),
  achieved_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  created_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- Fast worldwide top-N query
CREATE INDEX idx_leaderboard_global
  ON leaderboard_scores (game_id, score DESC, achieved_at ASC);

-- Fast national/country top-N query
CREATE INDEX idx_leaderboard_country
  ON leaderboard_scores (game_id, country_code, score DESC, achieved_at ASC);

-- Per-player best lookup
CREATE INDEX idx_leaderboard_player
  ON leaderboard_scores (game_id, player_id, score DESC);
```

### Example Ranking Queries

- **Global Top 50:**
  ```sql
  SELECT
    game_id, player_id, player_name, country_code, score, sector, achieved_at,
    ROW_NUMBER() OVER (ORDER BY score DESC, achieved_at ASC) AS rank
  FROM leaderboard_scores
  WHERE game_id = $1
  ORDER BY score DESC, achieved_at ASC
  LIMIT $2;
  ```
- **Country Top 50:**
  ```sql
  SELECT
    game_id, player_id, player_name, country_code, score, sector, achieved_at,
    ROW_NUMBER() OVER (ORDER BY score DESC, achieved_at ASC) AS rank
  FROM leaderboard_scores
  WHERE game_id = $1 AND country_code = $2
  ORDER BY score DESC, achieved_at ASC
  LIMIT $3;
  ```
