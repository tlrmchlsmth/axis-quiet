.PHONY: build check clean

build:
	mkdir -p .build/module-cache
	swiftc -O -module-cache-path .build/module-cache Sources/main.swift -o .build/axis-quietd

check: build
	swiftc -typecheck -module-cache-path .build/module-cache scripts/write-launchagent.swift
	sh -n install.sh uninstall.sh bin/axis-quiet

clean:
	rm -rf .build
