.PHONY: build test run package website-install website-dev website-generate

build:
	swift build

test:
	swift test

run:
	swift run

package:
	./scripts/package-app.sh

website-install:
	cd docs/website && pnpm install

website-dev:
	cd docs/website && pnpm dev

website-generate:
	cd docs/website && pnpm generate
