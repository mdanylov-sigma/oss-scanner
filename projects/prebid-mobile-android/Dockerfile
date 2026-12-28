# Prebid Mobile Android SDK. The JDK, SDK packages and Gradle tasks follow .github/workflows/PR_checks.yml.
FROM eclipse-temurin:17-jdk-noble
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8
# git is needed by the build itself: PrebidMobile-core reads the commit hash into its BuildConfig.
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip \
    && rm -rf /var/lib/apt/lists/*

ARG ANDROID_TOOLS=14742923
ARG ANDROID_TOOLS_SHA256=04453066b540409d975c676d781da1477479dde3761310f1a7eb92a1dfb15af7
ENV ANDROID_HOME=/opt/android-sdk
ENV PATH="${PATH}:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools"
RUN curl --proto '=https' --tlsv1.2 -fsSL -o /tmp/tools.zip \
      "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_TOOLS}_latest.zip" \
    && echo "$ANDROID_TOOLS_SHA256  /tmp/tools.zip" | sha256sum -c - \
    && mkdir -p "$ANDROID_HOME/cmdline-tools" \
    && unzip -q /tmp/tools.zip -d "$ANDROID_HOME/cmdline-tools" \
    && mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest" \
    && rm /tmp/tools.zip \
    && yes | sdkmanager --licenses > /dev/null \
    && sdkmanager "platform-tools" "platforms;android-34" "build-tools;35.0.1" > /dev/null

# scanner contract: the checkout lives inside the image, at /src
COPY . /src
WORKDIR /src

# The SDK modules. The demo apps under Example/ are not built.
ENV GRADLE_OPTS='-Dorg.gradle.daemon=false -Dorg.gradle.jvmargs="-Xmx3g"'
RUN ./gradlew --console=plain \
      :PrebidMobile:assembleRelease \
      :PrebidMobile-core:assembleRelease \
      :PrebidMobile-gamEventHandlers:assembleRelease \
      :PrebidMobile-admobAdapters:assembleRelease \
      :PrebidMobile-maxAdapters:assembleRelease \
      :PrebidMobile-nextGenEventHandlers:assembleRelease

# Run every unit test once. Robolectric downloads an Android framework jar for each API level the first time a test
# uses it, so a smaller selection would leave tests that fail offline. A failing test does not abort the build.
RUN ./gradlew --console=plain --continue \
      :PrebidMobile-core:testReleaseUnitTest \
      :PrebidMobile-gamEventHandlers:testReleaseUnitTest \
      :PrebidMobile-admobAdapters:testReleaseUnitTest \
      :PrebidMobile-maxAdapters:testReleaseUnitTest \
      :PrebidMobile-nextGenEventHandlers:testReleaseUnitTest \
    || echo "WARNING: some unit tests failed"

# The scan has no network and 8 GB of memory: never look for a dependency online, and compile Kotlin inside the Gradle
# process instead of a second one of the same size.
RUN mkdir -p /root/.gradle/init.d \
    && echo 'gradle.startParameter.offline = true' > /root/.gradle/init.d/offline.gradle \
    && echo 'kotlin.compiler.execution.strategy=in-process' >> /root/.gradle/gradle.properties
