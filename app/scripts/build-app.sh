#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-debug}"
case "$configuration" in debug|release) ;; *) echo "Usage: bash scripts/build-app.sh [debug|release]" >&2; exit 1 ;; esac
swift build -c "$configuration"
binary_dir="$(swift build -c "$configuration" --show-bin-path)"
app_dir="$PWD/dist/Scénarisation.app"
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$binary_dir/Scenarisation" "$app_dir/Contents/MacOS/Scenarisation"
# Les données de test ne font pas partie de l’app distribuée.
rm -rf "$app_dir"/Contents/Resources/*Tests.bundle
for resource in "$binary_dir"/*.bundle; do
    [ -d "$resource" ] || continue
    case "$(basename "$resource")" in *Tests.bundle) continue ;; esac
    ditto "$resource" "$app_dir/Contents/Resources/$(basename "$resource")"
    # SwiftUI et AppKit résolvent les chaînes et InfoPlist dans Bundle.main (Contents/Resources/*.lproj).
    for lproj in "$resource"/Contents/Resources/*.lproj; do
        [ -d "$lproj" ] || continue
        ditto "$lproj" "$app_dir/Contents/Resources/$(basename "$lproj")"
    done
done
# Sparkle (mises à jour) : framework dynamique chargé via le rpath @executable_path/../Frameworks.
rm -rf "$app_dir/Contents/Frameworks"
mkdir -p "$app_dir/Contents/Frameworks"
ditto "$binary_dir/Sparkle.framework" "$app_dir/Contents/Frameworks/Sparkle.framework"
cp packaging/Info.plist "$app_dir/Contents/Info.plist"
cp LICENSE "$app_dir/Contents/Resources/LICENSE"
# Icône Liquid Glass : le document Icon Composer assets/AppIcon.icon, compilé par actool en Assets.car
# (macOS 26 et ultérieur) et en AppIcon.icns pré-rendu (macOS 15). Un nouveau nom lorsque le dessin change
# évite l’ancienne icône gardée par le Finder.
icon_digest="$(find assets/AppIcon.icon -type f -print0 | sort -z | xargs -0 cat | shasum -a 256 | cut -c 1-12)"
icon_name="AppIcon-$icon_digest"
icon_build="$PWD/.build/icon"
rm -rf "$icon_build" "$app_dir"/Contents/Resources/AppIcon*.icns "$app_dir/Contents/Resources/Assets.car"
mkdir -p "$icon_build/compiled"
ditto assets/AppIcon.icon "$icon_build/$icon_name.icon"
xcrun actool "$icon_build/$icon_name.icon" --compile "$icon_build/compiled" --app-icon "$icon_name" \
    --platform macosx --minimum-deployment-target 15.0 \
    --output-partial-info-plist "$icon_build/partial.plist" > /dev/null
cp "$icon_build/compiled/Assets.car" "$app_dir/Contents/Resources/Assets.car"
cp "$icon_build/compiled/$icon_name.icns" "$app_dir/Contents/Resources/$icon_name.icns"
# Copie sous un nom fixe, pour l’accueil et les crédits sur macOS 15.
cp "$icon_build/compiled/$icon_name.icns" "$app_dir/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c "Set :CFBundleIconFile $icon_name" "$app_dir/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleIconName string $icon_name" "$app_dir/Contents/Info.plist"
# Signature locale avec le certificat « Apple Development » : son exigence ne change pas d’une construction
# à l’autre, si bien que le trousseau garde l’autorisation (« Toujours autoriser ») au lieu de redemander
# le mot de passe à chaque construction. Sans ce certificat, signature ad hoc. sign-app.sh re-signe pour la diffusion.
# Variable facultative : LOCAL_SIGN_IDENTITY (certificat ou « - » pour forcer l’ad hoc).
local_identity="${LOCAL_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\) "Apple Development: .*/\1/p' | head -1)}"
# La signature se fait sur une copie hors du dépôt : iCloud Drive pose sur les paquets des attributs Finder,
# que codesign refuse, et peut les remettre entre deux étapes.
signing="${TMPDIR:-/tmp}/scenarisation-build"
rm -rf "$signing"
mkdir -p "$signing"
ditto --noextattr --norsrc "$app_dir" "$signing/Scénarisation.app"
codesign --force --deep --timestamp=none --sign "${local_identity:--}" "$signing/Scénarisation.app"
rm -rf "$app_dir"
ditto "$signing/Scénarisation.app" "$app_dir"
rm -rf "$signing"
touch "$app_dir"
launch_services="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$launch_services" -f "$app_dir"
echo "$app_dir"
