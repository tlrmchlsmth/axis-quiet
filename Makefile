.PHONY: build check clean

build: Container/node_modules/.axis-deps
	Container/build-menu.sh
	Container/build-viewer.sh

Container/node_modules/.axis-deps: Container/package.json Container/package-lock.json
	cd Container && npm ci --ignore-scripts
	touch $@

check: build
	for script in install.sh uninstall.sh Container/*.sh Container/axis Container/axis-session Container/control Container/display-session Container/entrypoint Tests/*.sh; do bash -n "$$script" || exit 1; done
	bash Tests/bridge.sh
	bash Tests/idle.sh
	bash Tests/uninstall.sh

clean:
	rm -rf .build
