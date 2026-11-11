# Godot editor startup UID diagnostic

Pinned engine:4.7.2.stable.official.ed1daf0bf. Intermittent headless editor/import/export startup prints an unknown default-audio UID followed by an empty-path save error. This editor diagnostic is separate from the later resource-header regression described below.

This matches the engine's [upstream initialization-race report #117362](https://github.com/godotengine/godot/issues/117362), including audio-bus autosave occurring before UID-cache readiness. Do not upgrade the pinned engine or change the owner's preserved audio reference to hide it.

Native re-save check `audio_uid_repair_1` verified every stored bus/effect property, cached resource UID and project setting. It omitted a crucial disk-header assertion: runtime ResourceSaver removed the UID from the saved header while the cache still reported it. Consequently `windows_export_4` completed but `release_boot_4_ur` correctly failed at startup and the explicit packaged UID assertion. Earlier PCK2 boot/full-route passes remain historical evidence, not evidence for PCK4.

Restored the exact original header UID without changing the project setting, any bus levels or effects. The repair helper now explicitly persists the UID with ResourceSaver.set_uid and checks the on-disk header. The pipeline refuses a missing header and fails if the resource hash changes during import/export. Original resource is backed up in evidence/audio_uid_before.tres. A native boot check remains mandatory for every final package.

The build runner now records the exact paired startup diagnostics separately, retaining the full error lines and failing all other errors/nonzero exits/missing artifacts. Historical failed import/export results remain unchanged. Artifact creation and actual executable boot/playthrough checks are separate acceptance evidence. No claim that all editor startup diagnostics were eliminated is made.

Final Windows export6 again recorded that exact editor-only pair; its source hash/UID header guards passed. The separately launched native `release_boot_6_ur` passes with no runtime error or shutdown diagnostic, including an explicit check that the preserved default-bus UID resolves inside PCK6. The final validation index retains both facts.
