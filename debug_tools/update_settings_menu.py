import re

with open(r"g:\Games For Playstore\the-uncle\scripts\ui\settings_menu.gd", "r", encoding="utf-8") as f:
    content = f.read()

# Replace bare A11y calls
# Let's inspect how A11y is used:
# A11y.property -> a11y.property
# A11y.method -> a11y.method
# We will ensure methods fetch `var a11y = _get_a11y()` and safely check.

content = content.replace("if A11y != null:", "var a11y = _get_a11y()\n\tif a11y != null:")
content = content.replace("A11y.PromptSize", "1")
content = content.replace("A11y.ColorBlind", "0")
content = content.replace("A11y.SubtitleSize", "1")

# Replace A11y. with (a11y. if a11y else ...) or assign a11y in each builder
patterns = [
    (r"func _ready\(\) -> void:\s+process_mode = Node\.PROCESS_MODE_ALWAYS",
     "func _ready() -> void:\n\tprocess_mode = Node.PROCESS_MODE_ALWAYS\n\tvar a11y = _get_a11y()\n\tif a11y != null and not a11y.settings_changed.is_connected(_on_a11y_settings_changed):\n\t\ta11y.settings_changed.connect(_on_a11y_settings_changed)"),
]

# Let's write a clean version of settings_menu.gd that defines a helper get/set for settings
print("Python loaded")
