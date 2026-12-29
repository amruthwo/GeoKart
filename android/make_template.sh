#!/bin/sh
# Adds GeoKart's few lines of Java and the links that open it to Godot's prebuilt Android template, so no Gradle build is needed.
# android/make_template.sh, then export as usual. Needs a JDK, the Android SDK and Go.
set -e
here=$(cd "$(dirname "$0")" && pwd)
sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
jdk=${JAVA_HOME:-$HOME/Android/jdk}
tools=$(ls -d "$sdk"/build-tools/* | sort -V | tail -1)
platform=$(ls -d "$sdk"/platforms/android-*/android.jar | sort -V | tail -1)
templates=$(ls -d "$HOME"/.local/share/godot/export_templates/* | sort -V | tail -1)
out="$here/../build/template"
rm -rf "$out"
mkdir -p "$out/classes"
"$jdk/bin/javac" -source 8 -target 8 -nowarn -classpath "$platform" -d "$out/classes" $(find "$here/src" -name '*.java')
# The program in rtc lets browsers on the website join. Android only unpacks and runs programs that look like libraries.
mkdir -p "$out/lib/arm64-v8a"
(cd "$here/../rtc" && CGO_ENABLED=0 GOOS=android GOARCH=arm64 go build -trimpath -ldflags="-s -w -checklinkname=0" -o "$out/lib/arm64-v8a/libgeokart_door.so" .)
for kind in debug release; do
	[ -f "$templates/android_$kind.apk" ] || continue
	cp "$templates/android_$kind.apk" "$out/$kind.apk"
	n=$(unzip -l "$out/$kind.apk" | grep -c ' classes[0-9]*\.dex$')
	mkdir -p "$out/$kind"
	PATH="$jdk/bin:$PATH" "$tools/d8" --release --min-api 24 --lib "$platform" --output "$out/$kind" $(find "$out/classes" -name '*.class')
	mv "$out/$kind/classes.dex" "$out/$kind/classes$((n + 1)).dex"
	(cd "$out/$kind" && zip -q -X "$out/$kind.apk" "classes$((n + 1)).dex")
	(cd "$out" && zip -q -X "$out/$kind.apk" lib/arm64-v8a/libgeokart_door.so)
	(cd "$out/$kind" && unzip -q -o "$out/$kind.apk" AndroidManifest.xml && python3 "$here/add_links.py" AndroidManifest.xml && zip -q -X "$out/$kind.apk" AndroidManifest.xml)
done
echo "made $out"
