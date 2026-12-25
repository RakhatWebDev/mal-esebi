.PHONY: setup lint test build-web run-web

setup:
	cd app && flutter pub get
	cd ml && uv sync

lint:
	cd app && dart format --output=none --set-exit-if-changed lib test && flutter analyze
	cd ml && uv run ruff check . && uv run ruff format --check .

test:
	cd app && flutter test
	cd ml && uv run pytest -q

# Engine files are bundled so the app does not depend on Google servers.
build-web:
	cd app && flutter build web --release --no-web-resources-cdn

run-web:
	cd app && flutter run -d chrome --no-web-resources-cdn
