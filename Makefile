.PHONY: build check clean

build:
	mkdir -p .build/module-cache
	swiftc -O -module-cache-path .build/module-cache Sources/*.swift -o .build/axis-quietd

check: build
	swiftc -module-cache-path .build/module-cache Sources/QuietMode.swift Sources/AxisTrust.swift Sources/ClosePolicy.swift Tests/main.swift -o .build/quiet-tests
	swiftc -module-cache-path .build/module-cache scripts/import-key.swift -o .build/import-key
	.build/quiet-tests
	swiftc -typecheck -module-cache-path .build/module-cache scripts/write-launchagent.swift
	for script in install.sh uninstall.sh bin/axis-quiet scripts/*.sh Tests/signing.sh; do sh -n "$$script" || exit 1; done
	for script in Container/*.sh Container/axis Container/axis-session Container/control Container/display-session Container/entrypoint Tests/bridge.sh; do bash -n "$$script" || exit 1; done
	bash Tests/bridge.sh

clean:
	rm -rf .build
