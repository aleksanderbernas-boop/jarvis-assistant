"""Generate the Dessert Meadow decorations as a Rojo model file.

The decor is baked into the place file so it is visible in Studio's editor,
not only after pressing Play. Run from the project folder:
    python3 tools/build_world.py && rojo build default.project.json -o SquishStack.rbxlx
"""
import json
import math
import random

rng = random.Random(2026)  # fixed seed: same layout every build

CANDY = [(255, 160, 200), (170, 220, 255), (255, 220, 130), (190, 160, 255), (150, 235, 190), (255, 190, 150)]
STICK = (255, 250, 245)
CLOUD = (255, 250, 255)
PATH = (255, 232, 214)


def col(rgb):
    return [c / 255 for c in rgb]


def rot(ax=0.0, ay=0.0, az=0.0):
    """Rotation matrix rows for CFrame.Angles(ax, ay, az) = Rx * Ry * Rz."""
    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    cx, sx, cy, sy, cz, sz = math.cos(ax), math.sin(ax), math.cos(ay), math.sin(ay), math.cos(az), math.sin(az)
    rx = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rz = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    m = mul(mul(rx, ry), rz)
    return [[round(v, 6) for v in r] for r in m]


def part(name, size, pos, color, shape="Block", orient=None, **extra):
    props = {
        "Anchored": True,
        "Size": list(size),
        "CFrame": {"CFrame": {"position": list(pos), "orientation": orient or rot()}},
        "Color": col(color),
        "Material": extra.pop("Material", "SmoothPlastic"),
        "Shape": shape,
        "TopSurface": "Smooth",
        "BottomSurface": "Smooth",
    }
    props.update(extra)
    return {"name": name, "className": "Part", "properties": props}


def model(name, children):
    return {"name": name, "className": "Model", "children": children}


def surface_text(text, face, color):
    return {
        "name": "Face",
        "className": "SurfaceGui",
        "properties": {"Face": face},
        "children": [{
            "name": "Text",
            "className": "TextLabel",
            "properties": {
                "Size": {"UDim2": [[1, 0], [1, 0]]},
                "BackgroundTransparency": 1,
                "Text": text,
                "TextScaled": True,
                "TextColor3": col(color),
                "Font": "FredokaOne",
            },
        }],
    }


def is_free(x, z):
    if abs(x) < 26 and abs(z) < 26:  # spawn + mascot
        return False
    if 30 < z < 92 and x > -30:  # player plots strip
        return False
    return True


def spot(min_r, max_r):
    for _ in range(50):
        x, z = rng.uniform(-max_r, max_r), rng.uniform(-max_r, max_r)
        if (abs(x) > min_r or abs(z) > min_r) and is_free(x, z):
            return x, z
    return None


def lollipop(x, z):
    h = rng.uniform(10, 18)
    d = rng.uniform(6, 9)
    c = rng.choice(CANDY)
    light = tuple(int(v + (255 - v) * 0.6) for v in c)
    upright = rot(az=math.pi / 2)
    return model("Lollipop", [
        part("Stick", (h, 1, 1), (x, h / 2, z), STICK, "Cylinder", upright),
        part("Candy", (d, d, d), (x, h + d / 2 - 0.5, z), c, "Ball"),
        part("Swirl", (d * 0.25, d * 1.02, d * 1.02), (x, h + d / 2 - 0.5, z), light, "Cylinder",
             rot(ay=rng.uniform(0, math.pi), az=math.pi / 2), CanCollide=False),
    ])


def gumdrops(x, z):
    out = []
    for _ in range(rng.randint(2, 4)):
        d = rng.uniform(3, 6)
        out.append(part("Gumdrop", (d, d, d), (x + rng.uniform(-3, 3), d * 0.25, z + rng.uniform(-3, 3)),
                        rng.choice(CANDY), "Ball", Material="Glass", Transparency=0.15))
    return model("Gumdrops", out)


def cloud(i):
    x, y, z = rng.uniform(-220, 220), rng.uniform(70, 110), rng.uniform(-220, 220)
    puffs = []
    for j in range(rng.randint(4, 7)):
        d = rng.uniform(8, 15)
        puffs.append(part(f"Puff{j}", (d, d, d),
                          (x + rng.uniform(-12, 12), y + rng.uniform(-2, 3), z + rng.uniform(-6, 6)),
                          CLOUD, "Ball", CanCollide=False, CastShadow=False))
    return model(f"Cloud{i}", puffs)


children = []

# Mascot squishy + title sign at spawn (faces the spawn pad, toward +Z = Back face)
mascot = part("MascotSquishy", (16, 10, 12), (0, 5, -22), (255, 225, 120))
mascot["children"] = [surface_text("^ w ^", "Back", (80, 50, 60))]
sign = part("TitleSign", (30, 7, 1), (0, 17, -22), (255, 160, 200))
sign["children"] = [surface_text("SQUISH STACK", "Back", (255, 255, 255))]
children += [mascot, sign]

# Paths
children.append(part("Path", (8, 0.2, 40), (0, 0.1, 28), PATH, CanCollide=False))
children.append(part("PlotWalk", (400, 0.2, 6), (180, 0.1, 44), PATH, CanCollide=False))

trees = [lollipop(*p) for p in (spot(30, 240) for _ in range(45)) if p]
bushes = [gumdrops(*p) for p in (spot(20, 240) for _ in range(60)) if p]
clouds = [cloud(i) for i in range(14)]
children.append(model("Lollipops", trees))
children.append(model("Gumdrops", bushes))
children.append(model("Clouds", clouds))

decor = {"className": "Folder", "children": children}
with open("src/world/Decor.model.json", "w") as f:
    json.dump(decor, f, indent=1)
print(f"Decor: {len(trees)} lollipops, {len(bushes)} gumdrop clusters, {len(clouds)} clouds")
