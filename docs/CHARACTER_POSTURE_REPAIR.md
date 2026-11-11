# Final hunter posture correction

Front/side renders from `monster_sweep_3` show that legacy persona pitch rotates the entire skinned model around its feet, leaving it leaning sideways after its required 90-degree facing correction. This supersedes the latest request for grounded natural posture. The old lurking animation compounds that lean.

Keep persona IDs, saved format, scale, tint, voice, senses, speed and catch thresholds. Remove rigid root pitch/roll when real skeletal clips are available. Use the supplied retargeted crouch-idle for stalking/lurking; retain original attack and grab articulation. Files: `guest_ai.gd`, animation QA only. Risk: different stalking silhouette; acceptance: all persona roots stay vertical, feet remain grounded, idle/walk/run remain level, crouch readable in front/side captures, all clips present and full progression still succeeds.
