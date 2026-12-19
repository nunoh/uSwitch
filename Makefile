.PHONY: gifs dev build-app bundle release dmg install uninstall reset-perms setup-cert cloc clean install-gnome-extension uninstall-gnome-extension install-omarchy uninstall-omarchy test-omarchy

DEV_APP      = dist/uswitch.app
RELEASE_APP  = dist/uSwitch.app
RELEASE_ZIP  = dist/uSwitch-v$(VERSION)-arm64.zip
RELEASE_DMG  = dist/uSwitch-v$(VERSION)-arm64.dmg
DMG_STAGING  = dist/dmg
INSTALLED    = /Applications/uSwitch.app
# release-please bumps version.txt; CI passes VERSION from the release tag.
VERSION     ?= $(shell cat version.txt)
# Sparkle compares CFBundleVersion. The commit count only grows, so stable and
# beta builds share one order. CI needs a full clone (fetch-depth: 0).
BUILD       ?= $(shell git rev-list --count HEAD)
LOCAL_SIGN_ID = uSwitch Self-Signed
GNOME_EXT_UUID = uswitch@nh.com
GNOME_EXT_SRC  = gnome-extension/$(GNOME_EXT_UUID)
GNOME_EXT_DST  = $(HOME)/.local/share/gnome-shell/extensions/$(GNOME_EXT_UUID)
GNOME_EXT_OUT  = $(HOME)/.cache/uswitch
GNOME_EXT_ZIP  = $(GNOME_EXT_OUT)/$(GNOME_EXT_UUID).shell-extension.zip
OMARCHY_PLUGIN_ID  = nuno.uswitch
OMARCHY_PLUGIN_SRC = omarchy/$(OMARCHY_PLUGIN_ID)
OMARCHY_PLUGIN_DST = $(HOME)/.config/omarchy/plugins/$(OMARCHY_PLUGIN_ID)
OMARCHY_HYPR_DST   = $(HOME)/.config/hypr/uswitch.lua
OMARCHY_BINDINGS   = $(HOME)/.config/hypr/bindings.lua

dev: setup-cert
	@swift build -c debug
	@mkdir -p $(DEV_APP)/Contents/MacOS $(DEV_APP)/Contents/Resources
	@cp .build/debug/uswitch $(DEV_APP)/Contents/MacOS/uswitch
	@cp Resources/AppIcon.icns $(DEV_APP)/Contents/Resources/AppIcon.icns
	@cp CHANGELOG.md $(DEV_APP)/Contents/Resources/CHANGELOG.md
	@mkdir -p $(DEV_APP)/Contents/Frameworks
	@ditto .build/debug/Sparkle.framework $(DEV_APP)/Contents/Frameworks/Sparkle.framework
	@sed -e 's/__VERSION__/dev/g' -e 's/__BUILD__/dev/g' Resources/Info.plist > $(DEV_APP)/Contents/Info.plist
	@./scripts/sign-app.sh $(DEV_APP) "$(LOCAL_SIGN_ID)"
	@pkill -x uswitch 2>/dev/null || true
	@echo "→ running $(DEV_APP)/Contents/MacOS/uswitch (Ctrl+C to quit)"
	@$(DEV_APP)/Contents/MacOS/uswitch

build-app:
	@swift build -c release
	@rm -rf $(RELEASE_APP)
	@mkdir -p $(RELEASE_APP)/Contents/MacOS $(RELEASE_APP)/Contents/Resources $(RELEASE_APP)/Contents/Frameworks
	@cp .build/release/uswitch $(RELEASE_APP)/Contents/MacOS/uswitch
	@cp Resources/AppIcon.icns $(RELEASE_APP)/Contents/Resources/AppIcon.icns
	@cp CHANGELOG.md $(RELEASE_APP)/Contents/Resources/CHANGELOG.md
	@ditto .build/release/Sparkle.framework $(RELEASE_APP)/Contents/Frameworks/Sparkle.framework
	@sed -e 's/__VERSION__/$(VERSION)/g' -e 's/__BUILD__/$(BUILD)/g' Resources/Info.plist > $(RELEASE_APP)/Contents/Info.plist
	@file $(RELEASE_APP)/Contents/MacOS/uswitch | grep -q 'arm64'

bundle: setup-cert build-app
	@./scripts/sign-app.sh $(RELEASE_APP) "$(LOCAL_SIGN_ID)"
	@echo "✅ built $(RELEASE_APP) (v$(VERSION), Apple Silicon, local signature)"

# Releases carry the same self-signed certificate as local builds (CI imports
# it from secrets), so Accessibility / Screen Recording grants survive updates.
release: bundle
	@rm -f $(RELEASE_ZIP)
	@ditto -c -k --keepParent $(RELEASE_APP) $(RELEASE_ZIP)
	@echo "✅ release archive: $(RELEASE_ZIP) ($(LOCAL_SIGN_ID))"

dmg: release
	@rm -rf $(DMG_STAGING) $(RELEASE_DMG)
	@mkdir -p $(DMG_STAGING)
	@ditto $(RELEASE_APP) $(DMG_STAGING)/uSwitch.app
	@ln -s /Applications $(DMG_STAGING)/Applications
	@hdiutil create -volname "uSwitch" -srcfolder $(DMG_STAGING) -format UDZO -ov $(RELEASE_DMG) >/dev/null
	@rm -rf $(DMG_STAGING)
	@echo "✅ disk image: $(RELEASE_DMG) ($(LOCAL_SIGN_ID))"

install: bundle
	@pkill -x uswitch 2>/dev/null || true
	@rm -rf $(INSTALLED)
	@cp -R $(RELEASE_APP) $(INSTALLED)
	@open -a $(INSTALLED)
	@echo "✅ installed and launched $(INSTALLED)"

setup-cert:
	@./scripts/setup-cert.sh

uninstall:
	@pkill -x uswitch 2>/dev/null || true
	@rm -rf $(INSTALLED)
	@echo "✅ removed $(INSTALLED) (run 'make reset-perms' to also revoke TCC grants)"

# Quit first: revoking Accessibility under a live event tap can freeze input.
reset-perms:
	@pkill -x uswitch 2>/dev/null || true
	@tccutil reset Accessibility com.nh.uswitch >/dev/null 2>&1 || true
	@tccutil reset ScreenCapture com.nh.uswitch >/dev/null 2>&1 || true
	@echo "→ TCC reset for com.nh.uswitch (Accessibility + Screen Recording)"

cloc:
	@cloc Sources/

# Records the README clips with the running uSwitch. Takes over the screen.
gifs:
	@scripts/record/record.sh

clean:
	rm -rf .build dist

install-gnome-extension:
	@mkdir -p $(GNOME_EXT_OUT)
	@gnome-extensions pack $(GNOME_EXT_SRC) --force --out-dir $(GNOME_EXT_OUT)
	@gnome-extensions install --force $(GNOME_EXT_ZIP)
	@echo "installed GNOME extension $(GNOME_EXT_UUID)"
	@echo "enable with: gnome-extensions enable $(GNOME_EXT_UUID)"

uninstall-gnome-extension:
	@gnome-extensions disable $(GNOME_EXT_UUID) 2>/dev/null || true
	@rm -rf $(GNOME_EXT_DST)
	@echo "removed GNOME extension $(GNOME_EXT_UUID)"

# Omarchy refuses a symlinked plugin folder, so this copies it. The shell
# caches a loaded plugin's QML, so a changed plugin needs omarchy-restart-shell.
install-omarchy: test-omarchy
	@omarchy plugin validate $(OMARCHY_PLUGIN_SRC)
	@mkdir -p $(dir $(OMARCHY_PLUGIN_DST))
	@rm -rf $(OMARCHY_PLUGIN_DST)
	@cp -r $(OMARCHY_PLUGIN_SRC) $(OMARCHY_PLUGIN_DST)
	@cp omarchy/hypr/uswitch.lua $(OMARCHY_HYPR_DST)
	@omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
	@omarchy plugin enable $(OMARCHY_PLUGIN_ID) >/dev/null
	@grep -qs 'require("hypr.uswitch")' $(OMARCHY_BINDINGS) \
		|| printf '\n-- uSwitch window switcher (make install-omarchy).\nrequire("hypr.uswitch")\n' >> $(OMARCHY_BINDINGS)
	@echo "installed Omarchy plugin $(OMARCHY_PLUGIN_ID) and $(OMARCHY_HYPR_DST), loaded from $(OMARCHY_BINDINGS)"
	@echo "load the new code with: hyprctl reload && omarchy-restart-shell"

uninstall-omarchy:
	@omarchy plugin disable $(OMARCHY_PLUGIN_ID) >/dev/null 2>&1 || true
	@rm -rf $(OMARCHY_PLUGIN_DST)
	@sed -i '/^-- uSwitch window switcher (make install-omarchy)\.$$/d; /^require("hypr\.uswitch")$$/d' $(OMARCHY_BINDINGS) 2>/dev/null || true
	@rm -f $(OMARCHY_HYPR_DST)
	@echo "removed Omarchy plugin $(OMARCHY_PLUGIN_ID) and its Hyprland binds; apply with: hyprctl reload && omarchy-restart-shell"

test-omarchy:
	@node omarchy/test-model.js

# NOTE: reloading the extension requires a full GNOME Shell restart. On Wayland
# (Ubuntu's only session here) that means log out and back in — the shell can't
# restart in place, this mutter build has no nested backend, and neither
# disable/enable nor the ReloadExtension D-Bus call re-reads the JS. So the loop
# is: edit -> make install-gnome-extension -> log out/in -> test.
# Full notes: gnome-extension/DEVELOPING.md
