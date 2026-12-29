export PATH := /home/simooo/.local/bin:/home/simooo/.local/node/bin:/mnt/ci-cache/tools/flutter/bin:$(PATH)
export TMPDIR := /mnt/game/kimi-build/tmp
export PUB_CACHE := /mnt/ci-cache/kimi-pub-cache
export GRADLE_USER_HOME := /mnt/game/kimi-build/gradle
export PUB_HOSTED_URL := https://mirrors.tuna.tsinghua.edu.cn/dart-pub
export FLUTTER_STORAGE_BASE_URL := https://mirrors.cloud.tencent.com/flutter
export GOPROXY := https://goproxy.cn,direct
export NPM_CONFIG_REGISTRY := https://registry.npmmirror.com

.PHONY: pub-get analyze test format generate clean

pub-get:
	flutter pub get
	cd packages/kimi_protocol && dart pub get || true

analyze:
	flutter analyze

test:
	flutter test

format:
	dart format lib test packages

generate:
	dart run build_runner build --delete-conflicting-outputs

clean:
	flutter clean
