SWIFT ?= swift
PREFIX ?= $(HOME)/.local
LABEL ?= dev.alejgr.rectangled
SIGN_IDENTITY ?= -
PROCESS_TYPE ?= Interactive
DOMAIN ?= gui/$(shell id -u)
LAUNCH_AGENTS_DIR ?= $(HOME)/Library/LaunchAgents
PLIST = $(LAUNCH_AGENTS_DIR)/$(LABEL).plist
JOB = $(DOMAIN)/$(LABEL)
INSTALL_PREFIX = $(if $(filter /%,$(PREFIX)),$(PREFIX),$(CURDIR)/$(PREFIX))
BIN = $(INSTALL_PREFIX)/bin/rectangled
SIGNED = .build/signed/rectangled

CLT_CPP_FLAGS = $(if $(filter /Library/Developer/CommandLineTools,$(shell xcode-select -p)),-Xcxx -isystem -Xcxx "$(shell xcrun --show-sdk-path)/usr/include/c++/v1")

.PHONY: build test example check-example sign install install-service restart uninstall-service status logs bench bench-dev

build:
	$(SWIFT) build --product rectangled -c release -Xswiftc -Osize -Xlinker -dead_strip $(CLT_CPP_FLAGS)

test:
	@toolchain="$$(xcode-select -p)"; \
	plugin="$$toolchain/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"; \
	set -- --disable-xctest; \
	if [ "$$toolchain" = "/Library/Developer/CommandLineTools" ] && [ -f "$$plugin" ]; then \
		set -- "$$@" -Xswiftc -load-plugin-library -Xswiftc "$$plugin"; \
	fi; \
	$(SWIFT) test $(CLT_CPP_FLAGS) "$$@"

example:
	@temporary=$$(mktemp ./config.example.toml.XXXXXX) || exit 1; \
	trap 'rm -f "$$temporary"' EXIT; \
	$(SWIFT) run -c release $(CLT_CPP_FLAGS) GenerateTemplate > "$$temporary" && \
	chmod 644 "$$temporary" && mv "$$temporary" config.example.toml

check-example:
	@temporary=$$(mktemp ./config.example.toml.XXXXXX) || exit 1; \
	trap 'rm -f "$$temporary"' EXIT; \
	$(SWIFT) run -c release $(CLT_CPP_FLAGS) GenerateTemplate > "$$temporary" && \
	diff -u config.example.toml "$$temporary"

sign: build
	install -d "$(dir $(SIGNED))"
	strip -o "$(SIGNED)" .build/release/rectangled
	codesign --force --identifier dev.alejgr.rectangled --sign "$(SIGN_IDENTITY)" "$(SIGNED)"

install: sign
	install -d "$(INSTALL_PREFIX)/bin" "$(INSTALL_PREFIX)/share/rectangled"
	@temporary=$$(mktemp "$(BIN).XXXXXX") || exit 1; \
	trap 'rm -f "$$temporary"' EXIT; \
	install -m 755 "$(SIGNED)" "$$temporary" && mv -f "$$temporary" "$(BIN)"
	install -m 644 LICENSE NOTICE.md "$(INSTALL_PREFIX)/share/rectangled/"

install-service: install
	install -d "$(LAUNCH_AGENTS_DIR)"
	@set -e; \
	temporary=$$(mktemp "$(PLIST).XXXXXX"); \
	backing=$$(mktemp "$(PLIST).previous.XXXXXX"); \
	trap 'rm -f "$$temporary" "$$backing"' EXIT; \
	install -m 644 packaging/dev.alejgr.rectangled.plist "$$temporary"; \
	plutil -replace Label -string "$(LABEL)" "$$temporary"; \
	plutil -replace ProgramArguments -array "$$temporary"; \
	plutil -insert ProgramArguments.0 -string "$(BIN)" "$$temporary"; \
	plutil -replace ProcessType -string "$(PROCESS_TYPE)" "$$temporary"; \
	plutil -lint "$$temporary"; \
	if [ -f "$(PLIST)" ]; then install -m 644 "$(PLIST)" "$$backing"; fi; \
	was_loaded=0; \
	if launchctl print "$(JOB)" >/dev/null 2>&1; then \
		launchctl bootout "$(JOB)"; was_loaded=1; \
	fi; \
	mv -f "$$temporary" "$(PLIST)"; \
	if ! launchctl bootstrap "$(DOMAIN)" "$(PLIST)"; then \
		if [ -s "$$backing" ]; then \
			mv -f "$$backing" "$(PLIST)"; \
			if [ "$$was_loaded" = 1 ]; then launchctl bootstrap "$(DOMAIN)" "$(PLIST)"; fi; \
		else rm -f "$(PLIST)"; fi; \
		exit 1; \
	fi

restart:
	launchctl kickstart -k "$(JOB)"

uninstall-service:
	@if launchctl print "$(JOB)" >/dev/null 2>&1; then launchctl bootout "$(JOB)" || exit 1; fi
	rm -f "$(PLIST)"

status:
	launchctl print "$(JOB)"

logs:
	log stream --level debug --predicate 'subsystem == "dev.alejgr.rectangled"'

bench: sign
	sh scripts/bench.sh "$(SIGNED)"

bench-dev: sign
	BENCH_SIZE_ONLY=1 sh scripts/bench.sh "$(SIGNED)"
	$(SWIFT) build --product BenchDriver -c release -Xswiftc -Osize -Xlinker -dead_strip $(CLT_CPP_FLAGS)
	sh scripts/bench.sh .build/release/BenchDriver
