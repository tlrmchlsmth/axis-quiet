.PHONY: build check clean

build:
	mkdir -p .build/module-cache
	swiftc -O -module-cache-path .build/module-cache Sources/*.swift -o .build/axis-quietd

check: build
	swiftc -module-cache-path .build/module-cache Sources/QuietMode.swift Sources/AxisTrust.swift Sources/ClosePolicy.swift Tests/main.swift -o .build/quiet-tests
	swiftc -module-cache-path .build/module-cache scripts/import-key.swift -o .build/import-key
	.build/quiet-tests
	swiftc -typecheck -module-cache-path .build/module-cache scripts/write-launchagent.swift
	for script in install.sh uninstall.sh bin/axis-quiet scripts/*.sh Tests/*.sh; do sh -n "$$script" || exit 1; done

clean:
	rm -rf .build
