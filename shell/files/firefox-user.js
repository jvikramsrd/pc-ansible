// Performance tweaks (applied at every Firefox start). Delete this file to undo.

// Accessibility engine: KDE's a11y bus wakes it up and it tracks every DOM change.
// Only needed for screen readers. 1 = always off.
user_pref("accessibility.force_disabled", 1);

// Telemetry / background reporting
user_pref("toolkit.telemetry.enabled", false);
user_pref("toolkit.telemetry.unified", false);
user_pref("toolkit.telemetry.archive.enabled", false);
user_pref("datareporting.healthreport.uploadEnabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("browser.ping-centre.telemetry", false);
user_pref("browser.newtabpage.activity-stream.telemetry", false);
user_pref("browser.newtabpage.activity-stream.feeds.telemetry", false);

// Built-in AI / ML features (chatbot sidebar, on-device models)
user_pref("browser.ml.enable", false);
user_pref("browser.ml.chat.enabled", false);
user_pref("browser.ml.chat.sidebar", false);
user_pref("browser.ml.linkPreview.enabled", false);
user_pref("browser.tabs.groups.smart.enabled", false);

// Pocket
user_pref("extensions.pocket.enabled", false);

// Save session every 60 s instead of 15 s (fewer disk writes)
user_pref("browser.sessionstore.interval", 60000);

// Unload background tabs when RAM gets low (iGPU shares system RAM)
user_pref("browser.tabs.unloadOnLowMemory", true);

// Keep GPU video decode + GPU rendering on (already set, pinned here)
user_pref("media.ffmpeg.vaapi.enabled", true);
user_pref("media.hardware-video-decoding.enabled", true);
user_pref("gfx.webrender.all", true);
