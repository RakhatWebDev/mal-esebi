SUPABASE_VERSION = 3.8.0
DENO_VERSION = 2.9.10

.PHONY: setup gen lint lint-functions test test-db test-server build-web test-web run-web

setup:
	cd app && flutter pub get
	$(MAKE) gen
	cd ml && uv sync

# Models, tables and JSON. The output is not committed.
gen:
	cd app && dart run build_runner build

lint:
	cd app && dart format --output=none --set-exit-if-changed lib test && flutter analyze
	cd ml && uv run ruff check . && uv run ruff format --check .
	$(MAKE) lint-functions

# The functions of the server, backend/supabase/functions/.
lint-functions:
	cd backend/supabase/functions && npx -y deno@$(DENO_VERSION) fmt --check
	cd backend/supabase/functions && npx -y deno@$(DENO_VERSION) lint
	cd backend/supabase/functions && for name in sync_push sync_pull; do \
		npx -y deno@$(DENO_VERSION) check --no-lock --config $$name/deno.json $$name/index.ts \
			|| exit 1; \
	done

test:
	cd app && flutter test
	cd ml && uv run pytest -q

# Starts a local Supabase database in Docker and leaves it running.
test-db:
	cd backend && npx -y supabase@$(SUPABASE_VERSION) db start
	cd backend && npx -y supabase@$(SUPABASE_VERSION) db reset --local
	cd backend && npx -y supabase@$(SUPABASE_VERSION) test db

# Runs app/test/server/ with the whole local server, and leaves it running. When
# only the database runs, `start` does not add the rest, hence `stop`.
test-server:
	cd backend && npx -y supabase@$(SUPABASE_VERSION) stop
	cd backend && npx -y supabase@$(SUPABASE_VERSION) start \
		-x realtime,studio,imgproxy,logflare,vector,supavisor,postgres-meta,mailpit
	cd backend && npx -y supabase@$(SUPABASE_VERSION) db reset --local
	cd app && env $$(cd ../backend && npx -y supabase@$(SUPABASE_VERSION) status -o env \
		| grep -E '^(API_URL|PUBLISHABLE_KEY)=' | tr -d '"') \
		flutter test --run-skipped test/server

# Engine files are bundled so the app does not depend on Google servers.
build-web:
	cd app && flutter build web --release --no-web-resources-cdn
	cd app && dart run tool/offline_files.dart build/web

# Opens the web build in Chrome, also without a network.
test-web:
	cd app/test_web && npm ci --silent && npm test

run-web:
	cd app && flutter run -d chrome --no-web-resources-cdn
