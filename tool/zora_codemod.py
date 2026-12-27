"""One-off codemod: replace the legacy purple AppColors / AppSpacing / AppRadii /
AppDurations tokens with ZORA roles and fix the imports.

Usage: python tool/zora_codemod.py
"""

from __future__ import annotations

import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
FOUNDATIONS = "lib/src/core/design_system/foundations"

COLORS = {
    "textPrimary": "text",
    "darkTextPrimary": "text",
    "textSecondary": "textSecondary",
    "textMuted": "textMuted",
    "focus": "focus",
    "focusGlow": "focusHalo",
    "background": "canvas",
    "ambientEdge": "canvas",
    "ambientCenter": "canvas",
    "border": "borderSubtle",
    "borderStrong": "borderStrong",
    "panel": "surface",
    "panelSidebarStart": "surface",
    "panelSidebarEnd": "surface",
    "panelActive": "surfaceSubtle",
    "surfaceMuted": "surfaceSubtle",
    "darkSurfaceSoft": "surfaceSubtle",
    "backgroundElevated": "surfaceRaised",
    "surface": "surface",
    "darkSurface": "surface",
    "error": "negativeText",
    "immichRed": "negativeText",
    "warning": "warningText",
    "success": "positiveText",
    "info": "infoText",
    "primary": "primary",
    "actionForeground": "onPrimary",
    "immichPurpleLight": "textSecondary",
    "immichPurple": "textSecondary",
    "immichPink": "textSecondary",
    "immichYellow": "textSecondary",
    "immichBlue": "textSecondary",
    "immichGreen": "textSecondary",
    "immichPurpleDeep": "surfaceStrong",
    "overlay": "scrim",
}
MATERIAL = {
    "Colors.white54": "ZoraColors.textMuted",
    "Colors.white70": "ZoraColors.textSecondary",
    "Colors.white": "ZoraColors.text",
    "Colors.black": "ZoraColors.media",
    "Colors.transparent": "ZoraColors.transparent",
}
SPACING = {"xxs": "s8", "xs": "s8", "sm": "s12", "md": "s16", "lg": "s24", "xl": "s32", "xxl": "s40"}
RADII = {"md": "control", "lg": "card", "xl": "card", "pill": "pill"}
DURATIONS = {"fast": "ZoraMotion.state", "normal": "ZoraMotion.state"}
LEGACY = ("app_colors.dart", "app_spacing.dart", "app_radii.dart", "app_durations.dart")


def import_for(owner: str, target: str) -> str:
    path = os.path.relpath(os.path.join(ROOT, target), os.path.dirname(owner)).replace(os.sep, "/")
    return f"import '{path}';"


def convert(path: str) -> bool:
    text = open(path, encoding="utf-8").read()
    original = text
    text = re.sub(r"\bAppColors\.(\w+)", lambda m: "ZoraColors." + COLORS[m.group(1)], text)
    for old, new in MATERIAL.items():
        text = re.sub(r"(?<![\w.])" + re.escape(old) + r"\b", new, text)
    text = re.sub(r"\bAppSpacing\.(\w+)", lambda m: "Space." + SPACING[m.group(1)], text)
    text = re.sub(r"\bAppRadii\.(\w+)", lambda m: "Radii." + RADII[m.group(1)], text)
    text = re.sub(r"\bAppDurations\.(\w+)", lambda m: DURATIONS[m.group(1)], text)
    if text == original:
        return False
    if " of " in text.split("\n", 1)[0] and text.startswith("part of"):
        open(path, "w", encoding="utf-8", newline="").write(text)
        return True
    lines = [l for l in text.split("\n") if not (l.startswith("import ") and l.rstrip("';").endswith(LEGACY))]
    needs = []
    if "ZoraColors." in text:
        needs.append(import_for(path, f"{FOUNDATIONS}/zora_colors.dart"))
    if re.search(r"\b(Space|Radii|ZoraMotion|TvMetrics)\.", text):
        needs.append(import_for(path, f"{FOUNDATIONS}/zora_layout.dart"))
    needs = [n for n in needs if n not in lines]
    last_import = max((i for i, l in enumerate(lines) if l.startswith("import ")), default=-1)
    lines[last_import + 1:last_import + 1] = needs
    open(path, "w", encoding="utf-8", newline="").write("\n".join(lines))
    return True


def main() -> None:
    changed = 0
    for top in ("lib", "test"):
        for folder, _, names in os.walk(os.path.join(ROOT, top)):
            for name in names:
                if name.endswith(".dart") and name not in LEGACY:
                    changed += convert(os.path.join(folder, name))
    print(f"{changed} files converted")


if __name__ == "__main__":
    main()
